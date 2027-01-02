// Dipecah dari sinkron_semua.dart (audit P3-5: berkas > 1.000 baris).
// Extension di pustaka yang sama: tetap memakai anggota privat kelas.
part of 'sinkron_semua.dart';

extension _SidikSinkron on SinkronSemua {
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
                    aad: SinkronSemua.aadBaris('${p['tabel']}', '${p['id_lokal']}')))
            : (kunci == null
                ? petaPolos
                : sandikanPeta(kunci, petaPolos,
                    aad: SinkronSemua.aadBaris('${p['tabel']}', '${p['id_lokal']}'))),
      });
    }
    return keluar;
  }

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
    final teks = bukaSandian(kunci, tersandi, aad: SinkronSemua.aadBaris(tabel, uid));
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
    var uid = SinkronSemua._teks(baris[kolomUid]);
    if (uid != null && uid.isNotEmpty) return uid;
    uid = SinkronSemua._uidBaru();
    final kunci = kolomKunci ?? 'id';
    await db.customStatement(
      'UPDATE $nama SET $kolomUid = ? WHERE $kunci = ?',
      [uid, baris[kunci]],
    );
    baris[kolomUid] = uid;
    return uid;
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
}
