// Dipecah dari database.dart (audit P3-5: berkas > 1.000 baris).
// Extension di pustaka yang sama: tetap memakai anggota privat kelas.
part of 'database.dart';

extension _MigrasiBasisData on AppDatabase {
  /// Buat empat tabel v19. Diperiksa satu per satu (`_tabelAda`) karena
  /// sebagian basis data lama dibuat dari definisi tabel TERBARU — tanpa
  /// pemeriksaan ini migrasi bisa gagal `table already exists`.
  Future<void> _buatTabelV19(Migrator m) async {
    if (!await _tabelAda('kotak_masuk')) await m.createTable(kotakMasuk);
    if (!await _tabelAda('catatan_harian')) await m.createTable(catatanHarian);
    if (!await _tabelAda('tautan')) await m.createTable(tautan);
    if (!await _tabelAda('sorotan')) await m.createTable(sorotan);
  }

  /// Indeks v19 lewat SQL mentah + `IF NOT EXISTS` (aturan PB-05/PB-07):
  /// jaminan unik tidak boleh bergantung pada hasil regenerasi `build_runner`.
  Future<void> _pasangIndeksV19() async {
    const List<String> daftar = <String>[
      // Kotak masuk
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_km_uid ON kotak_masuk(uid)',
      'CREATE INDEX IF NOT EXISTS idx_km_status ON kotak_masuk(status)',
      'CREATE INDEX IF NOT EXISTS idx_km_dibuat ON kotak_masuk(dibuat_pada)',
      'CREATE INDEX IF NOT EXISTS idx_km_antre '
          'ON kotak_masuk(status, dibuat_pada)',
      'CREATE INDEX IF NOT EXISTS idx_km_tujuan '
          'ON kotak_masuk(tujuan_tabel, tujuan_uid)',
      // Catatan harian
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_ch_uid ON catatan_harian(uid)',
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_ch_tanggal '
          'ON catatan_harian(tanggal_kunci)',
      'CREATE INDEX IF NOT EXISTS idx_ch_isi_ada '
          "ON catatan_harian(tanggal_kunci) WHERE isi <> ''",
      // Tautan (idx_tautan_balik = panel "Dirujuk oleh")
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_tautan_uid ON tautan(uid)',
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_tautan_pasangan '
          "ON tautan(entitas_a, uid_a, entitas_b, uid_b, COALESCE(label, ''))",
      'CREATE INDEX IF NOT EXISTS idx_tautan_maju ON tautan(entitas_a, uid_a)',
      'CREATE INDEX IF NOT EXISTS idx_tautan_balik ON tautan(entitas_b, uid_b)',
      'CREATE INDEX IF NOT EXISTS idx_tautan_usulan '
          'ON tautan(usulan) WHERE usulan = 1',
      // Sorotan
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_sorotan_uid ON sorotan(uid)',
      'CREATE INDEX IF NOT EXISTS idx_sorotan_pemilik '
          'ON sorotan(entitas, entitas_uid)',
    ];
    for (final String sql in daftar) {
      await customStatement(sql);
    }
  }

  /// Pindahkan `tautan_pengetahuan` (id angka) ke `tautan` (uid).
  ///
  /// Tahan dijalankan dua kali (indeks unik pasangan + `NOT EXISTS`); jenis
  /// entitas yang tidak dikenal DILEWATI — uid tidak pernah dikarang. Tabel
  /// lama dipertahankan apa adanya sebagai jalur mundur.
  Future<void> _backfillTautanV19() async {
    if (!await _tabelAda('tautan_pengetahuan')) return;
    const Map<String, String> petaTabel = <String, String>{
      'catatan': 'catatan_pengetahuan',
      'pengetahuan': 'catatan_pengetahuan',
      'keputusan': 'keputusan',
      'bacaan': 'bacaan',
      'kartu': 'kartu_ulangan',
      'pembelajaran': 'catatan_pengetahuan',
    };
    const Map<String, String> petaKolomId = <String, String>{
      'catatan_pengetahuan': 'id',
      'keputusan': 'id',
      'bacaan': 'id',
      'kartu_ulangan': 'id',
    };
    final List<QueryRow> baris = await customSelect(
      'SELECT jenis_a, id_a, judul_a, jenis_b, id_b, judul_b, label, uid '
      'FROM tautan_pengetahuan',
    ).get();
    int dipindah = 0;
    int dilewati = 0;
    for (final QueryRow r in baris) {
      final String? tabelA = petaTabel[r.read<String?>('jenis_a') ?? ''];
      final String? tabelB = petaTabel[r.read<String?>('jenis_b') ?? ''];
      if (tabelA == null || tabelB == null) {
        dilewati++;
        continue;
      }
      final String? uidA =
          await _uidDari(tabelA, petaKolomId[tabelA], r.read<int>('id_a'));
      final String? uidB =
          await _uidDari(tabelB, petaKolomId[tabelB], r.read<int>('id_b'));
      if (uidA == null || uidB == null) {
        dilewati++;
        continue;
      }
      if (uidA == uidB && tabelA == tabelB) {
        dilewati++;
        continue;
      }
      await customInsert(
        'INSERT OR IGNORE INTO tautan '
        '(uid, entitas_a, uid_a, judul_a, entitas_b, uid_b, judul_b, sumber, '
        'label, usulan, dibuat_pada) '
        'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, 0, ?)',
        variables: <Variable>[
          Variable<String>(r.read<String?>('uid') ?? 'tautan-lama-${r.read<int>('id')}'),
          Variable<String>(tabelA),
          Variable<String>(uidA),
          Variable<String>(r.read<String?>('judul_a') ?? ''),
          Variable<String>(tabelB),
          Variable<String>(uidB),
          Variable<String>(r.read<String?>('judul_b') ?? ''),
          const Variable<String>('impor'),
          Variable<String>(r.read<String?>('label')),
          Variable<int>(DateTime.now().millisecondsSinceEpoch ~/ 1000),
        ],
      );
      dipindah++;
    }
    if (dipindah > 0 || dilewati > 0) {
      debugPrint('backfill v19: $dipindah tautan dipindahkan, $dilewati '
          'dilewati (entitas tanpa uid nyata tidak dikarang)');
    }
  }

