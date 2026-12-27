/// Mesin sinkron semua modul (FR-150) — Aaron, 22 Sep 2026.
///
/// Alur satu kali sinkron:
///   1. Pasang ulang kaitan yang tertunda (baris induk sudah turun).
///   2. Untuk tiap jalur: baca semua baris, isi `uid` bila belum ada, hitung
///      sidik isi baris, dan bandingkan dengan sidik tersimpan → kirim yang
///      berubah; baris yang hilang dikirim sebagai penanda hapus.
///   3. Kirim (dipotong per`batasPerKirim`) & terima perubahan yang belum
///      pernah dilihat HP ini (nomor revisi).
///   4. Terapkan perubahan: kaitan uid induk → id lokal; kalau induknya belum
///      ada, kaitan ditahan dulu (tidak dipasang ke induk yang salah).
///   5. Simpan sidik & kursor revisi.
///
/// Yang TIDAK dilakukan: menyentuh berkas repositori lama, mengubah tabel
/// pengaturan, atau memakai waktu sebagai penentu kemenangan di sisi HP
/// (waktu hanya dipakai server untuk memutuskan versi mana yang kalah).
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';

import '../../data/database/database.dart';
import '../../data/repository/lampiran_repository.dart';
import '../../core/platform/berkas_medis.dart';
import '../platform/brankas_rahasia.dart';
import '../../data/repository/pengaturan_repository.dart';
import '../akun/klien_akun.dart';
import 'enkripsi_sinkron.dart';
import 'registri_sinkron.dart';
import 'sinkron_tagihan.dart' show HasilSinkron;

/// Batas per baris tetap jauh di bawah server's 64 KiB JSON limit after AES-GCM.
const int ukuranPotonganLampiranSinkron = 24 * 1024;
const String tabelPotonganLampiranSinkron = 'lampiran_biner';
const String _kunciShaLampiran = 'lampiran_sha256';
const String _kunciByteLampiran = 'lampiran_bytes';
const String _kunciJumlahPotonganLampiran = 'lampiran_chunks';

class _SumberLampiranSinkron {
  const _SumberLampiranSinkron({
    required this.uid,
    required this.file,
    required this.bytes,
    required this.sha256,
    required this.shaPotongan,
  });

  final String uid;
  final File file;
  final int bytes;
  final String sha256;
  final List<String> shaPotongan;

  int get jumlahPotongan => shaPotongan.length;
}

class _PotonganLampiranKeluar {
  const _PotonganLampiranKeluar({required this.sumber, required this.indeks});

  final _SumberLampiranSinkron sumber;
  final int indeks;

  Future<List<int>> baca() async {
    final RandomAccessFile raf = await sumber.file.open();
    try {
      final int posisi = indeks * ukuranPotonganLampiranSinkron;
      await raf.setPosition(posisi);
      final int sisa = sumber.bytes - posisi;
      return await raf.read(min(ukuranPotonganLampiranSinkron, sisa));
    } finally {
      await raf.close();
    }
  }
}

class _PotonganLampiranMasuk {
  const _PotonganLampiranMasuk({
    required this.file,
    required this.sha256,
    required this.sha256Potongan,
    required this.jumlah,
    required this.sidik,
    required this.revisi,
  });

  final File file;
  final String sha256;
  final String sha256Potongan;
  final int jumlah;
  final String sidik;
  final int revisi;
}

class _BarisMasuk {
  const _BarisMasuk(this.jalur, this.uid, this.butir, this.isi);

  final JalurSinkron jalur;
  final String uid;
  final Map<String, dynamic> butir;
  final Map<String, Object?> isi;
}

class _PersiapanImporLampiran {
  final Map<String, Map<String, Object?>> sidikMetadata =
      <String, Map<String, Object?>>{};
  final Map<String, Map<String, String>> sidikPotongan =
      <String, Map<String, String>>{};
  final Map<String, String> berkasLama = <String, String>{};
  final Set<String> uidDihapus = <String>{};
  final List<File> berkasBaru = <File>[];
}

class SinkronSemua {
  SinkronSemua({
    required this.db,
    required this.klien,
    required this.pengaturan,
    this.penentuFolderLampiran,
    List<JalurSinkron>? jalur,
  }) : jalur = jalur ?? daftarJalurSinkron(db);

  final AppDatabase db;
  final KlienAkun klien;
  final PengaturanRepository pengaturan;
  final Future<Directory> Function()? penentuFolderLampiran;
  final List<JalurSinkron> jalur;

  /// Kunci data (S-13, audit 26 Sep 2026). Bila null → sinkron berjalan apa
  /// adanya seperti sebelumnya (dipakai uji lama & perangkat yang belum
  /// menyiapkan kunci). Bila terisi → seluruh isi catatan disandikan
  /// AES-256-GCM sebelum meninggalkan HP ini.
  List<int>? kunciData;

  /// Pakai kunci data hasil `KunciSinkron.siapkan`.
  void pakaiKunci(List<int>? kunci) => kunciData = kunci;

  /// Apakah isi yang dikirim disandikan.
  bool get terenkripsi => kunciData != null;

  static const String kunciRevisi = 'sinkron_revisi';
  static const String kunciTerakhir = 'sinkron_terakhir';

  static final Random _acak = Random.secure();

  JalurSinkron? _cari(String nama) {
    for (final j in jalur) {
      if (j.nama == nama) return j;
    }
    return null;
  }

  /// Jalur induk yang uid-nya dipakai anak.
  JalurSinkron? _cariInduk(String nama) => _cari(nama);

  Future<bool> _catatPotonganLampiran(
    Map<String, dynamic> butir,
    Directory sementara,
    Map<String, Map<int, _PotonganLampiranMasuk>> hasil,
  ) async {
    final String uidBaris = _teks(butir['id_lokal']) ?? '';
    if (butir['dihapus'] == true) {
      if (!_hapusTerbukti(tabelPotonganLampiranSinkron, uidBaris, butir)) {
        hapusDitolak++;
        return true; // diabaikan
      }
      await _hapusSidik(tabelPotonganLampiranSinkron, uidBaris);
      return true;
    }
    final Map<String, Object?> mentah =
        (butir['isi'] as Map?)?.cast<String, Object?>() ?? const {};
    final Map<String, Object?>? peta = bukaLapisanIsi(mentah,
        aad: aadBaris(tabelPotonganLampiranSinkron, uidBaris));
    if (peta == null) return false;

    final String? uidLampiran = _teks(peta['lampiran_uid']);
    final int? indeks = (peta['indeks'] as num?)?.toInt();
    final int? jumlah = (peta['jumlah'] as num?)?.toInt();
    final String? sha = _teks(peta['sha256']);
    final String? shaPotongan = _teks(peta['sha256_potongan']);
    final String? data = _teks(peta['data']);
    if (uidLampiran == null ||
        !RegExp(r'^[a-f0-9]{32}$').hasMatch(uidLampiran) ||
        indeks == null ||
        jumlah == null ||
        indeks < 0 ||
        jumlah < 1 ||
        jumlah > 200000 ||
        indeks >= jumlah ||
        uidBaris != '$uidLampiran:$indeks' ||
        sha == null ||
        !RegExp(r'^[a-f0-9]{64}$').hasMatch(sha) ||
        shaPotongan == null ||
        !RegExp(r'^[a-f0-9]{64}$').hasMatch(shaPotongan) ||
        data == null) {
      throw const FormatException('Metadata potongan lampiran tidak sah.');
    }
    final List<int> bytePotongan = base64Decode(data);
    if (bytePotongan.isEmpty ||
        bytePotongan.length > ukuranPotonganLampiranSinkron ||
        (indeks < jumlah - 1 &&
            bytePotongan.length != ukuranPotonganLampiranSinkron) ||
        sha256.convert(bytePotongan).toString() != shaPotongan) {
      throw const FormatException('Hash potongan lampiran tidak cocok.');
    }
    final File filePotongan = File(
      '${sementara.path}${Platform.pathSeparator}${_uidBaru()}.part',
    );
    final int revisiBaris = (butir['revisi'] as num?)?.toInt() ?? 0;
    final Map<int, _PotonganLampiranMasuk> untukLampiran = hasil.putIfAbsent(
      uidLampiran,
      () => <int, _PotonganLampiranMasuk>{},
    );
    final _PotonganLampiranMasuk? sebelumnya = untukLampiran[indeks];
    if (sebelumnya != null && sebelumnya.revisi >= revisiBaris) return true;
    await filePotongan.writeAsBytes(bytePotongan, flush: true);
    if (sebelumnya != null && await sebelumnya.file.exists()) {
      await sebelumnya.file.delete();
    }
    final Map<String, Object?> petaSidik = Map<String, Object?>.from(peta)
      ..remove('data');
    untukLampiran[indeks] = _PotonganLampiranMasuk(
      file: filePotongan,
      sha256: sha,
      sha256Potongan: shaPotongan,
      jumlah: jumlah,
      sidik: _sidikPeta(petaSidik),
      revisi: revisiBaris,
    );
    return true;
  }

