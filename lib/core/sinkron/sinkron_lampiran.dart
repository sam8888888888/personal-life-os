// Dipecah dari sinkron_semua.dart (audit P3-5: berkas > 1.000 baris).
// Extension di pustaka yang sama: tetap memakai anggota privat kelas.
part of 'sinkron_semua.dart';

extension _LampiranSinkron on SinkronSemua {
  Future<bool> _catatPotonganLampiran(
    Map<String, dynamic> butir,
    Directory sementara,
    Map<String, Map<int, _PotonganLampiranMasuk>> hasil,
  ) async {
    final String uidBaris = SinkronSemua._teks(butir['id_lokal']) ?? '';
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
        aad: SinkronSemua.aadBaris(tabelPotonganLampiranSinkron, uidBaris));
    if (peta == null) return false;

    final String? uidLampiran = SinkronSemua._teks(peta['lampiran_uid']);
    final int? indeks = (peta['indeks'] as num?)?.toInt();
    final int? jumlah = (peta['jumlah'] as num?)?.toInt();
    final String? sha = SinkronSemua._teks(peta['sha256']);
    final String? shaPotongan = SinkronSemua._teks(peta['sha256_potongan']);
    final String? data = SinkronSemua._teks(peta['data']);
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
      '${sementara.path}${Platform.pathSeparator}${SinkronSemua._uidBaru()}.part',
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
      sidik: SinkronSemua._sidikPeta(petaSidik),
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
        final String? tabel = SinkronSemua._teks(butir['tabel']);
        final String? uid = SinkronSemua._teks(butir['id_lokal']);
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
        final String? uidLampiran = SinkronSemua._teks(peta['lampiran_uid']);
        final int? indeks = (peta['indeks'] as num?)?.toInt();
        final int? jumlah = (peta['jumlah'] as num?)?.toInt();
        final String? sha = SinkronSemua._teks(peta['sha256']);
        final String? shaPotongan = SinkronSemua._teks(peta['sha256_potongan']);
        final String? data = SinkronSemua._teks(peta['data']);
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

        final String? sha = SinkronSemua._teks(peta[_kunciShaLampiran]);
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
          '${sementara.path}${Platform.pathSeparator}${SinkronSemua._uidBaru()}.raw',
        );
        final IOSink tulis = polos.openWrite();
        for (var i = 0; i < jumlah; i++) {
          final Map<String, Object?> p = tersedia[i]!;
          final Object? decoded = p['_bytesDecoded'];
          final String? shaPotongan = SinkronSemua._teks(p['sha256_potongan']);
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
          '${folder.path}${Platform.pathSeparator}sinkron_${SinkronSemua._uidBaru()}.enc',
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
            '$uid:$i': SinkronSemua._sidikPeta(<String, Object?>{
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
    final String? path = SinkronSemua._teks(baris['berkas']);
    if (path == null || path.isEmpty) return null;
    final File sumber = File(path);
    if (!await sumber.exists()) return null;

    final String akar = await (await _folderLampiran()).resolveSymbolicLinks();
    final String nyata = await sumber.resolveSymbolicLinks();
    if (!nyata.startsWith('$akar${Platform.pathSeparator}')) {
      throw StateError('Lampiran berada di luar folder aman aplikasi.');
    }

    final File polos = File(
      '${sementara.path}${Platform.pathSeparator}${SinkronSemua._uidBaru()}.raw',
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
}