  /// Ambil `uid` sebuah baris dari tabel sumber lewat id angkanya.
  ///
  /// `null` bila tabelnya TIDAK punya kolom `uid` (mis. `catatan_pengetahuan`,
  /// `keputusan`, `bacaan`, `kartu_ulangan` hari ini) atau barisnya tidak ada.
  /// Nilai uid **tidak pernah dikarang** — tautan tanpa uid nyata dilewati dan
  /// jumlahnya dilaporkan.
  Future<String?> _uidDari(String tabel, String? kolomId, int id) async {
    if (kolomId == null) return null;
    if (!await _tabelAda(tabel)) return null;
    if (!await _kolomAda(tabel, 'uid')) return null;
    try {
      final QueryRow r = await customSelect(
        'SELECT uid FROM $tabel WHERE $kolomId = ? LIMIT 1',
        variables: <Variable>[Variable<int>(id)],
      ).getSingle();
      return r.read<String?>('uid');
    } catch (_) {
      return null;
    }
  }

  /// PB-05 & PB-07: indeks unik penjaga integritas.
  ///
  /// Dipasang lewat SQL (bukan anotasi tabel) karena `database.g.dart` dilacak
  /// git: build_runner dipakai untuk membuat tabel, tetapi jaminan unik sengaja
  /// TIDAK bergantung pada hasil regenerasi (aturan "never-regenerate" PB-05/PB-07).
  Future<void> _pasangIndeksUnik() async {
    await customStatement('CREATE UNIQUE INDEX IF NOT EXISTS idx_riwayat_periode '
        'ON riwayat_pembayaran(tagihan_id, periode_jatuh_tempo)');
    await customStatement('CREATE UNIQUE INDEX IF NOT EXISTS idx_pemasukan_bulan '
        'ON pemasukan_bulanan(bulan)');
  }

  /// Skema v5 (FR-82): keunikan pengenal stabil visi & area hidup.
  Future<void> _pasangIndeksUnikV5() async {
    await customStatement(
        'CREATE UNIQUE INDEX IF NOT EXISTS idx_visi_id ON visi(id_visi)');
    await customStatement('CREATE UNIQUE INDEX IF NOT EXISTS idx_area_id '
        'ON area_hidup(id_area)');
  }

  /// Skema v3: tabel baru dibuat di sini (urutan tidak penting, tidak ada FK
  /// yang ditegakkan SQLite secara default di proyek ini).
  Future<void> _buatTabelV3(Migrator m) async {
    await m.createTable(kategoriTransaksi);
    await m.createTable(transaksi);
    await m.createTable(anggaranBulanan);
    await m.createTable(langganan);
    await m.createTable(aset);
    await m.createTable(kewajiban);
    await m.createTable(nilaiAsetBulanan);
    await m.createTable(nilaiKewajibanBulanan);
  }