  Map<String, Object?> _petaPotonganLampiran(
    _SumberLampiranSinkron sumber,
    int indeks,
  ) => <String, Object?>{
    'lampiran_uid': sumber.uid,
    'indeks': indeks,
    'jumlah': sumber.jumlahPotongan,
    'sha256': sumber.sha256,
    'sha256_potongan': sumber.shaPotongan[indeks],
  };

  Future<_PersiapanImporLampiran> _siapkanLampiranBerkas(
    List<dynamic> butirMasuk,
    Directory sementara,
  ) async {
    final _PersiapanImporLampiran siap = _PersiapanImporLampiran();
    final Map<String, Map<String, dynamic>> metadata =
        <String, Map<String, dynamic>>{};
    final Map<String, Map<int, Map<String, Object?>>> potongan =
        <String, Map<int, Map<String, Object?>>>{};
    try {
      for (final dynamic item in butirMasuk) {
        if (item is! Map) {
          throw const FormatException('Baris berkas sinkron tidak sah.');
        }
        final Map<String, dynamic> butir = item.cast<String, dynamic>();
        final String? tabel = _teks(butir['tabel']);
        final String? uid = _teks(butir['id_lokal']);
        if (tabel == 'lampiran') {
          if (uid == null || metadata.containsKey(uid)) {
            throw const FormatException(
              'Pengenal lampiran duplikat/tidak sah.',
            );
          }
          metadata[uid] = butir;
          continue;
        }
        if (tabel != tabelPotonganLampiranSinkron) continue;
        if (uid == null || butir['dihapus'] == true) {
          throw const FormatException(
            'Penanda potongan berkas sinkron tidak sah.',
          );
        }
        final Map<String, Object?> peta =
            (butir['isi'] as Map?)?.cast<String, Object?>() ?? const {};
        final String? uidLampiran = _teks(peta['lampiran_uid']);
        final int? indeks = (peta['indeks'] as num?)?.toInt();
        final int? jumlah = (peta['jumlah'] as num?)?.toInt();
        final String? sha = _teks(peta['sha256']);
        final String? shaPotongan = _teks(peta['sha256_potongan']);
        final String? data = _teks(peta['data']);
        if (uidLampiran == null ||
            !RegExp(r'^[a-f0-9]{32}$').hasMatch(uidLampiran) ||
            indeks == null ||
            jumlah == null ||
            jumlah < 1 ||
            jumlah > 200000 ||
            indeks < 0 ||
            indeks >= jumlah ||
            uid != '$uidLampiran:$indeks' ||
            sha == null ||
            shaPotongan == null ||
            data == null) {
          throw const FormatException('Metadata potongan berkas tidak sah.');
        }
        final List<int> bytes = base64Decode(data);
        if (bytes.isEmpty ||
            bytes.length > ukuranPotonganLampiranSinkron ||
            (indeks < jumlah - 1 &&
                bytes.length != ukuranPotonganLampiranSinkron) ||
            sha256.convert(bytes).toString() != shaPotongan) {
          throw const FormatException('Hash potongan berkas tidak cocok.');
        }
        final Map<int, Map<String, Object?>> untukLampiran = potongan
            .putIfAbsent(uidLampiran, () => <int, Map<String, Object?>>{});
        if (untukLampiran.containsKey(indeks)) {
          throw const FormatException('Potongan berkas terduplikat.');
        }
        untukLampiran[indeks] = <String, Object?>{
          ...peta,
          '_bytesDecoded': bytes,
        };
      }

      for (final MapEntry<String, Map<String, dynamic>> e in metadata.entries) {
        final String uid = e.key;
        final Map<String, dynamic> butir = e.value;
        final Map<String, Object?> peta =
            (butir['isi'] as Map?)?.cast<String, Object?>() ?? const {};
        final LampiranData? lama = await (db.select(
          db.lampiran,
        )..where((t) => t.uid.equals(uid))).getSingleOrNull();
        if (lama != null && lama.berkas.isNotEmpty) {
          siap.berkasLama[uid] = lama.berkas;
        }
        if (butir['dihapus'] == true) {
          siap.uidDihapus.add(uid);
          continue;
        }

        final String? sha = _teks(peta[_kunciShaLampiran]);
        final int? bytesDiharapkan = (peta[_kunciByteLampiran] as num?)
            ?.toInt();
        final int? jumlah = (peta[_kunciJumlahPotonganLampiran] as num?)
            ?.toInt();
        if (sha == null ||
            bytesDiharapkan == null ||
            jumlah == null ||
            bytesDiharapkan <= 0 ||
            jumlah < 1 ||
            jumlah > 200000 ||
            jumlah !=
                (bytesDiharapkan + ukuranPotonganLampiranSinkron - 1) ~/
                    ukuranPotonganLampiranSinkron) {
          throw const FormatException(
            'Berkas sinkron lama tidak memuat isi lampiran; impor dibatalkan agar tidak menyalin path lokal.',
          );
        }
        final Map<int, Map<String, Object?>> tersedia =
            potongan[uid] ?? <int, Map<String, Object?>>{};
        if (tersedia.length != jumlah ||
            List<int>.generate(
              jumlah,
              (int i) => i,
            ).any((int i) => !tersedia.containsKey(i))) {
          throw const FormatException(
            'Berkas sinkron tidak memiliki semua potongan lampiran.',
          );
        }

        final File polos = File(
          '${sementara.path}${Platform.pathSeparator}${_uidBaru()}.raw',
        );
        final IOSink tulis = polos.openWrite();
        for (var i = 0; i < jumlah; i++) {
          final Map<String, Object?> p = tersedia[i]!;
          final Object? decoded = p['_bytesDecoded'];
          final String? shaPotongan = _teks(p['sha256_potongan']);
          if (p['sha256'] != sha ||
              p['jumlah'] != jumlah ||
              decoded is! List<int> ||
              shaPotongan == null ||
              sha256.convert(decoded).toString() != shaPotongan) {
            await tulis.close();
            throw const FormatException('Potongan lampiran tidak konsisten.');
          }
          tulis.add(decoded);
        }
        await tulis.flush();
        await tulis.close();
        if (await polos.length() != bytesDiharapkan ||
            (await sha256.bind(polos.openRead()).first).toString() != sha) {
          throw const FormatException('Isi lampiran berkas sinkron rusak.');
        }

        final Directory folder = await _folderLampiran();
        final File terenkripsi = File(
          '${folder.path}${Platform.pathSeparator}sinkron_${_uidBaru()}.enc',
        );
        final bool ok = await enkripsiBerkas(
          sumber: polos.path,
          tujuan: terenkripsi.path,
        );
        if (!ok ||
            !await terenkripsi.exists() ||
            await terenkripsi.length() <= 28) {
          if (await terenkripsi.exists()) await terenkripsi.delete();
          throw const FormatException(
            'Keystore perangkat ini belum bisa mengenkripsi lampiran hasil impor.',
          );
        }
        siap.berkasBaru.add(terenkripsi);
        peta['berkas'] = terenkripsi.path;
        peta['ukuranByte'] = await terenkripsi.length();
        peta.remove(_kunciShaLampiran);
        peta.remove(_kunciByteLampiran);
        peta.remove(_kunciJumlahPotonganLampiran);
        butir['isi'] = peta;

        final Map<String, Object?> sidik = Map<String, Object?>.from(peta)
          ..['berkas'] = ''
          ..[_kunciShaLampiran] = sha
          ..[_kunciByteLampiran] = bytesDiharapkan
          ..[_kunciJumlahPotonganLampiran] = jumlah;
        siap.sidikMetadata[uid] = sidik;
        siap.sidikPotongan[uid] = <String, String>{
          for (var i = 0; i < jumlah; i++)
            '$uid:$i': _sidikPeta(<String, Object?>{
              for (final MapEntry<String, Object?> x in tersedia[i]!.entries)
                if (x.key != 'data' && x.key != '_bytesDecoded') x.key: x.value,
            }),
        };
      }

      final Set<String> orphan = potongan.keys.toSet()
        ..removeAll(metadata.keys);
      if (orphan.isNotEmpty) {
        throw const FormatException(
          'Berkas sinkron memiliki potongan tanpa catatan lampiran.',
        );
      }
      return siap;
    } catch (_) {
      for (final File file in siap.berkasBaru) {
        try {
          if (await file.exists()) await file.delete();
        } catch (_) {
          // Berkas tetap terenkripsi, tetapi tidak dipasang di database.
        }
      }
      rethrow;
    }
  }

  Future<Directory> _folderLampiran() =>
      LampiranRepository(db, folderInduk: penentuFolderLampiran).folder();

  Future<void> _hapusBerkasLampiranAman(String path) async {
    if (path.isEmpty) return;
    final File file = File(path);
    if (!await file.exists()) return;
    final String akar = await (await _folderLampiran()).resolveSymbolicLinks();
    final String nyata = await file.resolveSymbolicLinks();
    if (nyata.startsWith('$akar${Platform.pathSeparator}')) {
      await File(nyata).delete();
    }
  }

