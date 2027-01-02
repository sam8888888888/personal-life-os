// Dipecah dari sinkron_semua.dart (audit P3-5: berkas > 1.000 baris).
// Extension di pustaka yang sama: tetap memakai anggota privat kelas.
part of 'sinkron_semua.dart';

extension _JalanSinkron on SinkronSemua {
  Future<HasilSinkron> _jalan({
    required String token,
    required int batasPerKirim,
    required Directory sementara,
  }) async {
    final sejak = int.tryParse(await pengaturan.baca(SinkronSemua.kunciRevisi) ?? '') ?? 0;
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
          final String sidik = SinkronSemua._sidikPeta(peta);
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
            final String sidikPotongan = SinkronSemua._sidikPeta(isiPotongan);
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
        final sidik = SinkronSemua._sidikPeta(peta);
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
            SinkronSemua._teks(isiPaket['_sidik']) ??
                SinkronSemua._sidikPeta(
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
      final String? nama = SinkronSemua._teks(butir['tabel']);
      final String? uid = SinkronSemua._teks(butir['id_lokal']);
      if (nama == null || uid == null || !sudah.add('$nama|$uid')) continue;

      if (nama == 'lampiran') {
        final Map<String, Object?> mentah =
            (butir['isi'] as Map?)?.cast<String, Object?>() ?? const {};
        final Map<String, Object?>? peta =
            bukaLapisanIsi(mentah, aad: SinkronSemua.aadBaris('lampiran', uid));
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
          bukaLapisanIsi(mentah, aad: SinkronSemua.aadBaris(nama, uid));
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
      final String? sha = SinkronSemua._teks(peta[_kunciShaLampiran]);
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
          '${sementaraMentah.path}${Platform.pathSeparator}${SinkronSemua._uidBaru()}.raw',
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
            '${folder.path}${Platform.pathSeparator}sinkron_${SinkronSemua._uidBaru()}.enc',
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
      await _simpanSidik('lampiran', uid, SinkronSemua._sidikPeta(petaSidik));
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
    await pengaturan.simpan(SinkronSemua.kunciRevisi, '$revisiDisimpan');
    await pengaturan.simpan(SinkronSemua.kunciTerakhir, DateTime.now().toIso8601String());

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
}