  /// Skema v3: indeks unik — jaminan "satu baris per kunci bisnis"
  /// (mengikuti gaya PB-05/PB-07: SQL, bukan anotasi tabel).
  ///
  /// Catatan: indeks unik pada kolom nullable (mis. `langganan(tagihan_id)`)
  /// tetap mengizinkan banyak NULL di SQLite — itu yang diinginkan (banyak
  /// langganan tanpa tagihan tertaut).
  Future<void> _pasangIndeksUnikV3() async {
    // Kategori transaksi
    await customStatement('CREATE UNIQUE INDEX IF NOT EXISTS idx_kt_kode '
        'ON kategori_transaksi(kode)');
    await customStatement('CREATE UNIQUE INDEX IF NOT EXISTS idx_kt_jenis_nama '
        'ON kategori_transaksi(jenis, nama)');
    // Transaksi
    await customStatement('CREATE UNIQUE INDEX IF NOT EXISTS idx_trx_id '
        'ON transaksi(id_transaksi)');
    await customStatement('CREATE INDEX IF NOT EXISTS idx_trx_tanggal '
        'ON transaksi(tanggal)');
    // Anggaran
    await customStatement(
        'CREATE UNIQUE INDEX IF NOT EXISTS idx_anggaran_periode_kategori '
        'ON anggaran_bulanan(periode, kategori_id)');
    // Langganan
    await customStatement('CREATE UNIQUE INDEX IF NOT EXISTS idx_langganan_id '
        'ON langganan(id_langganan)');
    await customStatement(
        'CREATE UNIQUE INDEX IF NOT EXISTS idx_langganan_tagihan '
        'ON langganan(tagihan_id)');
    // Aset & kewajiban
    await customStatement('CREATE UNIQUE INDEX IF NOT EXISTS idx_aset_id '
        'ON aset(id_aset)');
    await customStatement('CREATE UNIQUE INDEX IF NOT EXISTS idx_kewajiban_id '
        'ON kewajiban(id_kewajiban)');
    // Riwayat nilai bulanan
    await customStatement(
        'CREATE UNIQUE INDEX IF NOT EXISTS idx_nilai_aset_bulan '
        'ON nilai_aset_bulanan(aset_id, bulan)');
    await customStatement('CREATE UNIQUE INDEX IF NOT EXISTS idx_nilai_aset_idem '
        'ON nilai_aset_bulanan(idempotensi)');
    await customStatement(
        'CREATE UNIQUE INDEX IF NOT EXISTS idx_nilai_kewajiban_bulan '
        'ON nilai_kewajiban_bulanan(kewajiban_id, bulan)');
    await customStatement(
        'CREATE UNIQUE INDEX IF NOT EXISTS idx_nilai_kewajiban_idem '
        'ON nilai_kewajiban_bulanan(idempotensi)');
  }

  /// Kategori bawaan penyedia layanan Indonesia (FR-05 template lokal).
  Future<void> _seedKategori() async {
    final seed = [
      ('PLN', 'bolt', '#F5A623'),
      ('PDAM', 'water_drop', '#4A90D9'),
      ('BPJS', 'health_and_safety', '#4CAF50'),
      ('Internet & TV', 'wifi', '#7B68EE'),
      ('Ponsel', 'smartphone', '#F06292'),
      ('Kartu kredit', 'credit_card', '#9E9E9E'),
      ('Langganan', 'subscriptions', '#00ACC1'),
      ('Kendaraan', 'directions_car', '#5C6BC0'),
      ('Sekolah', 'school', '#FFB74D'),
      ('Rumah tangga', 'home', '#8D6E63'),
    ];
    final ada = await (selectOnly(kategori)..addColumns([kategori.id])).get();
    if (ada.isNotEmpty) return;
    for (final (i, s) in seed.indexed) {
      await into(kategori).insert(KategoriCompanion.insert(
        uid: Value(uidKategoriBawaan[s.$1]),
        nama: s.$1,
        ikon: Value(s.$2),
        warna: Value(s.$3),
        urutan: Value(i),
      ));
    }
  }

  /// Skema v4: 23 tabel baru pilar kehidupan (V2).
  /// Skema v8 (FR-107): kolom sisa obat pada tabel obat yang sudah ada.
  Future<void> _tambahKolomV8(Migrator m) async {
    // Sebagian basis data lama dibuat dari definisi tabel terbaru, jadi
    // kolomnya bisa sudah ada walau versinya masih di bawah 8 — diperiksa
    // dulu supaya migrasi tidak pernah gagal karena kolom kembar.
    if (!await _tabelAda('obat')) return;
    final kolom = await customSelect("PRAGMA table_info(obat)").get();
    final nama = kolom.map((r) => (r.data['name'] as String?) ?? '').toSet();
    if (!nama.contains('sisa')) await m.addColumn(obat, obat.sisa);
    if (!nama.contains('sisa_diperbarui_pada')) {
      await m.addColumn(obat, obat.sisaDiperbaruiPada);
    }
  }

  /// Skema v9 (batch 3): delapan tabel baru — pengetahuan (FR-118…FR-123) dan
  /// catatan makan (FR-110) + suasana hati (FR-112).
  ///
  /// Dibuat dengan pemeriksaan keberadaan tabel lebih dulu: sebagian basis data
  /// lama dibangun dari definisi tabel terbaru, jadi tabelnya bisa sudah ada.
  Future<void> _buatTabelV9(Migrator m) async {
    final Map<String, TableInfo<Table, dynamic>> tabel = {
      'catatan_pengetahuan': catatanPengetahuan,
      'keputusan': keputusan,
      'pembelajaran': pembelajaran,
      'kartu_ulangan': kartuUlangan,
      'bacaan': bacaan,
      'tautan_pengetahuan': tautanPengetahuan,
      'catatan_makan': catatanMakan,
      'suasana_hati': suasanaHati,
    };
    for (final masuk in tabel.entries) {
      if (await _tabelAda(masuk.key)) continue;
      await m.createTable(masuk.value);
    }
  }