  Future<void> _hapusLampiranSinkron(String uid) async {
    final LampiranData? baris = await (db.select(
      db.lampiran,
    )..where((t) => t.uid.equals(uid))).getSingleOrNull();
    await db.transaction(() async {
      await (db.delete(db.lampiran)..where((t) => t.uid.equals(uid))).go();
      await _hapusSidik('lampiran', uid);
      await _hapusSidikPotongan(uid);
    });
    if (baris != null) await _hapusBerkasLampiranAman(baris.berkas);
  }

  Future<_SumberLampiranSinkron?> _siapkanBerkasLampiran(
    Map<String, Object?> baris,
    String uid,
    Directory sementara,
  ) async {
    final String? path = _teks(baris['berkas']);
    if (path == null || path.isEmpty) return null;
    final File sumber = File(path);
    if (!await sumber.exists()) return null;

    final String akar = await (await _folderLampiran()).resolveSymbolicLinks();
    final String nyata = await sumber.resolveSymbolicLinks();
    if (!nyata.startsWith('$akar${Platform.pathSeparator}')) {
      throw StateError('Lampiran berada di luar folder aman aplikasi.');
    }

    final File polos = File(
      '${sementara.path}${Platform.pathSeparator}${_uidBaru()}.raw',
    );
    try {
      final bool ok;
      if (nyata.toLowerCase().endsWith('.enc')) {
        ok = await dekripsiBerkas(sumber: nyata, tujuan: polos.path);
      } else {
        await sumber.copy(polos.path);
        ok = true;
      }
      if (!ok || !await polos.exists()) return null;
      final int bytes = await polos.length();
      if (bytes == 0) return null;
      final String sha = (await sha256.bind(polos.openRead()).first).toString();
      final List<String> shaPotongan = <String>[];
      final RandomAccessFile raf = await polos.open();
      try {
        var offset = 0;
        while (offset < bytes) {
          final int jumlah = min(ukuranPotonganLampiranSinkron, bytes - offset);
          await raf.setPosition(offset);
          final List<int> isi = await raf.read(jumlah);
          if (isi.length != jumlah) {
            throw StateError(
              'Lampiran berubah saat sedang disiapkan untuk sinkron.',
            );
          }
          shaPotongan.add(sha256.convert(isi).toString());
          offset += jumlah;
        }
      } finally {
        await raf.close();
      }
      return _SumberLampiranSinkron(
        uid: uid,
        file: polos,
        bytes: bytes,
        sha256: sha,
        shaPotongan: shaPotongan,
      );
    } catch (_) {
      if (await polos.exists()) await polos.delete();
      rethrow;
    }
  }

  Future<Map<String, Object?>> _petaLampiran(
    JalurSinkron jalur,
    Map<String, Object?> baris,
    _SumberLampiranSinkron sumber,
  ) async {
    final Map<String, Object?> tanpaPath = Map<String, Object?>.from(baris)
      ..['berkas'] = '';
    final Map<String, Object?> peta = await _untukServer(jalur, tanpaPath);
    peta[_kunciShaLampiran] = sumber.sha256;
    peta[_kunciByteLampiran] = sumber.bytes;
    peta[_kunciJumlahPotonganLampiran] = sumber.jumlahPotongan;
    return peta;
  }

  Future<HasilSinkron> jalan({
    required String token,
    int batasPerKirim = 400,
  }) async {
    barisPerluTinjau = 0; // dihitung ulang tiap sinkron
    hapusDitolak = 0;
    final Directory sementara = await Directory.systemTemp.createTemp(
      'plo_sinkron_lampiran_',
    );
    try {
      return await _jalan(
        token: token,
        batasPerKirim: batasPerKirim,
        sementara: sementara,
      );
    } finally {
      if (await sementara.exists()) await sementara.delete(recursive: true);
    }
  }

