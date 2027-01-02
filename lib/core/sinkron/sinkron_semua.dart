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
part 'sinkron_lampiran.dart';
part 'sinkron_sidik.dart';
part 'sinkron_jalan.dart';
part 'sinkron_model.dart';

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



  // ── baca & sidik ──────────────────────────────────────────────────────────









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
}