  /// Skema v10 (FR-150): kolom `uid` pada tabel lama + tabel sidik/tautan
  /// pendukung sinkron. Semua kolom baru nullable — tidak ada data yang diubah.
  Future<void> _buatTabelV10(Migrator m) async {
    for (final masuk in <String, TableInfo<Table, dynamic>>{
      'sinkron_sidik': sinkronSidik,
      'sinkron_tautan_belum': sinkronTautanBelum,
    }.entries) {
      if (await _tabelAda(masuk.key)) continue;
      await m.createTable(masuk.value);
    }
    final Map<String, TableInfo<Table, dynamic>> perluUid = {
      'riwayat_pembayaran': riwayatPembayaran,
      'pemasukan_bulanan': pemasukanBulanan,
      'kategori_transaksi': kategoriTransaksi,
      'transaksi': transaksi,
      'anggaran_bulanan': anggaranBulanan,
      'langganan': langganan,
      'aset': aset,
      'kewajiban': kewajiban,
      'nilai_aset_bulanan': nilaiAsetBulanan,
      'nilai_kewajiban_bulanan': nilaiKewajibanBulanan,
      'visi': visi,
      'area_hidup': areaHidup,
      'tujuan': tujuan,
      'proyek': proyek,
      'tugas': tugas,
      'kebiasaan': kebiasaan,
      'log_kebiasaan': logKebiasaan,
      'perawatan': perawatan,
      'ukuran_tubuh': ukuranTubuh,
      'aktivitas': aktivitas,
      'tidur': tidur,
      'catatan_air': catatanAir,
      'dokumen': dokumen,
      'pembayaran_kewajiban': pembayaranKewajiban,
      'pengeluaran_terencana': pengeluaranTerencana,
      'log_puasa': logPuasa,
      'log_quran': logQuran,
      'log_dzikir': logDzikir,
      'refleksi_muhasabah': refleksiMuhasabah,
      'catatan_kesehatan': catatanKesehatan,
    };
    for (final masuk in perluUid.entries) {
      if (await _kolomAda(masuk.key, 'uid')) continue;
      final kolomUid = masuk.value.$columns
          .firstWhere((k) => k.$name == 'uid');
      await m.addColumn(masuk.value, kolomUid);
    }
  }

  /// Skema v12 (FR-124…FR-127): aset fisik + riwayat perawatan berbiaya.
  ///
  /// Aman dijalankan ulang: tabel lewat `_tabelAda`, kolom lewat `_kolomAda`
  /// (PRAGMA). Sebagian basis data lama dibuat dari definisi tabel terbaru,
  /// jadi tanpa pemeriksaan itu `addColumn` bisa meledak `duplicate column
  /// name` dan update aplikasi di HP gagal.
  Future<void> _buatTabelV12(Migrator m) async {
    if (!await _tabelAda('riwayat_perawatan_aset')) {
      await m.createTable(riwayatPerawatanAset);
    }
    final Map<String, TableInfo<Table, dynamic>> tabelSasaran = {
      'aset': aset,
      'perawatan': perawatan,
    };
    const Map<String, List<String>> kolomPerlu = {
      'aset': [
        'nomor_seri',
        'tanggal_beli',
        'harga_beli_sen',
        'garansi_sampai',
        'masa_pakai_bulan',
        'lokasi',
      ],
      'perawatan': ['aset_id'],
    };
    for (final masuk in tabelSasaran.entries) {
      for (final namaKolom in kolomPerlu[masuk.key] ?? const <String>[]) {
        if (await _kolomAda(masuk.key, namaKolom)) continue;
        final kolom = masuk.value.$columns
            .firstWhere((k) => k.$name == namaKolom);
        await m.addColumn(masuk.value, kolom);
      }
    }
  }

  /// Skema v14 (FR-144/145): tinjauan mingguan & arsip laporan bulanan.
  ///
  /// Aman dijalankan ulang: tabel lewat `_tabelAda`.
  Future<void> _buatTabelV14(Migrator m) async {
    final Map<String, TableInfo<Table, dynamic>> baru = {
      'tinjauan_mingguan': tinjauanMingguan,
      'arsip_laporan_bulanan': arsipLaporanBulanan,
    };
    for (final masuk in baru.entries) {
      if (await _tabelAda(masuk.key)) continue;
      await m.createTable(masuk.value);
    }
  }