  Future<HasilSinkron> _jalan({
    required String token,
    required int batasPerKirim,
    required Directory sementara,
  }) async {
    final sejak = int.tryParse(await pengaturan.baca(kunciRevisi) ?? '') ?? 0;
    await _pulihkanTautan();

    final perubahan = <Map<String, dynamic>>[];
    final terkirim = <List<String>>[];
    final Map<String, String> lamaPotongan = await _sidikTersimpan(
      tabelPotonganLampiranSinkron,
    );
    final Map<String, String> baruPotongan = <String, String>{};
    final Set<String> uidLampiranBelumSiap = <String>{};
    var jumlahBerubah = 0;
    var lampiranBelumSiap = 0;

    for (final j in jalur) {
      final baris = await _bacaSemua(j.nama);
      final lama = await _sidikTersimpan(j.nama);
      final baru = <String, String>{};

      for (final r in baris) {
        if (j.saring != null && !j.saring!(r)) continue;
        final uid = await _pastikanUid(
          j.nama,
          j.kolomUid.$name,
          j.kolomKunci?.$name,
          r,
        );
        if (j.nama == 'lampiran') {
          if (kunciData == null) {
            if (lama.containsKey(uid)) baru[uid] = lama[uid]!;
            _pertahankanSidikPotongan(uid, lamaPotongan, baruPotongan);
            uidLampiranBelumSiap.add(uid);
            lampiranBelumSiap++;
            continue;
          }
          final _SumberLampiranSinkron? sumber = await _siapkanBerkasLampiran(
            r,
            uid,
            sementara,
          );
          if (sumber == null) {
            if (lama.containsKey(uid)) baru[uid] = lama[uid]!;
            _pertahankanSidikPotongan(uid, lamaPotongan, baruPotongan);
            uidLampiranBelumSiap.add(uid);
            lampiranBelumSiap++;
            continue;
          }
          final Map<String, Object?> peta = await _petaLampiran(j, r, sumber);
          final String sidik = _sidikPeta(peta);
          baru[uid] = sidik;
          if (lama[uid] != sidik) {
            perubahan.add(<String, dynamic>{
              'tabel': j.nama,
              'id_lokal': uid,
              'waktu_klien': _waktuKirim(j, r),
              'dihapus': false,
              'isi': peta,
              '_sidik': sidik,
            });
            terkirim.add(<String>[j.nama, uid]);
            jumlahBerubah++;
          }
          for (var indeks = 0; indeks < sumber.jumlahPotongan; indeks++) {
            final String idPotongan = '$uid:$indeks';
            final Map<String, Object?> isiPotongan = _petaPotonganLampiran(
              sumber,
              indeks,
            );
            final String sidikPotongan = _sidikPeta(isiPotongan);
            baruPotongan[idPotongan] = sidikPotongan;
            if (lamaPotongan[idPotongan] == sidikPotongan) continue;
            perubahan.add(<String, dynamic>{
              'tabel': tabelPotonganLampiranSinkron,
              'id_lokal': idPotongan,
              'waktu_klien': DateTime.now().toUtc().toIso8601String(),
              'dihapus': false,
              'isi': isiPotongan,
              '_potongan': _PotonganLampiranKeluar(
                sumber: sumber,
                indeks: indeks,
              ),
              '_sidik': sidikPotongan,
            });
            terkirim.add(<String>[tabelPotonganLampiranSinkron, idPotongan]);
            jumlahBerubah++;
          }
          continue;
        }

        final peta = await _untukServer(j, r);
        final sidik = _sidikPeta(peta);
        baru[uid] = sidik;
        if (lama[uid] == sidik) continue;
        perubahan.add(<String, dynamic>{
          'tabel': j.nama,
          'id_lokal': uid,
          'waktu_klien': _waktuKirim(j, r),
          'dihapus': false,
          'isi': peta,
          '_sidik': sidik,
        });
        terkirim.add(<String>[j.nama, uid]);
        jumlahBerubah++;
      }

      // Baris yang hilang di HP ini = dihapus di sini → kirim penanda hapus.
      for (final e in lama.entries) {
        if (baru.containsKey(e.key)) continue;
        perubahan.add(<String, dynamic>{
          'tabel': j.nama,
          'id_lokal': e.key,
          'waktu_klien': DateTime.now().toUtc().toIso8601String(),
          'dihapus': true,
          'isi': const <String, dynamic>{},
          '_sidik': '',
        });
        terkirim.add(<String>[j.nama, e.key]);
        jumlahBerubah++;
      }
    }

    // Berkas yang dihapus/diubah jadi lebih kecil juga menghapus sisa potongan
    // lama di server, tetap terikat pada uid lampiran dan akun yang sedang masuk.
    for (final e in lamaPotongan.entries) {
      if (baruPotongan.containsKey(e.key)) continue;
      final int pemisah = e.key.lastIndexOf(':');
      if (pemisah > 0 &&
          uidLampiranBelumSiap.contains(e.key.substring(0, pemisah))) {
        // Ada lampiran ini yang belum bisa dibuka; jangan hapus potongannya.
        continue;
      }
      perubahan.add(<String, dynamic>{
        'tabel': tabelPotonganLampiranSinkron,
        'id_lokal': e.key,
        'waktu_klien': DateTime.now().toUtc().toIso8601String(),
        'dihapus': true,
        'isi': const <String, dynamic>{},
        '_sidik': '',
      });
      terkirim.add(<String>[tabelPotonganLampiranSinkron, e.key]);
      jumlahBerubah++;
    }

    // Kirim berkelompok supaya satu permintaan tidak terlalu besar.
    var diterima = 0;
    var konflik = 0;
    var revisi = sejak;
    final tarikan = <Map<String, dynamic>>[];
    final Map<String, Map<int, _PotonganLampiranMasuk>> potonganLampiran =
        <String, Map<int, _PotonganLampiranMasuk>>{};
    var tidakTerbuka = 0;
    var lampiranTertunda = 0;
    var lampiranVersiLama = 0;
    final kiriman = <List<List<String>>>[];
    for (var i = 0; i < terkirim.length; i += batasPerKirim) {
      kiriman.add(terkirim.sublist(i, min(i + batasPerKirim, terkirim.length)));
    }
    if (kiriman.isEmpty) kiriman.add(<List<String>>[]);

    for (var g = 0; g < kiriman.length; g++) {
      final kelompok = kiriman[g];
      final kelompokSet = kelompok.map((e) => '${e[0]}|${e[1]}').toSet();
      final paket = perubahan
          .where((p) => kelompokSet.contains('${p['tabel']}|${p['id_lokal']}'))
          .toList();
      var cursorTarik = revisi;
      var perubahanKiriman = await _siapkanKiriman(paket);
      while (true) {
        final Map<String, dynamic> jawab = await klien.sinkron(
          token: token,
          sejak: cursorTarik,
          perubahan: perubahanKiriman,
        );
        perubahanKiriman = const <Map<String, dynamic>>[];
        diterima += (jawab['diterima'] as num?)?.toInt() ?? 0;
        konflik += (jawab['konflik'] as num?)?.toInt() ?? 0;
        final int kepalaServer =
            (jawab['revisi'] as num?)?.toInt() ?? cursorTarik;
        final List isi = (jawab['perubahan'] as List?) ?? const [];
        var revisiHalaman = cursorTarik;
        for (final dynamic butir in isi) {
          final Map<String, dynamic> peta = (butir as Map)
              .cast<String, dynamic>();
          final int? nilai = (peta['revisi'] as num?)?.toInt();
          if (nilai != null && nilai > revisiHalaman) revisiHalaman = nilai;
          if (peta['tabel'] == tabelPotonganLampiranSinkron) {
            try {
              if (!await _catatPotonganLampiran(
                peta,
                sementara,
                potonganLampiran,
              )) {
                tidakTerbuka++;
                lampiranTertunda++;
              }
            } on FormatException {
              lampiranTertunda++;
            }
            continue;
          }
          tarikan.add(peta);
        }
        if (isi.length < 500 ||
            revisiHalaman >= kepalaServer ||
            revisiHalaman <= cursorTarik) {
          revisi = kepalaServer;
          break;
        }
        cursorTarik = revisiHalaman;
      }
      // Sidik hanya ditulis setelah server menerima kiriman ini.
      for (final e in kelompok) {
        final isiPaket = paket.firstWhere(
          (p) => p['tabel'] == e[0] && p['id_lokal'] == e[1],
          orElse: () => const <String, dynamic>{},
        );
        if (isiPaket.isEmpty) continue;
        if (isiPaket['dihapus'] == true) {
          await _hapusSidik(e[0], e[1]);
        } else {
          await _simpanSidik(
            e[0],
            e[1],
            _teks(isiPaket['_sidik']) ??
                _sidikPeta(
                  (isiPaket['isi'] as Map?)?.cast<String, Object?>() ??
                      const {},
                ),
          );
        }
      }
    }

    // Tarikan lampiran ditangani khusus: data server tak boleh membawa path
    // lokal, dan file hanya dipasang setelah semua potongan lolos SHA-256.
    var diterapkan = 0;
    final Map<String, Map<String, dynamic>> metadataLampiran =
        <String, Map<String, dynamic>>{};
    final Set<String> sudah = <String>{};
    // Baris anak bisa datang lebih dulu daripada induknya (induk diubah
    // belakangan → nomor revisinya lebih besar). Kumpulkan dulu, terapkan sesudahnya.
    final List<_BarisMasuk> antre = <_BarisMasuk>[];
    for (final Map<String, dynamic> butir in tarikan) {
      final String? nama = _teks(butir['tabel']);
      final String? uid = _teks(butir['id_lokal']);
      if (nama == null || uid == null || !sudah.add('$nama|$uid')) continue;

      if (nama == 'lampiran') {
        final Map<String, Object?> mentah =
            (butir['isi'] as Map?)?.cast<String, Object?>() ?? const {};
        final Map<String, Object?>? peta =
            bukaLapisanIsi(mentah, aad: aadBaris('lampiran', uid));
        if (peta == null) {
          tidakTerbuka++;
          lampiranTertunda++;
          continue;
        }
        metadataLampiran[uid] = <String, dynamic>{...butir, 'isi': peta};
        continue;
      }

      final JalurSinkron? j = _cari(nama);
      if (j == null) continue;
      final Map<String, Object?> mentah =
          (butir['isi'] as Map?)?.cast<String, Object?>() ?? const {};
      final Map<String, Object?>? isiMasuk =
          bukaLapisanIsi(mentah, aad: aadBaris(nama, uid));
      if (isiMasuk == null) {
        // Catatan tersandi yang tidak bisa dibuka dilewati, bukan ditulis kosong.
        tidakTerbuka++;
        continue;
      }
      if (j.saring != null && !j.saring!(isiMasuk)) continue;
      antre.add(_BarisMasuk(j, uid, butir, isiMasuk));
    }
    final int barisTertunda = await _terapkanAntrean(antre);
    diterapkan += antre.length - barisTertunda;

    for (final MapEntry<String, Map<String, dynamic>> e
        in metadataLampiran.entries) {
      final String uid = e.key;
      final Map<String, dynamic> butir = e.value;
      if (butir['dihapus'] == true) {
        await _hapusLampiranSinkron(uid);
        diterapkan++;
        continue;
      }
      final Map<String, Object?> peta = (butir['isi'] as Map)
          .cast<String, Object?>();
      final String? sha = _teks(peta[_kunciShaLampiran]);
      final int? bytes = (peta[_kunciByteLampiran] as num?)?.toInt();
      final int? jumlah = (peta[_kunciJumlahPotonganLampiran] as num?)?.toInt();
      if (sha == null ||
          !RegExp(r'^[a-f0-9]{64}$').hasMatch(sha) ||
          bytes == null ||
          jumlah == null ||
          bytes <= 0 ||
          jumlah < 1 ||
          jumlah > 200000 ||
          jumlah !=
              (bytes + ukuranPotonganLampiranSinkron - 1) ~/
                  ukuranPotonganLampiranSinkron) {
        // Metadata versi lama tidak membawa biner; path perangkat sumber tetap
        // diabaikan dan kursor boleh maju agar tabel lain tetap tersinkron.
        lampiranVersiLama++;
        continue;
      }

      final LampiranData? lama = await (db.select(
        db.lampiran,
      )..where((t) => t.uid.equals(uid))).getSingleOrNull();
      String? pathLokalCocok;
      if (lama != null) {
        final _SumberLampiranSinkron? lokal = await _siapkanBerkasLampiran(
          <String, Object?>{'berkas': lama.berkas},
          uid,
          sementara,
        );
        if (lokal?.sha256 == sha) pathLokalCocok = lama.berkas;
      }

      String? pathBaru = pathLokalCocok;
      int ukuranLokal = pathLokalCocok == null
          ? 0
          : await File(pathLokalCocok).length();
      if (pathBaru == null) {
        final Map<int, _PotonganLampiranMasuk> tersedia =
            potonganLampiran[uid] ?? <int, _PotonganLampiranMasuk>{};
        if (tersedia.length != jumlah ||
            List<int>.generate(
              jumlah,
              (int i) => i,
            ).any((int i) => !tersedia.containsKey(i))) {
          lampiranTertunda++;
          continue;
        }
        final Directory sementaraMentah = await Directory.systemTemp.createTemp(
          'plo_sinkron_terima_',
        );
        final File polos = File(
          '${sementaraMentah.path}${Platform.pathSeparator}${_uidBaru()}.raw',
        );
        IOSink? tulis;
        try {
          tulis = polos.openWrite();
          for (var i = 0; i < jumlah; i++) {
            final _PotonganLampiranMasuk potongan = tersedia[i]!;
            if (potongan.jumlah != jumlah || potongan.sha256 != sha) {
              throw const FormatException(
                'Potongan lampiran tidak cocok dengan manifes.',
              );
            }
            await tulis.addStream(potongan.file.openRead());
          }
          await tulis.flush();
          await tulis.close();
          tulis = null;
          if (await polos.length() != bytes ||
              (await sha256.bind(polos.openRead()).first).toString() != sha) {
            throw const FormatException(
              'Ukuran atau sidik lampiran tidak cocok.',
            );
          }
          final Directory folder = await _folderLampiran();
          final File tujuan = File(
            '${folder.path}${Platform.pathSeparator}sinkron_${_uidBaru()}.enc',
          );
          pathBaru = tujuan.path;
          final bool ok = await enkripsiBerkas(
            sumber: polos.path,
            tujuan: tujuan.path,
          );
          if (!ok || !await tujuan.exists() || await tujuan.length() <= 28) {
            if (await tujuan.exists()) await tujuan.delete();
            pathBaru = null;
            throw StateError(
              'Keystore belum bisa mengenkripsi lampiran tujuan.',
            );
          }
          ukuranLokal = await tujuan.length();
        } catch (_) {
          if (pathBaru != null && await File(pathBaru).exists()) {
            await _hapusBerkasLampiranAman(pathBaru);
            pathBaru = null;
          }
          lampiranTertunda++;
          continue;
        } finally {
          if (tulis != null) {
            try {
              await tulis.close();
            } catch (_) {
              // Berkas kerja tetap sementara dan dihapus di blok finally.
            }
          }
          if (await sementaraMentah.exists()) {
            await sementaraMentah.delete(recursive: true);
          }
        }
      }

      final Map<String, Object?> isiDB = Map<String, Object?>.from(peta)
        ..remove(_kunciShaLampiran)
        ..remove(_kunciByteLampiran)
        ..remove(_kunciJumlahPotonganLampiran)
        ..['berkas'] = pathBaru
        ..['ukuranByte'] = ukuranLokal;
      final JalurSinkron? j = _cari('lampiran');
      if (j == null) continue;
      final bool ok = await _terapkan(j, uid, butir, isiTerbuka: isiDB);
      if (!ok) {
        if (pathLokalCocok == null) {
          await _hapusBerkasLampiranAman(pathBaru);
        }
        lampiranTertunda++;
        continue;
      }
      if (lama != null && lama.berkas != pathBaru) {
        await _hapusBerkasLampiranAman(lama.berkas);
      }
      final Map<String, Object?> petaSidik = Map<String, Object?>.from(peta)
        ..['berkas'] = '';
      await _simpanSidik('lampiran', uid, _sidikPeta(petaSidik));
      final Map<int, _PotonganLampiranMasuk>? potonganDiterima =
          potonganLampiran[uid];
      if (potonganDiterima?.length == jumlah) {
        for (var i = 0; i < jumlah; i++) {
          final _PotonganLampiranMasuk? potongan = potonganDiterima?[i];
          if (potongan != null) {
            await _simpanSidik(
              tabelPotonganLampiranSinkron,
              '$uid:$i',
              potongan.sidik,
            );
          }
        }
      }
      diterapkan++;
    }

    // Pasang kaitan opsional yang induknya turun pada sinkron ini.
    await _pulihkanTautan();

    // Kursor hanya maju bila SEMUA yang ditarik sudah terpasang. Kalau ada yang
    // tertahan (induk belum ada, tidak bisa dibuka, potongan belum lengkap),
    // sinkron berikutnya harus mengambilnya lagi.
    final bool adaTertunda =
        lampiranTertunda > 0 || barisTertunda > 0 || tidakTerbuka > 0;
    final int revisiDisimpan = adaTertunda ? sejak : revisi;
    await pengaturan.simpan(kunciRevisi, '$revisiDisimpan');
    await pengaturan.simpan(kunciTerakhir, DateTime.now().toIso8601String());

    final pesan =
        (jumlahBerubah == 0 && diterapkan == 0 && tidakTerbuka == 0 &&
                barisTertunda == 0
            ? 'Sudah sama di semua HP.'
            : 'Dikirim $jumlahBerubah · diterima server $diterima · dipasang '
                  'di HP ini $diterapkan'
                  '${konflik > 0 ? ' · $konflik bentrok (versi lama disimpan di server)' : ''}'
                  '${tidakTerbuka > 0 ? ' · $tidakTerbuka catatan tersandi tidak bisa dibuka' : ''}') +
        (barisTertunda > 0
            ? ' · $barisTertunda catatan menunggu data induknya'
            : '') +
        (lampiranBelumSiap > 0
            ? ' · $lampiranBelumSiap lampiran lokal belum bisa dienkripsi/dibaca'
            : '') +
        (lampiranTertunda > 0
            ? ' · $lampiranTertunda lampiran menunggu kunci atau potongan lengkap'
            : '') +
        (lampiranVersiLama > 0
            ? ' · $lampiranVersiLama lampiran lama tanpa isi biner dilewati'
            : '') +
        (barisPerluTinjau > 0
            ? ' · $barisPerluTinjau baris DITOLAK (datang tanpa sandian padahal '
                'perangkat ini punya kunci data)'
            : '') +
        (hapusDitolak > 0
            ? ' · $hapusDitolak perintah hapus DITOLAK (tanpa bukti tersandi)'
            : '');
    return HasilSinkron(
      dikirim: jumlahBerubah,
      diterapkan: diterapkan,
      konflik: konflik,
      pesan: pesan,
    );
  }