  /// Skema v13 (FR-108/117/131): keluarga, profil kesehatan, catatan medis.
  ///
  /// Aman dijalankan ulang: tabel lewat `_tabelAda`, kolom lewat `_kolomAda`.
  Future<void> _buatTabelV13(Migrator m) async {
    final Map<String, TableInfo<Table, dynamic>> baru = {
      'anggota_keluarga': anggotaKeluarga,
      'profil_kesehatan': profilKesehatan,
      'catatan_medis': catatanMedis,
    };
    for (final masuk in baru.entries) {
      if (await _tabelAda(masuk.key)) continue;
      await m.createTable(masuk.value);
    }
    final Map<String, TableInfo<Table, dynamic>> tabelSasaran = {
      'tagihan': tagihan,
      'tugas': tugas,
    };
    const Map<String, List<String>> kolomPerlu = {
      'tagihan': ['pemilik_id', 'penanggung_jawab_id'],
      'tugas': ['pemilik_id', 'penanggung_jawab_id'],
    };
    for (final masuk in tabelSasaran.entries) {
      for (final namaKolom in kolomPerlu[masuk.key] ?? const <String>[]) {
        if (await _kolomAda(masuk.key, namaKolom)) continue;
        final kolom = masuk.value.$columns
            .firstWhere((k) => k.$name == namaKolom);
        await m.addColumn(masuk.value, kolom);
      }
    }
  }

  /// Skema v15 (FR-84/97): kolom energi/fokus/jam produktif pada `tidur`,
  /// plus tabel `rencana_ibadah` & `persiapan_ibadah`.
  ///
  /// Aman dijalankan ulang: tabel lewat `_tabelAda`, kolom lewat `_kolomAda`
  /// (PRAGMA) — sebagian basis data dibuat dari definisi tabel terbaru sehingga
  /// `addColumn` tanpa pemeriksaan bisa meledak `duplicate column name`.
  Future<void> _buatTabelV15(Migrator m) async {
    final Map<String, TableInfo<Table, dynamic>> baru = {
      'rencana_ibadah': rencanaIbadah,
      'persiapan_ibadah': persiapanIbadah,
    };
    for (final masuk in baru.entries) {
      if (await _tabelAda(masuk.key)) continue;
      await m.createTable(masuk.value);
    }
    const kolomPerlu = ['energi', 'fokus', 'jam_produktif_menit'];
    for (final namaKolom in kolomPerlu) {
      if (await _kolomAda('tidur', namaKolom)) continue;
      final kolom = tidur.$columns.firstWhere((k) => k.$name == namaKolom);
      await m.addColumn(tidur, kolom);
    }
  }

  /// Skema v16 (FR-133/134/135). Aman dijalankan ulang: tabel lewat
  /// `_tabelAda`, kolom lewat `_kolomAda` (PRAGMA) — sebagian basis data dibuat
  /// dari definisi tabel terbaru sehingga `addColumn` tanpa pemeriksaan bisa
  /// meledak `duplicate column name`.
  /// v17 (FR-47/48/55) — 7 tabel baru: dana persiapan + setoran, grup
  /// patungan (anggota/belanja/bagian), dan delegasi pengingat.
  ///
  /// FR-54 tidak menambah tabel: pengingat obat memakai `obat`,
  /// `jadwal_obat`, `minum_obat` dari FR-106.
  /// v18 (FR-43/56/39) — 5 tabel baru: rumah tangga & tagihan bersama,
  /// bagian tagihan rumah, izin sub-akses keluarga, hasil pemindaian bank.
  Future<void> _buatTabelV18(Migrator m) async {
    final Map<String, TableInfo<Table, dynamic>> baru = {
      'rumah_tangga': rumahTangga,
      'tagihan_rumah_bersama': tagihanRumahBersama,
      'bagian_tagihan_rumah': bagianTagihanRumah,
      'izin_sub_akses_keluarga': izinSubAksesKeluarga,
      'pemindaian_bank': pemindaianBank,
    };
    for (final masuk in baru.entries) {
      if (await _tabelAda(masuk.key)) continue;
      await m.createTable(masuk.value);
    }
  }

  Future<void> _buatTabelV17(Migrator m) async {
    final Map<String, TableInfo<Table, dynamic>> baru = {
      'dana_persiapan': danaPersiapan,
      'setoran_dana': setoranDana,
      'grup_patungan': grupPatungan,
      'anggota_patungan': anggotaPatungan,
      'belanja_patungan': belanjaPatungan,
      'bagian_patungan': bagianPatungan,
      'delegasi_pengingat': delegasiPengingat,
    };
    for (final masuk in baru.entries) {
      if (await _tabelAda(masuk.key)) continue;
      await m.createTable(masuk.value);
    }
  }

  Future<void> _buatTabelV16(Migrator m) async {
    final Map<String, TableInfo<Table, dynamic>> baru = {
      'perjalanan': perjalanan,
      'item_perjalanan': itemPerjalanan,
      'catatan_perjalanan': catatanPerjalanan,
      'tanggung_jawab_rumah': tanggungJawabRumah,
    };
    for (final masuk in baru.entries) {
      if (await _tabelAda(masuk.key)) continue;
      await m.createTable(masuk.value);
    }
    if (!await _kolomAda('transaksi', 'perjalanan_uid')) {
      final kolom =
          transaksi.$columns.firstWhere((k) => k.$name == 'perjalanan_uid');
      await m.addColumn(transaksi, kolom);
    }
  }

  /// Cek keberadaan kolom (PRAGMA) — dipakai migrasi agar aman dijalankan ulang.
  Future<bool> _kolomAda(String namaTabel, String namaKolom) async {
    final hasil = await customSelect('PRAGMA table_info($namaTabel)').get();
    return hasil.any((b) => b.read<String>('name') == namaKolom);
  }

  /// Cek keberadaan tabel (dipakai migrasi agar aman dijalankan ulang).
  Future<bool> _tabelAda(String nama) async {
    final baris = await customSelect(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = ?",
      variables: [Variable<String>(nama)],
    ).get();
    return baris.isNotEmpty;
  }

  /// Skema v7 (FR-51/94/96/105/109): lima tabel baru — tanpa menyentuh tabel
  /// lama, jadi pemutakhiran aplikasi tidak mengubah data pengguna.
  Future<void> _buatTabelV7(Migrator m) async {
    final Map<String, TableInfo<Table, dynamic>> tabel = {
      'catatan_kesehatan': catatanKesehatan,
      'janji_kesehatan': janjiKesehatan,
      'kas_informal': kasInformal,
      'hafalan': hafalan,
      'zakat_sedekah': zakatSedekah,
    };
    for (final masuk in tabel.entries) {
      if (await _tabelAda(masuk.key)) continue;
      await m.createTable(masuk.value);
    }
  }

  Future<void> _buatTabelV4(Migrator m) async {
    await m.createTable(tujuan);
    await m.createTable(proyek);
    await m.createTable(tugas);
    await m.createTable(kebiasaan);
    await m.createTable(logKebiasaan);
    await m.createTable(perawatan);
    await m.createTable(ukuranTubuh);
    await m.createTable(aktivitas);
    await m.createTable(tidur);
    await m.createTable(obat);
    await m.createTable(jadwalObat);
    await m.createTable(minumObat);
    await m.createTable(catatanAir);
    await m.createTable(dokumen);
    await m.createTable(auditLog);
    await m.createTable(notifikasiRiwayat);
    await m.createTable(tundaPengingat);
    await m.createTable(pembayaranKewajiban);
    await m.createTable(pengeluaranTerencana);
    await m.createTable(logPuasa);
    await m.createTable(logQuran);
    await m.createTable(logDzikir);
    await m.createTable(refleksiMuhasabah);
  }

  /// Skema v4: indeks unik & indeks pencarian.
  ///
  /// Gaya sama dengan v3 (SQL, bukan anotasi tabel) supaya jaminan tetap ada
  /// walau `database.g.dart` diregenerasi. Indeks unik pada kolom nullable
  /// tetap mengizinkan banyak NULL di SQLite (mis. tugas tanpa proyek).
  Future<void> _pasangIndeksUnikV4() async {
    // Aksi & tujuan
    await customStatement('CREATE UNIQUE INDEX IF NOT EXISTS idx_tujuan_id '
        'ON tujuan(id_tujuan)');
    await customStatement('CREATE UNIQUE INDEX IF NOT EXISTS idx_proyek_id '
        'ON proyek(id_proyek)');
    await customStatement('CREATE UNIQUE INDEX IF NOT EXISTS idx_tugas_id '
        'ON tugas(id_tugas)');
    await customStatement('CREATE UNIQUE INDEX IF NOT EXISTS idx_kebiasaan_id '
        'ON kebiasaan(id_kebiasaan)');
    await customStatement(
        'CREATE UNIQUE INDEX IF NOT EXISTS idx_log_kebiasaan_hari '
        'ON log_kebiasaan(kebiasaan_id, tanggal)');
    await customStatement(
        'CREATE INDEX IF NOT EXISTS idx_tugas_jatuh_tempo ON tugas(jatuh_tempo)');
    await customStatement('CREATE INDEX IF NOT EXISTS idx_perawatan_berikutnya '
        'ON perawatan(berikutnya)');
    // Kesehatan
    await customStatement('CREATE INDEX IF NOT EXISTS idx_ukuran_jenis_tanggal '
        'ON ukuran_tubuh(jenis, tanggal)');
    await customStatement(
        'CREATE INDEX IF NOT EXISTS idx_aktivitas_tanggal ON aktivitas(tanggal)');
    await customStatement('CREATE UNIQUE INDEX IF NOT EXISTS idx_tidur_tanggal '
        'ON tidur(tanggal)');
    await customStatement(
        'CREATE UNIQUE INDEX IF NOT EXISTS idx_minum_obat_rencana '
        'ON minum_obat(obat_id, waktu_rencana)');
    await customStatement('CREATE INDEX IF NOT EXISTS idx_catatan_air_waktu '
        'ON catatan_air(waktu)');
    // Dokumen
    await customStatement('CREATE UNIQUE INDEX IF NOT EXISTS idx_dokumen_id '
        'ON dokumen(id_dokumen)');
    await customStatement(
        'CREATE INDEX IF NOT EXISTS idx_dokumen_berlaku ON dokumen(berlaku_sampai)');
    // Platform
    await customStatement('CREATE INDEX IF NOT EXISTS idx_audit_waktu '
        'ON audit_log(waktu)');
    await customStatement('CREATE INDEX IF NOT EXISTS idx_notif_riwayat_waktu '
        'ON notifikasi_riwayat(waktu)');
    await customStatement(
        'CREATE INDEX IF NOT EXISTS idx_notif_riwayat_status ON notifikasi_riwayat(status)');
    await customStatement(
        'CREATE UNIQUE INDEX IF NOT EXISTS idx_tunda_pengingat_id '
        'ON tunda_pengingat(pengingat_id)');
    // Uang lanjutan
    await customStatement('CREATE INDEX IF NOT EXISTS idx_bayar_kewajiban '
        'ON pembayaran_kewajiban(kewajiban_id, tanggal)');
    await customStatement('CREATE INDEX IF NOT EXISTS idx_rencana_tanggal '
        'ON pengeluaran_terencana(tanggal)');
    // Ibadah lanjutan
    await customStatement(
        'CREATE UNIQUE INDEX IF NOT EXISTS idx_log_puasa_hari_jenis '
        'ON log_puasa(tanggal, jenis)');
    await customStatement('CREATE INDEX IF NOT EXISTS idx_log_quran_tanggal '
        'ON log_quran(tanggal)');
    await customStatement('CREATE INDEX IF NOT EXISTS idx_log_dzikir_tanggal '
        'ON log_dzikir(tanggal)');
    await customStatement(
        'CREATE UNIQUE INDEX IF NOT EXISTS idx_refleksi_tanggal '
        'ON refleksi_muhasabah(tanggal)');
  }