  /// Terapkan antrean; baris yang menunggu induk diulang selama masih ada
  /// kemajuan. Mengembalikan jumlah baris yang tetap tertahan.
  Future<int> _terapkanAntrean(
    List<_BarisMasuk> antre, {
    bool dariBerkas = false,
  }) async {
    var sisa = antre;
    while (sisa.isNotEmpty) {
      final List<_BarisMasuk> tertahan = <_BarisMasuk>[];
      for (final _BarisMasuk b in sisa) {
        final bool ok = await _terapkan(
          b.jalur,
          b.uid,
          b.butir,
          dariBerkas: dariBerkas,
          isiTerbuka: b.isi,
        );
        if (!ok) tertahan.add(b);
      }
      if (tertahan.length == sisa.length) break;
      sisa = tertahan;
    }
    return sisa.length;
  }

  /// Isi yang benar-benar dikirim ke server.
  ///
  /// Bila kunci data tersedia, seluruh peta isi diganti satu teks tersandi
  /// (`{'terenkripsi': 'plo1:...'}`) sehingga server hanya menyimpan sandi
  /// acak. Sedangkan **sidik isi tetap dihitung dari peta polos** (lihat
  /// [jalan]) supaya penyandian tidak membuat baris dianggap berubah terus.
  Future<List<Map<String, dynamic>>> _siapkanKiriman(
    List<Map<String, dynamic>> paket,
  ) async {
    final List<Map<String, dynamic>> keluar = <Map<String, dynamic>>[];
    final List<int>? kunci = kunciData;
    for (final Map<String, dynamic> p in paket) {
      final Object? mentah = p['isi'];
      final Map<String, Object?> isi = mentah is Map
          ? mentah.cast<String, Object?>()
          : const <String, Object?>{};
      final Object? potonganMentah = p['_potongan'];
      final Map<String, Object?> petaPolos;
      if (potonganMentah is _PotonganLampiranKeluar) {
        if (kunci == null) {
          throw StateError('Lampiran tidak dikirim tanpa kunci data sinkron.');
        }
        final List<int> bytePotongan = await potonganMentah.baca();
        if (bytePotongan.isEmpty) {
          throw StateError('Potongan lampiran kosong saat akan dikirim.');
        }
        petaPolos = <String, Object?>{
          ...isi,
          'data': base64Encode(bytePotongan),
        };
      } else {
        petaPolos = isi;
      }
      keluar.add(<String, dynamic>{
        'tabel': p['tabel'],
        'id_lokal': p['id_lokal'],
        'waktu_klien': p['waktu_klien'],
        'dihapus': p['dihapus'] == true,
        'isi': p['dihapus'] == true
            ? (kunci == null
                ? const <String, dynamic>{}
                // D5: tombstone WAJIB tersandi & terikat ke barisnya, supaya
                // server tidak bisa memalsukan perintah hapus.
                : sandikanPeta(kunci, const <String, Object?>{'dihapus': true},
                    aad: aadBaris('${p['tabel']}', '${p['id_lokal']}')))
            : (kunci == null
                ? petaPolos
                : sandikanPeta(kunci, petaPolos,
                    aad: aadBaris('${p['tabel']}', '${p['id_lokal']}'))),
      });
    }
    return keluar;
  }

  /// Baris yang datang TANPA penanda `terenkripsi` padahal perangkat ini sudah
  /// punya kunci data → "perlu tinjau" (Poin 2, keputusan Anda 10 Okt 2026).
  ///
  /// MODE PERINGATAN (sekarang): baris tetap dipakai supaya data lama tidak
  /// hilang, tetapi DIHITUNG dan dilaporkan. Setelah data Anda dimigrasi ke v2,
  /// baris seperti ini akan dikarantina (server yang dikuasai pihak lain bisa
  /// menghapus penanda untuk menyuntik nilai palsu tanpa terdeteksi).
  int barisPerluTinjau = 0;

  /// Buka lapisan penyandian pada isi catatan yang datang (server atau berkas).
  ///
  /// * Peta polos (catatan lama, sebelum versi ini) → dikembalikan apa adanya,
  ///   supaya data lama tetap terbaca — DAN dihitung sebagai "perlu tinjau".
  /// * Peta tersandi → dibuka dengan kunci data. `null` bila tidak bisa dibuka
  ///   (kunci belum ada di HP ini atau isinya rusak) — pemanggil WAJIB melewati
  ///   catatan itu, bukan memasangnya sebagai data kosong.
  Map<String, Object?>? bukaLapisanIsi(Map<String, Object?> isi,
      {String? aad}) {
    final kunci = kunciData;
    if (!isi.containsKey(kunciIsiTersandi)) {
      if (kunci != null) {
        // D5 (audit Claude 27 Des 2026): baris TANPA sandian DITOLAK saat
        // perangkat ini sudah punya kunci data. Dulu tetap dipakai (mode
        // peringatan) — artinya server bisa menyuntik nilai palsu polos.
        barisPerluTinjau++;
        return null;
      }
      return isi;
    }
    if (kunci == null) return null;
    return bukaPetaTersandi(kunci, isi, aad: aad);
  }

  /// Konteks baris untuk AAD (D5): sandi terikat ke tabel + uid barisnya.
  static String aadBaris(String tabel, String uid) =>
      aadBarisSinkron(tabel, uid);

  /// Jumlah perintah hapus dari luar yang DITOLAK (tanpa bukti tersandi).
  int hapusDitolak = 0;

  /// Perintah hapus hanya sah bila membawa tombstone tersandi yang terikat ke
  /// baris ini (AAD) dan berisi `dihapus: true`. Tanpa kunci data (enkripsi
  /// belum aktif), tidak ada yang bisa diotentikasi → perilaku lama.
  bool _hapusTerbukti(String tabel, String uid, Map<String, dynamic> butir) {
    final kunci = kunciData;
    if (kunci == null) return true;
    final mentah = (butir['isi'] as Map?)?.cast<String, Object?>();
    if (mentah == null) return false;
    final tersandi = mentah[kunciIsiTersandi];
    if (tersandi is! String) return false;
    final teks = bukaSandian(kunci, tersandi, aad: aadBaris(tabel, uid));
    if (teks == null) return false;
    try {
      final dibaca = jsonDecode(teks);
      return dibaca is Map && dibaca['dihapus'] == true;
    } on FormatException {
      return false;
    }
  }

  /// Pastikan baris punya uid (dipakai jalur server maupun jalur berkas).
  Future<String> _pastikanUid(
    String nama,
    String kolomUid,
    String? kolomKunci,
    Map<String, Object?> baris,
  ) async {
    var uid = _teks(baris[kolomUid]);
    if (uid != null && uid.isNotEmpty) return uid;
    uid = _uidBaru();
    final kunci = kolomKunci ?? 'id';
    await db.customStatement(
      'UPDATE $nama SET $kolomUid = ? WHERE $kunci = ?',
      [uid, baris[kunci]],
    );
    baris[kolomUid] = uid;
    return uid;
  }

  /// Seluruh baris lokal dalam bentuk yang bisa dikirim ke server ATAU ditulis
  /// ke berkas (FR-27). Bentuknya sama supaya penerapannya satu kode saja.
  Future<List<Map<String, dynamic>>> semuaButirLokal() async {
    final List<Map<String, dynamic>> keluar = <Map<String, dynamic>>[];
    final Directory sementara = await Directory.systemTemp.createTemp(
      'plo_ekspor_sinkron_',
    );
    try {
      for (final JalurSinkron j in jalur) {
        for (final Map<String, Object?> r in await _bacaSemua(j.nama)) {
          if (j.saring != null && !j.saring!(r)) continue;
          final String uid = await _pastikanUid(
            j.nama,
            j.kolomUid.$name,
            j.kolomKunci?.$name,
            r,
          );
          if (j.nama != 'lampiran') {
            keluar.add(<String, dynamic>{
              'tabel': j.nama,
              'id_lokal': uid,
              'dihapus': false,
              'waktu_klien': _waktuKirim(j, r),
              'isi': await _untukServer(j, r),
            });
            continue;
          }

          final _SumberLampiranSinkron? sumber = await _siapkanBerkasLampiran(
            r,
            uid,
            sementara,
          );
          if (sumber == null) {
            throw const FormatException(
              'Lampiran tidak bisa dibuka di HP ini; ekspor sinkron dibatalkan.',
            );
          }
          final Map<String, Object?> peta = await _petaLampiran(j, r, sumber);
          keluar.add(<String, dynamic>{
            'tabel': j.nama,
            'id_lokal': uid,
            'dihapus': false,
            'waktu_klien': _waktuKirim(j, r),
            'isi': peta,
          });
          for (var indeks = 0; indeks < sumber.jumlahPotongan; indeks++) {
            final _PotonganLampiranKeluar descriptor = _PotonganLampiranKeluar(
              sumber: sumber,
              indeks: indeks,
            );
            keluar.add(<String, dynamic>{
              'tabel': tabelPotonganLampiranSinkron,
              'id_lokal': '$uid:$indeks',
              'dihapus': false,
              'waktu_klien': _waktuKirim(j, r),
              'isi': <String, Object?>{
                ..._petaPotonganLampiran(sumber, indeks),
                'data': base64Encode(await descriptor.baca()),
              },
            });
          }
        }
      }
      return keluar;
    } finally {
      if (await sementara.exists()) await sementara.delete(recursive: true);
    }
  }

  /// Berkas lintas-perangkat memakai passphrase; jangan menaruh data sensitif
  /// dalam JSON polos yang dibagikan lewat Drive/WhatsApp/USB.
  static const String formatBerkasSinkronTerenkripsi = 'plo-sync-terenkripsi';
  static const int panjangSandiBerkasMinimum = 8;

  /// Kenali format terenkripsi saat ini atau format polos lama (versi 1).
  static Future<bool> berkasSinkronTerenkripsi(File berkas) async {
    final data = jsonDecode(await berkas.readAsString());
    if (data is Map && data['format'] == formatBerkasSinkronTerenkripsi) {
      return true;
    }
    if (data is Map && data['versi'] == 1 && data['butir'] is List) {
      return false;
    }
    throw const FormatException('Berkas sinkron tidak dikenali.');
  }

  /// FR-27 — ekspor data dalam amplop AES-GCM dengan passphrase pengguna.
  Future<int> eksporBerkas(File berkas, {required String sandi}) async {
    if (sandi.length < panjangSandiBerkasMinimum) {
      throw ArgumentError('Frasa sandi minimal 8 karakter.');
    }
    final butir = await semuaButirLokal();
    final isi = jsonEncode(<String, dynamic>{
      'versi': 1,
      'dibuat': DateTime.now().toUtc().toIso8601String(),
      'butir': butir,
    });
    final amplop = await enkripsiDenganSandi(teks: isi, sandi: sandi);
    if (amplop == null) {
      throw StateError('Perangkat gagal mengenkripsi berkas sinkron.');
    }
    await berkas.writeAsString(
      jsonEncode(<String, dynamic>{
        'format': formatBerkasSinkronTerenkripsi,
        'versi': 1,
        'amplop': amplop,
      }),
      flush: true,
    );
    return butir.length;
  }