  /// Template perawatan berkala bawaan (FR-83).
  ///
  /// Hanya diisi bila tabel masih KOSONG: pengguna yang sudah menyusun daftar
  /// perawatannya sendiri tidak boleh mendapat tambahan tak diminta saat
  /// pembaruan aplikasi. Tanggal `berikutnya` = hari ini + interval, sehingga
  /// tidak ada pengingat yang langsung berbunyi pada hari pemasangan.
  Future<void> _seedPerawatanV4() async {
    final ada = await (selectOnly(perawatan)..addColumns([perawatan.id])).get();
    if (ada.isNotEmpty) return;
    final hariIni = waktuSekarang();
    final awalHari = DateTime(hariIni.year, hariIni.month, hariIni.day);
    // (templateKode, nama, kategori, intervalHari)
    const template = [
      ('oli_mesin', 'Servis & ganti oli kendaraan', 'kendaraan', 180),
      ('servis_ac', 'Servis AC', 'rumah', 180),
      ('filter_air', 'Ganti filter air', 'rumah', 90),
      ('pajak_kendaraan', 'Bayar pajak kendaraan', 'dokumen', 365),
      ('cadangan_data', 'Periksa cadangan data', 'perangkat', 30),
      ('periksa_gigi', 'Periksa gigi', 'keluarga', 180),
    ];
    for (final (i, t) in template.indexed) {
      await into(perawatan).insert(PerawatanCompanion.insert(
        nama: t.$2,
        kategori: Value(t.$3),
        intervalHari: Value(t.$4),
        berikutnya: DateTime(awalHari.year, awalHari.month, awalHari.day + t.$4),
        templateKode: Value(t.$1),
        leadHari: const Value('7,1'),
        urutan: Value(i),
      ));
    }
  }

  /// Buka basis data — TERENKRIPSI bila mungkin (temuan audit 23 Sep 2026, P2-2).
  ///
  /// Kunci 256-bit diambil dari brankas Android Keystore; berkas polos dari
  /// versi sebelumnya dimigrasi sekali dengan titik pulih (lihat
  /// `enkripsi_basisdata.dart`). Bila perangkat tidak mendukung, basis data
  /// tetap dibuka polos dan keadaannya dilaporkan apa adanya — tidak pernah
  /// mengaku terenkripsi padahal tidak.
  ///
  /// Memakai [LazyDatabase] karena kunci & migrasi butuh langkah tak sinkron,
  /// sedangkan pembuatan executor dipanggil dari konstruktor.
  /// Buat lima tabel kesehatan v20. Sama seperti v19: diperiksa satu per satu
  /// (`_tabelAda`) karena sebagian basis data lama dibuat dari definisi tabel
  /// TERBARU — tanpa pemeriksaan ini migrasi bisa gagal `table already exists`.
  Future<void> _buatTabelV20(Migrator m) async {
    if (!await _tabelAda('hasil_lab')) await m.createTable(hasilLab);
    if (!await _tabelAda('analit_lab')) await m.createTable(analitLab);
    if (!await _tabelAda('gejala')) await m.createTable(gejala);
    if (!await _tabelAda('imunisasi')) await m.createTable(imunisasi);
    if (!await _tabelAda('tumbuh_kembang')) await m.createTable(tumbuhKembang);
  }

  /// Indeks v20 lewat SQL mentah + `IF NOT EXISTS` (aturan PB-05/PB-07):
  /// jaminan unik tidak boleh bergantung pada hasil regenerasi `build_runner`.
  /// Tiga di antaranya indeks PARSIAL (mempercepat kueri yang paling sering
  /// dipakai di layar kesehatan).
  Future<void> _pasangIndeksV20() async {
    const List<String> daftar = <String>[
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_hl_uid ON hasil_lab(uid)',
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_hl_idhasil ON hasil_lab(id_hasil)',
      'CREATE INDEX IF NOT EXISTS idx_hl_tanggal ON hasil_lab(tanggal)',
      'CREATE INDEX IF NOT EXISTS idx_hl_panel ON hasil_lab(nama_panel, tanggal)',
      'CREATE INDEX IF NOT EXISTS idx_hl_anggota ON hasil_lab(anggota_id, tanggal)',
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_al_uid ON analit_lab(uid)',
      'CREATE INDEX IF NOT EXISTS idx_al_induk ON analit_lab(hasil_lab_id)',
      'CREATE INDEX IF NOT EXISTS idx_al_nama ON analit_lab(nama)',
      "CREATE INDEX IF NOT EXISTS idx_al_bendera ON analit_lab(bendera) WHERE bendera <> 'normal' AND bendera <> 'tidak_dinilai'",
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_gejala_uid ON gejala(uid)',
      'CREATE INDEX IF NOT EXISTS idx_gejala_mulai ON gejala(mulai)',
      'CREATE INDEX IF NOT EXISTS idx_gejala_nama ON gejala(nama, mulai)',
      'CREATE INDEX IF NOT EXISTS idx_gejala_anggota ON gejala(anggota_id, mulai)',
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_imun_uid ON imunisasi(uid)',
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_imun_dosis ON imunisasi(anggota_id, nama_vaksin, dosis_ke)',
      'CREATE INDEX IF NOT EXISTS idx_imun_anggota ON imunisasi(anggota_id, tanggal)',
      'CREATE INDEX IF NOT EXISTS idx_imun_berikut ON imunisasi(berikutnya_pada) WHERE berikutnya_pada IS NOT NULL',
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_tk_uid ON tumbuh_kembang(uid)',
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_tk_hari ON tumbuh_kembang(anggota_id, tanggal)',
      'CREATE INDEX IF NOT EXISTS idx_tk_umur ON tumbuh_kembang(anggota_id, umur_bulan)',
    ];
    for (final String sql in daftar) {
      await customStatement(sql);
    }
  }

  /// Buat tabel gelombang 3 (orang, temuan). Diperiksa satu per satu
  /// (`_tabelAda`) karena sebagian basis data lama dibuat dari definisi tabel
  /// TERBARU — tanpa pemeriksaan ini migrasi bisa gagal `table already exists`.
  Future<void> _buatTabelV21(Migrator m) async {
    if (!await _tabelAda('orang')) {
      await m.createTable(orang);
    }
    if (!await _tabelAda('temuan')) {
      await m.createTable(temuan);
    }
  }

  /// Sembilan indeks v21 (SDD §4.10–§4.11).
  Future<void> _pasangIndeksV21() async {
    const List<String> daftar = <String>[
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_orang_uid ON orang(uid)',
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_orang_idorang ON orang(id_orang)',
      'CREATE INDEX IF NOT EXISTS idx_orang_nama ON orang(nama)',
      'CREATE INDEX IF NOT EXISTS idx_orang_hubungan ON orang(hubungan, nama)',
      'CREATE INDEX IF NOT EXISTS idx_orang_ultah ON orang(ulang_tahun) WHERE ulang_tahun IS NOT NULL',
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_temuan_uid ON temuan(uid)',
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_temuan_kode ON temuan(kode, rentang_mulai, rentang_selesai)',
      'CREATE INDEX IF NOT EXISTS idx_temuan_hitung ON temuan(dihitung_pada)',
      'CREATE INDEX IF NOT EXISTS idx_temuan_tampil ON temuan(diabaikan, kekuatan) WHERE diabaikan = 0',
    ];
    for (final String sql in daftar) {
      await customStatement(sql);
    }
  }

  /// Indeks uid v22 untuk obat dan catatan minum.
  Future<void> _pasangIndeksV22() async {
    const List<String> daftar = <String>[
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_obat_uid ON obat(uid)',
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_jadwal_obat_uid ON jadwal_obat(uid)',
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_minum_obat_uid ON minum_obat(uid)',
    ];
    for (final String sql in daftar) {
      await customStatement(sql);
    }
  }

  /// Indeks v23: uid kategori harus unik (SQLite mengizinkan banyak NULL).
  Future<void> _pasangIndeksV23() async {
    await customStatement(
        'CREATE UNIQUE INDEX IF NOT EXISTS idx_kategori_uid ON kategori(uid)');
  }

  /// Indeks v24 (siklus haid): uid unik supaya sinkron tidak menggandakan baris.
  Future<void> _pasangIndeksV24() async {
    await customStatement('CREATE UNIQUE INDEX IF NOT EXISTS idx_siklus_uid '
        'ON catatan_siklus(uid)');
    await customStatement('CREATE INDEX IF NOT EXISTS idx_siklus_mulai '
        'ON catatan_siklus(mulai)');
  }
}