  /// Impor atomik: semua baris diterapkan atau seluruh perubahan dibatalkan.
  /// Berkas versi lama polos hanya diterima bila pemanggil sudah memberi
  /// peringatan dan memperoleh persetujuan pengguna.
  Future<int> imporBerkas(
    File berkas, {
    String? sandi,
    bool izinkanBerkasLamaPolos = false,
  }) async {
    final dibaca = jsonDecode(await berkas.readAsString());
    if (dibaca is! Map) {
      throw const FormatException('Berkas sinkron tidak dikenali.');
    }

    Map<String, dynamic> data;
    if (dibaca['format'] == formatBerkasSinkronTerenkripsi) {
      if (sandi == null || sandi.isEmpty) {
        throw const FormatException('Masukkan frasa sandi berkas sinkron.');
      }
      final teks = await dekripsiDenganSandi(
        amplop: _teks(dibaca['amplop']) ?? '',
        sandi: sandi,
      );
      if (teks == null) {
        throw const FormatException('Sandi salah atau berkas rusak.');
      }
      final isi = jsonDecode(teks);
      if (isi is! Map || isi['butir'] is! List) {
        throw const FormatException('Isi berkas sinkron tidak dikenali.');
      }
      data = isi.cast<String, dynamic>();
    } else if (dibaca['versi'] == 1 && dibaca['butir'] is List) {
      if (!izinkanBerkasLamaPolos) {
        throw const FormatException(
          'Berkas lama tidak terenkripsi; persetujuan eksplisit diperlukan.',
        );
      }
      data = dibaca.cast<String, dynamic>();
    } else {
      throw const FormatException('Berkas sinkron tidak dikenali.');
    }

    final butirMasuk = data['butir'];
    if (butirMasuk is! List) {
      throw const FormatException('Daftar isi berkas sinkron tidak sah.');
    }
    final Directory sementara = await Directory.systemTemp.createTemp(
      'plo_impor_sinkron_',
    );
    final _PersiapanImporLampiran siap;
    try {
      siap = await _siapkanLampiranBerkas(butirMasuk, sementara);
    } catch (_) {
      if (await sementara.exists()) await sementara.delete(recursive: true);
      rethrow;
    }

    late final int masuk;
    try {
      masuk = await db.transaction(() async {
        final List<_BarisMasuk> antre = <_BarisMasuk>[];
        for (final dynamic b in butirMasuk) {
          if (b is! Map) {
            throw const FormatException('Baris berkas sinkron tidak sah.');
          }
          final Map<String, dynamic> butir = b.cast<String, dynamic>();
          final String? nama = _teks(butir['tabel']);
          final String? uid = _teks(butir['id_lokal']);
          if (nama == null ||
              uid == null ||
              nama == tabelPotonganLampiranSinkron) {
            continue;
          }
          final JalurSinkron? j = _cari(nama);
          if (j == null) continue;
          final Map<String, Object?> isiMasuk =
              (butir['isi'] as Map?)?.cast<String, Object?>() ?? const {};
          if (j.saring != null && !j.saring!(isiMasuk)) continue;
          butir['dihapus'] = butir['dihapus'] == true;
          antre.add(_BarisMasuk(j, uid, butir, isiMasuk));
        }
        final int tertunda = await _terapkanAntrean(antre, dariBerkas: true);
        await _pulihkanTautan();
        return antre.length - tertunda;
      });
    } catch (_) {
      for (final File file in siap.berkasBaru) {
        try {
          if (await file.exists()) await file.delete();
        } catch (_) {
          // Berkas staged tetap terenkripsi dan tidak direferensikan database.
        }
      }
      if (await sementara.exists()) await sementara.delete(recursive: true);
      rethrow;
    }

    for (final MapEntry<String, String> e in siap.berkasLama.entries) {
      final LampiranData? sekarang = await (db.select(
        db.lampiran,
      )..where((t) => t.uid.equals(e.key))).getSingleOrNull();
      if (sekarang == null || sekarang.berkas != e.value) {
        await _hapusBerkasLampiranAman(e.value);
      }
    }
    for (final String uid in siap.uidDihapus) {
      await _hapusSidik('lampiran', uid);
      await _hapusSidikPotongan(uid);
    }
    for (final MapEntry<String, Map<String, Object?>> e
        in siap.sidikMetadata.entries) {
      await _simpanSidik('lampiran', e.key, _sidikPeta(e.value));
      for (final MapEntry<String, String> p
          in siap.sidikPotongan[e.key]?.entries ??
              const <MapEntry<String, String>>[]) {
        await _simpanSidik(tabelPotonganLampiranSinkron, p.key, p.value);
      }
    }
    if (await sementara.exists()) await sementara.delete(recursive: true);
    return masuk;
  }

  // ── baca & sidik ──────────────────────────────────────────────────────────

  /// Lupakan sidik isi SEMUA baris supaya sinkron berikutnya mengirim ULANG
  /// seluruh isi (bukan hanya yang berubah).
  ///
  /// Dipakai setelah kunci data DIPUTAR (perangkat dicabut): baris yang sudah
  /// ada di server masih tersandi dengan kunci LAMA. Kalau tidak dikirim ulang,
  /// HP lain yang sudah menerima kunci baru tidak bisa membuka data itu.
  /// Isi lokal sendiri tidak perlu diapa-apakan — di HP isi disimpan polos
  /// (dilindungi penyandian basis data), penyandian dilakukan saat MENGIRIM.
  Future<void> lupakanSidikSemua() async {
    await db.delete(db.sinkronSidik).go();
  }

  /// Jumlah sidik isi yang tersimpan — untuk uji & laporan.
  Future<int> jumlahSidik() async {
    final hasil = await db.select(db.sinkronSidik).get();
    return hasil.length;
  }

  Future<List<Map<String, Object?>>> _bacaSemua(String nama) async {
    final hasil = await db.customSelect('SELECT * FROM $nama').get();
    return hasil.map((b) => Map<String, Object?>.from(b.data)).toList();
  }

  Future<Map<String, String>> _sidikTersimpan(String nama) async {
    final hasil = await (db.select(
      db.sinkronSidik,
    )..where((t) => t.tabel.equals(nama))).get();
    return <String, String>{for (final b in hasil) b.uid: b.sidik};
  }

  void _pertahankanSidikPotongan(
    String uid,
    Map<String, String> lama,
    Map<String, String> baru,
  ) {
    for (final MapEntry<String, String> e in lama.entries) {
      if (e.key.startsWith('$uid:')) baru[e.key] = e.value;
    }
  }

  Future<void> _simpanSidik(String nama, String uid, String sidik) => db
      .into(db.sinkronSidik)
      .insertOnConflictUpdate(
        SinkronSidikCompanion.insert(
          tabel: nama,
          uid: uid,
          sidik: sidik,
          waktu: Value(DateTime.now()),
        ),
      );

  Future<void> _hapusSidik(String nama, String uid) => (db.delete(
    db.sinkronSidik,
  )..where((t) => t.tabel.equals(nama) & t.uid.equals(uid))).go();

  Future<void> _hapusSidikPotongan(String uid) async {
    final Map<String, String> sidik = await _sidikTersimpan(
      tabelPotonganLampiranSinkron,
    );
    for (final String id in sidik.keys) {
      if (id.startsWith('$uid:')) {
        await _hapusSidik(tabelPotonganLampiranSinkron, id);
      }
    }
  }

  /// Sidik isi pakai FNV-1a 64 bit — cukup untuk mendeteksi perubahan isi dan
  /// tidak butuh pustaka tambahan.
  static String _sidikPeta(Map<String, Object?> peta) {
    final kunci = peta.keys.toList()..sort();
    final buf = StringBuffer();
    for (final k in kunci) {
      buf.write(k);
      buf.write('=');
      buf.write(peta[k]?.toString() ?? '~');
      buf.write(';');
    }
    var h = 0xcbf29ce484222325;
    for (final b in utf8.encode(buf.toString())) {
      h ^= b;
      h = (h * 0x100000001b3) & 0xFFFFFFFFFFFFFFFF;
    }
    return h.toRadixString(16).padLeft(16, '0');
  }

  /// Isi yang dikirim ke server: kunci angka dibuang, kaitan dikirim sebagai uid
  /// induk (bukan id lokal).
  Future<Map<String, Object?>> _untukServer(
    JalurSinkron j,
    Map<String, Object?> baris,
  ) async {
    final peta = <String, Object?>{};
    final kunci = j.kolomKunci?.$name;
    for (final e in baris.entries) {
      if (kunci != null && e.key == kunci) continue;
      if (j.nama == 'lampiran' && e.key == 'berkas') {
        peta['berkas'] = '';
        continue;
      }
      final induk = j.kaitan[e.key];
      if (induk != null) {
        // Kolom kaitan berakhiran `_uid` menyimpan UID induk (mis. `dana_uid`,
        // `grup_uid`) → kirim APA ADANYA. Dulu kolom seperti ini dipaksa lewat
        // pemetaan id→uid (`int.tryParse('dps_…')` selalu gagal) sehingga yang
        // terkirim `null`, lalu HP penerima gagal menulisnya (SQLiteException
        // 1299 di HP Anda, 12 Okt 2026).
        if (_katianUid(e.key)) {
          peta[e.key] = e.value;
          continue;
        }
        final idLokal = e.value;
        if (idLokal == null) {
          peta[e.key] = null;
          continue;
        }
        peta[e.key] = await _uidDariId(induk, idLokal);
        continue;
      }
      peta[e.key] = e.value;
    }
    return peta;
  }

  String _waktuKirim(JalurSinkron j, Map<String, Object?> baris) {
    final nama = j.kolomDiubah?.$name;
    final v = nama == null ? null : baris[nama];
    if (v is int) {
      return DateTime.fromMillisecondsSinceEpoch(
        v * 1000,
        isUtc: true,
      ).toIso8601String();
    }
    if (v is String) {
      final t = DateTime.tryParse(v);
      if (t != null) return t.toUtc().toIso8601String();
    }
    return DateTime.now().toUtc().toIso8601String();
  }

  // ── terapkan perubahan dari server ────────────────────────────────────────

  /// Nama kolom yang benar-benar ada pada sebuah tabel, dibaca dari SKEMA
  /// Drift — bukan dari data yang masuk. Dipakai sebagai daftar putih sebelum
  /// nama kolom dari luar dipakai menyusun perintah SQL, supaya nama kolom
  /// palsu tidak pernah bisa menjadi perintah.
  final Map<String, Set<String>> _kolomSah = <String, Set<String>>{};

  Set<String> kolomSahTabel(String namaTabel) =>
      _kolomSah.putIfAbsent(namaTabel, () {
        for (final TableInfo t in db.allTables) {
          if (t.actualTableName == namaTabel) {
            return t.columnsByName.keys.toSet();
          }
        }
        return const <String>{};
      });

  /// Kolom kaitan berakhiran `_uid` menyimpan **uid induk** (mis. `dana_uid`,
  /// `grup_uid`) — bukan id angka seperti kolom `*_id`. Nilainya dikirim &
  /// ditulis APA ADANYA, tanpa pemetaan id↔uid.
  bool _katianUid(String kolom) => kolom.endsWith('_uid');

  /// Kolom WAJIB (NOT NULL). Menulis `null` ke kolom seperti ini menggagalkan
  /// SELURUH sinkron (SQLiteException 1299 di HP Anda, 12 Okt 2026).
  bool _kolomWajib(JalurSinkron j, String kolom) {
    final GeneratedColumn<Object>? c = j.tabel.columnsByName[kolom];
    return c != null && !c.$nullable;
  }

  /// Bentuk nama kolom yang SAH (huruf kecil, angka, garis bawah).
  static final RegExp _polaNamaKolom = RegExp(r'^[a-z_][a-z0-9_]*$');

  /// [dariBerkas] = true untuk jalur impor berkas sinkron. Di jalur itu berkas
  /// yang memuat nama kolom tidak dikenal DITOLAK (impor dibatalkan seluruhnya,
  /// tidak ada data masuk setengah) — sedangkan di jalur server kolom yang tidak
  /// dikenal cukup dilewati supaya versi aplikasi berbeda tetap bisa sinkron.
  Future<bool> _terapkan(
    JalurSinkron j,
    String uid,
    Map<String, dynamic> butir, {
    bool dariBerkas = false,
    Map<String, Object?>? isiTerbuka,
  }) async {
    if (butir['dihapus'] == true) {
      // D5: perintah hapus dari luar wajib terbukti (tombstone tersandi).
      // Impor berkas pilihan pengguna sendiri tidak diperiksa.
      if (!dariBerkas && !_hapusTerbukti(j.nama, uid, butir)) {
        hapusDitolak++;
        return true; // diabaikan: tidak menghapus apa pun
      }
      await db.customStatement(
        'DELETE FROM ${j.nama} WHERE ${j.kolomUid.$name} = ?',
        [uid],
      );
      await _hapusSidik(j.nama, uid);
      return true;
    }
    final isi =
        isiTerbuka ??
        bukaLapisanIsi(
          (butir['isi'] as Map?)?.cast<String, Object?>() ?? const {},
        );
    if (isi == null) {
      // Tersandi tetapi tidak bisa dibuka → jangan tulis apa pun.
      return false;
    }
    // KEAMANAN: nama kolom dari luar (server atau berkas sinkron kiriman orang
    // lain) DIBUANG bila tidak ada di skema tabel ini. Tanpa saringan ini,
    // nama kolom palsu bisa ikut menjadi perintah SQL (suntikan lewat
    // pengenal/identifier). Nilai tetap selalu lewat parameter `?`.
    final sah = kolomSahTabel(j.nama);
    final kolom = <String>[];
    final nilai = <Object?>[];
    // Baris ini sudah ada di HP ini? Dipakai untuk memutuskan: cukup lewati
    // kolom yang bermasalah, atau tahan SELURUH baris (baris baru tidak boleh
    // ditulis setengah).
    final ada = await db
        .customSelect(
          'SELECT 1 AS ada FROM ${j.nama} WHERE ${j.kolomUid.$name} = ? LIMIT 1',
          variables: [Variable<String>(uid)],
        )
        .getSingleOrNull();
    // Kolom WAJIB (NOT NULL) yang tidak punya nilai → baris BARU tidak boleh
    // ditulis; ditahan dulu sampai induknya turun.
    var wajibTanpaNilai = false;
    for (final e in isi.entries) {
      if (!sah.contains(e.key)) {
        if (dariBerkas && _polaNamaKolom.hasMatch(e.key)) {
          throw FormatException(
            'Berkas sinkron memuat kolom "${e.key}" yang tidak dikenal pada '
            'tabel ${j.nama}. Impor dibatalkan supaya tidak ada data yang '
            'masuk setengah.',
          );
        }
        continue;
      }
      if (e.key == 'uid') continue;
      if (e.key == j.kolomKunci?.$name) continue;
      final induk = j.kaitan[e.key];
      if (induk != null && e.value != null) {
        // Kolom kaitan berakhiran `_uid` menyimpan UID induk → tulis APA
        // ADANYA (tidak dipetakan ke id lokal seperti kolom `*_id`).
        if (_katianUid(e.key)) {
          kolom.add(e.key);
          nilai.add('${e.value}');
          continue;
        }
        final idLokal = await _idDariUid(induk, '${e.value}');
        if (idLokal == null) {
          // Induk belum ada di HP ini → tahan kaitannya, jangan pasang salah.
          await _catatTautanBelum(j.nama, uid, e.key, '${e.value}');
          if (ada == null && _kolomWajib(j, e.key)) wajibTanpaNilai = true;
          continue;
        }
        kolom.add(e.key);
        nilai.add(idLokal);
        continue;
      }
      if (e.value == null && _kolomWajib(j, e.key)) {
        // JANGAN pernah menulis null ke kolom WAJIB. Baris baru → tahan dulu;
        // baris lama → lewati kolomnya (nilai lama dipertahankan). Inilah yang
        // dulu meledak jadi SQLiteException 1299 di HP Anda (12 Okt 2026).
        if (ada == null) wajibTanpaNilai = true;
        continue;
      }
      kolom.add(e.key);
      nilai.add(e.value);
    }

    if (wajibTanpaNilai) {
      // Baris baru tanpa kolom wajib → tahan, coba lagi pada sinkron berikutnya
      // (induknya biasanya turun pada jalur yang sama, yang urutannya lebih dulu).
      return false;
    }

    if (ada != null) {
      final set = kolom.map((k) => '$k = ?').join(', ');
      await db.customStatement(
        'UPDATE ${j.nama} SET $set WHERE ${j.kolomUid.$name} = ?',
        [...nilai, uid],
      );
    } else {
      final semuaKolom = [...kolom, j.kolomUid.$name];
      final tanda = List.filled(semuaKolom.length, '?').join(', ');
      await db.customStatement(
        'INSERT INTO ${j.nama} (${semuaKolom.join(', ')}) VALUES ($tanda)',
        [...nilai, uid],
      );
    }

    // Sidik dari keadaan lokal sesudah ditulis, supaya baris ini tidak
    // dikirim balik ke server (tidak ada pantulan).
    final baris = await _bacaSatu(j, uid);
    if (baris != null && j.nama != 'lampiran') {
      final peta = await _untukServer(j, baris);
      await _simpanSidik(j.nama, uid, _sidikPeta(peta));
    }
    return true;
  }

  Future<Map<String, Object?>?> _bacaSatu(JalurSinkron j, String uid) async {
    final hasil = await db
        .customSelect(
          'SELECT * FROM ${j.nama} WHERE ${j.kolomUid.$name} = ? LIMIT 1',
          variables: [Variable<String>(uid)],
        )
        .getSingleOrNull();
    return hasil == null ? null : Map<String, Object?>.from(hasil.data);
  }

  // ── kaitan ────────────────────────────────────────────────────────────────
  Future<String?> _uidDariId(String namaInduk, Object? idLokal) async {
    final j = _cariInduk(namaInduk);
    if (j == null) return null;
    final kunci = j.kolomKunci?.$name ?? 'id';
    final hasil = await db
        .customSelect(
          'SELECT ${j.kolomUid.$name} AS uid FROM ${j.nama} WHERE $kunci = ? LIMIT 1',
          variables: [Variable<int>(int.tryParse('$idLokal') ?? -1)],
        )
        .getSingleOrNull();
    return hasil?.read<String?>('uid');
  }

  Future<int?> _idDariUid(String namaInduk, String uid) async {
    final j = _cariInduk(namaInduk);
    if (j == null) return null;
    final kunci = j.kolomKunci?.$name ?? 'id';
    final hasil = await db
        .customSelect(
          'SELECT $kunci AS kunci FROM ${j.nama} WHERE ${j.kolomUid.$name} = ? LIMIT 1',
          variables: [Variable<String>(uid)],
        )
        .getSingleOrNull();
    return hasil?.read<int?>('kunci');
  }

  Future<void> _catatTautanBelum(
    String nama,
    String uid,
    String kolom,
    String uidInduk,
  ) => db
      .into(db.sinkronTautanBelum)
      .insertOnConflictUpdate(
        SinkronTautanBelumCompanion.insert(
          tabel: nama,
          uid: uid,
          kolom: kolom,
          uidInduk: uidInduk,
        ),
      );

  /// Coba pasang kaitan yang tertunda (dipanggil di awal tiap sinkron).
  Future<void> _pulihkanTautan() async {
    final tertunda = await db.select(db.sinkronTautanBelum).get();
    for (final t in tertunda) {
      final j = _cari(t.tabel);
      if (j == null) continue;
      final idLokal = await _idDariUid(j.kaitan[t.kolom] ?? '', t.uidInduk);
      if (idLokal == null) continue;
      await db.customStatement(
        'UPDATE ${j.nama} SET ${t.kolom} = ? WHERE ${j.kolomUid.$name} = ?',
        [idLokal, t.uid],
      );
      await (db.delete(db.sinkronTautanBelum)..where(
            (x) =>
                x.tabel.equals(t.tabel) &
                x.uid.equals(t.uid) &
                x.kolom.equals(t.kolom),
          ))
          .go();
    }
  }

  static String? _teks(Object? v) =>
      v is String ? v : (v == null ? null : '$v');

  static String _uidBaru() {
    final b = List<int>.generate(16, (_) => _acak.nextInt(256));
    return b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
  }
}
