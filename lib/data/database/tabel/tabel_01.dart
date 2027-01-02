// Bagian tabel 1 dari 5 — dipecah dari tabel.dart (audit P3-5).
// Berkas ini bagian dari pustaka tabel.dart; jangan diimpor langsung.
part of '../tabel.dart';


/// Kategori tagihan: PLN, PDAM, BPJS, internet, dll. Boleh kosong.
class Kategori extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// Pengenal stabil antar HP (v23, 27 Des 2026) — supaya kategori ikut
  /// sinkron tanpa berlipat ganda: kategori BAWAAN memakai uid tetap
  /// (`kat_bawaan_...`), kategori buatan pengguna memakai uid acak.
  TextColumn get uid => text().nullable()();

  TextColumn get nama => text().withLength(min: 1, max: 60)();
  TextColumn get ikon => text().withDefault(const Constant('receipt'))();
  TextColumn get warna => text().withDefault(const Constant('#4A90D9'))();
  IntColumn get urutan => integer().withDefault(const Constant(0))();
}

/// Tagihan/langganan berulang + dokumen bermasa berlaku memakai tabel sama
/// dengan jenis='tagihan'|'dokumen' (FR-53 memakai engine yang sama).

class Tagihan extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// Kunci tetap antar perangkat (sinkron FR-150). Nullable supaya baris lama
  /// bisa diisi saat migrasi tanpa mengganggu data pengguna.
  TextColumn get uid => text().nullable()();
  TextColumn get jenis => text().withDefault(const Constant('tagihan'))();
  TextColumn get nama => text().withLength(min: 1, max: 120)();
  /// Jumlah dalam satuan terkecil mata uang; null untuk dokumen/non-moneter.
  IntColumn get jumlahSen => integer().nullable()();
  TextColumn get kodeMataUang => text().withDefault(const Constant('IDR'))();
  IntColumn get kategoriId => integer().nullable().references(Kategori, #id)();
  /// Tanggal jatuh tempo / masa berlaku.
  DateTimeColumn get jatuhTempo => dateTime()();
  TextColumn get frekuensi => text().withDefault(const Constant('bulanan'))();
  /// Untuk frekuensi kustom_hari.
  IntColumn get kustomHariN => integer().nullable()();
  /// Lead days notifikasi, teks "7,3,1".
  TextColumn get pengingatLeadHari => text().withDefault(const Constant('7,3,1'))();
  /// Jam notifikasi HH:mm.
  TextColumn get pengingatJam => text().withDefault(const Constant('09:00'))();
  TextColumn get kanalPengingat => text().withDefault(const Constant('push'))();
  TextColumn get prioritas => text().withDefault(const Constant('biasa'))();
  TextColumn get catatan => text().nullable()();
  /// URL/tautan pembayaran (FR-42 pusat bayar).
  TextColumn get tautanBayar => text().nullable()();
  /// false = nonaktif (sementara/berhenti), bukan hapus riwayat.
  BoolColumn get statusAktif => boolean().withDefault(const Constant(true))();
  /// false = sudah dibayar di periode berjalan.
  BoolColumn get lunas => boolean().withDefault(const Constant(false))();
  // --- FR-131 (skema v13): pemilik & penanggung jawab tagihan ----------
  // PENANDA_BATCH6_TAGIHAN
  /// Anggota keluarga yang memiliki tagihan (mis. uang sekolah → anak).
  IntColumn get pemilikId => integer().nullable()();
  /// Anggota keluarga yang menanggung pembayarannya (mis. pasangan).
  IntColumn get penanggungJawabId => integer().nullable()();
  DateTimeColumn get tanggalLunas => dateTime().nullable()();
  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get diubahPada => dateTime().withDefault(currentDateAndTime)();
}

/// Riwayat pembayaran — bukti audit & statistik (FR-08 rekap tahunan).

class RiwayatPembayaran extends Table {
  IntColumn get id => integer().autoIncrement()();
  /// Pengenal stabil lintas HP (FR-150). Kosong = belum pernah
  /// disinkronkan; mesin sinkron akan mengisinya sekali lalu tetap.
  TextColumn get uid => text().nullable()();
  IntColumn get tagihanId => integer().references(Tagihan, #id)();
  /// Periode jatuh tempo yang dibayar.
  DateTimeColumn get periodeJatuhTempo => dateTime()();
  IntColumn get jumlahSen => integer()();
  TextColumn get kodeMataUang => text().withDefault(const Constant('IDR'))();
  DateTimeColumn get tanggalBayar => dateTime()();
  IntColumn get telatHari => integer().nullable()();
  TextColumn get via => text().withDefault(const Constant('manual'))();

  // PB-05: jaminan "satu periode = satu pembayaran" dipasang lewat indeks unik
  // di `database.dart` (migrasi). Anotasi `uniqueKeys` butuh regenerasi
  // database.g.dart (build_runner) yang belum dipakai proyek ini.
}

/// Pemasukan bulanan (untuk "uang tersisa" / dasbor — FR-33).

class PemasukanBulanan extends Table {
  IntColumn get id => integer().autoIncrement()();
  /// Pengenal stabil lintas HP (FR-150). Kosong = belum pernah
  /// disinkronkan; mesin sinkron akan mengisinya sekali lalu tetap.
  TextColumn get uid => text().nullable()();
  /// Bulan "YYYY-MM" (satu baris per bulan, mudah di-query).
  TextColumn get bulan => text()();
  IntColumn get jumlahSen => integer().withDefault(const Constant(0))();
  TextColumn get sumber => text().withDefault(const Constant('Gaji'))();

  // PB-07: jaminan "satu bulan = satu baris" dipasang lewat indeks unik di
  // `database.dart` (migrasi).
}

/// Pengaturan aplikasi (kunci-nilai).

class Pengaturan extends Table {
  TextColumn get kunci => text()();
  TextColumn get nilai => text()();
  @override
  Set<Column> get primaryKey => {kunci};
}

// ---------------------------------------------------------------------------
// SKEMA v3 — kas, anggaran, langganan, kekayaan (FR-68/71/72/76)
// ---------------------------------------------------------------------------

/// Kategori kas (FR-71/FR-72) — tabel BARU, terpisah dari [Kategori] milik
/// mesin tagihan.
///
/// Keputusan (rancangan Dinda §4.1 Opsi A): kategori tagihan ("PLN", "BPJS")
/// dan kategori kas ("Makan & Minum", "Transportasi") punya arti berbeda,
/// jadi tidak digabung. Tidak ada tabel lama yang diubah.

class KategoriTransaksi extends Table {
  IntColumn get id => integer().autoIncrement()();
  /// Pengenal stabil lintas HP (FR-150). Kosong = belum pernah
  /// disinkronkan; mesin sinkron akan mengisinya sekali lalu tetap.
  TextColumn get uid => text().nullable()();
  /// Kunci stabil (mis. `kel_makan`) — dipakai seed ulang & impor/ekspor.
  /// Tanpa kolom ini, kategori berganda setiap kali nama diubah pengguna.
  TextColumn get kode => text().withLength(min: 1, max: 60)();
  /// Kode induk untuk sub-kategori; null = kategori tingkat atas.
  /// (Sub-kategori belum di-seed di V1.5 — kolom ini menyiapkannya.)
  TextColumn get indukKode => text().nullable()();
  TextColumn get nama => text().withLength(min: 1, max: 60)();
  /// `pengeluaran` / `pemasukan` (JenisArus di lib/data/model/enums.dart).
  TextColumn get jenis => text().withDefault(const Constant('pengeluaran'))();
  TextColumn get ikon => text().withDefault(const Constant('category'))();
  TextColumn get warna => text().withDefault(const Constant('#4A90D9'))();
  IntColumn get urutan => integer().withDefault(const Constant(0))();
  /// `berulang` / `sekali` / `campuran` — bahan awal FR-68 (pemilihan
  /// kategori berulang). Nilai mengikuti daftar kategori Indonesia.
  TextColumn get sifatArus => text().withDefault(const Constant('campuran'))();
  /// true = kategori bawaan: tidak boleh dihapus, hanya bisa disembunyikan.
  BoolColumn get bawaanSistem => boolean().withDefault(const Constant(false))();
  /// true = disembunyikan dari daftar tanpa menghapus riwayat transaksi.
  BoolColumn get arsip => boolean().withDefault(const Constant(false))();
  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get diubahPada => dateTime().withDefault(currentDateAndTime)();

  // Unik (kode) & (jenis, nama) dipasang lewat indeks SQL di `database.dart`.
  // CATATAN KEPUTUSAN: kolom usulan `perlakuanKas` (pemisahan "pinjaman
  // diterima" dari pendapatan) DITUNDA sampai FR-74 (Debt Manager) dikerjakan
  // — agar tidak ada kolom yang belum punya perilaku teruji.
}

/// Satu baris arus kas (FR-71; dipakai FR-72 realisasi & FR-73 kalender).

class Transaksi extends Table {
  IntColumn get id => integer().autoIncrement()();
  /// Pengenal stabil lintas HP (FR-150). Kosong = belum pernah
  /// disinkronkan; mesin sinkron akan mengisinya sekali lalu tetap.
  TextColumn get uid => text().nullable()();
  /// Pengenal stabil (`trx_<uuid>` / `tagihan:<id>:<YYYY-MM>`) — kunci
  /// idempotensi impor & sinkron (pola PB-05/06/07).
  TextColumn get idTransaksi => text()();
  /// `pengeluaran` / `pemasukan`.
  TextColumn get jenis => text().withDefault(const Constant('pengeluaran'))();
  /// Tanggal kejadian; jam diabaikan (disimpan tengah malam lokal).
  DateTimeColumn get tanggal => dateTime()();
  /// Selalu positif; arah ditentukan [jenis]. Satuan sen.
  IntColumn get jumlahSen => integer()();
  TextColumn get kodeMataUang => text().withDefault(const Constant('IDR'))();
  IntColumn get kategoriId =>
      integer().nullable().references(KategoriTransaksi, #id)();
  TextColumn get catatan => text().nullable()();
  /// `manual` / `impor` / `dari_tagihan` / `berulang`.
  TextColumn get sumber => text().withDefault(const Constant('manual'))();
  /// Tautan ke pelunasan tagihan (bahan FR-73). Tanpa cascade: transaksi
  /// tetap ada walau tagihannya dihapus (nilai dikosongkan, riwayat utuh).
  IntColumn get tagihanId => integer().nullable().references(Tagihan, #id)();
  /// 'YYYY-MM' periode tagihan yang dibayar, bila [tagihanId] terisi.
  TextColumn get periodeTagihan => text().nullable()();
  /// Bila transaksi ini bagian dari sebuah perjalanan (FR-134/135): uid
  /// perjalanannya — supaya anggaran perjalanan terhubung laporan keuangan
  /// tanpa mencatat pengeluaran dua kali.
  TextColumn get perjalananUid => text().nullable()();
  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get diubahPada => dateTime().withDefault(currentDateAndTime)();

  // Unik (id_transaksi) lewat indeks SQL di `database.dart`.
}

/// Batas anggaran per kategori per bulan (FR-72).

class AnggaranBulanan extends Table {
  IntColumn get id => integer().autoIncrement()();
  /// Pengenal stabil lintas HP (FR-150). Kosong = belum pernah
  /// disinkronkan; mesin sinkron akan mengisinya sekali lalu tetap.
  TextColumn get uid => text().nullable()();
  /// 'YYYY-MM'.
  TextColumn get periode => text()();
  /// KEPUTUSAN (rancangan §4.3): 0 = anggaran TOTAL bulan itu, selain 0 = id
  /// kategori. Nilai 0 dipakai karena SQLite menganggap NULL berbeda-beda pada
  /// indeks unik — dengan 0 jaminan "satu baris per periode+kategori" tetap
  /// berlaku, dan validitas id diperiksa di repository.
  IntColumn get kategoriId => integer().withDefault(const Constant(0))();
  IntColumn get batasSen => integer().withDefault(const Constant(0))();
  /// Ambang peringatan (%), gaya sama seperti `pengingatLeadHari`: "80,100".
  TextColumn get ambangPeringatan => text().withDefault(const Constant('80,100'))();
  BoolColumn get terkunci => boolean().withDefault(const Constant(false))();
  DateTimeColumn get dikunciPada => dateTime().nullable()();
  TextColumn get catatan => text().nullable()();
  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get diubahPada => dateTime().withDefault(currentDateAndTime)();

  // Unik (periode, kategori_id) lewat indeks SQL di `database.dart`.
}

/// Langganan berulang (FR-68; dipakai FR-69 di V2).
///
/// TIDAK ada mesin pengingat baru: [tagihanId] menautkan langganan ke mesin
/// tagihan yang sudah ada (FR-03/FR-16). Menandai `pause` = mematikan
/// `Tagihan.statusAktif` pada tagihan tertaut, sehingga pengingat berhenti
/// tanpa menghapus riwayat.

class Langganan extends Table {
  IntColumn get id => integer().autoIncrement()();
  /// Pengenal stabil lintas HP (FR-150). Kosong = belum pernah
  /// disinkronkan; mesin sinkron akan mengisinya sekali lalu tetap.
  TextColumn get uid => text().nullable()();
  /// Unik. Pengenal stabil (`lgn_<microseconds>`), dipakai sebagai bagian
  /// payload notifikasi + kunci impor/ekspor.
  TextColumn get idLangganan => text()();
  /// Tagihan tertaut (opsional). Satu tagihan dipakai paling banyak satu
  /// langganan (indeks unik parsial di `database.dart`).
  IntColumn get tagihanId => integer().nullable().references(Tagihan, #id)();
  TextColumn get nama => text().withLength(min: 1, max: 120)();
  IntColumn get nominalSen => integer().withDefault(const Constant(0))();
  TextColumn get kodeMataUang => text().withDefault(const Constant('IDR'))();
  IntColumn get kategoriId =>
      integer().nullable().references(KategoriTransaksi, #id)();
  /// Nilai Frekuensi.nilaiDb: bulanan, tahunan, mingguan, …
  TextColumn get siklus => text().withDefault(const Constant('bulanan'))();
  DateTimeColumn get tanggalMulai => dateTime()();
  BoolColumn get perpanjangOtomatis => boolean().withDefault(const Constant(true))();
  /// `aktif` / `pause` / `berhenti` (StatusLangganan).
  TextColumn get status => text().withDefault(const Constant('aktif'))();
  DateTimeColumn get pauseSejak => dateTime().nullable()();
  DateTimeColumn get pauseSampai => dateTime().nullable()();
  TextColumn get metodeBayar => text().nullable()();
  TextColumn get tautanBayar => text().nullable()();
  DateTimeColumn get terakhirDipakaiPada => dateTime().nullable()();
  TextColumn get catatan => text().nullable()();
  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get diubahPada => dateTime().withDefault(currentDateAndTime)();

  // Unik (id_langganan) & unik (tagihan_id) lewat indeks SQL di `database.dart`.
}

/// Aset milik pengguna (FR-76). Hanya menyimpan angka pengguna; tidak ada
/// saran/produk keuangan di lapisan data (PRD §III-11).

class Aset extends Table {
  IntColumn get id => integer().autoIncrement()();
  /// Pengenal stabil lintas HP (FR-150). Kosong = belum pernah
  /// disinkronkan; mesin sinkron akan mengisinya sekali lalu tetap.
  TextColumn get uid => text().nullable()();
  /// Unik. Pengenal stabil untuk impor/ekspor & sinkron.
  TextColumn get idAset => text()();
  TextColumn get nama => text().withLength(min: 1, max: 120)();
  /// JenisAset: kas / bank / investasi / properti / kendaraan / emas /
  /// kripto / bisnis / lain.
  TextColumn get jenis => text().withDefault(const Constant('kas'))();
  TextColumn get institusi => text().nullable()();
  TextColumn get kodeMataUang => text().withDefault(const Constant('IDR'))();
  /// Nilai saat aset didaftarkan (sen) — dipakai bila belum ada nilai bulanan.
  IntColumn get nilaiAwalSen => integer().withDefault(const Constant(0))();
  /// true = dana siap pakai.
  BoolColumn get likuid => boolean().withDefault(const Constant(true))();
  /// true = disembunyikan; riwayat nilai tetap ada. Dipakai sebagai ganti
  /// hapus selama riwayat masih ada (keputusan rancangan §4.6).
  BoolColumn get arsip => boolean().withDefault(const Constant(false))();

  // --- Aset fisik (FR-124/126/127, skema v12) ---------------------------
  // Semua nullable: aset keuangan lama (kas/bank/investasi) tidak punya
  // kolom ini dan tidak dipaksa mengisinya.
  /// Nomor seri / nomor rangka / nomor polisi. Dipakai saat klaim garansi.
  TextColumn get nomorSeri => text().nullable()();
  /// Tanggal beli — dasar hitungan umur pakai (FR-127).
  DateTimeColumn get tanggalBeli => dateTime().nullable()();
  /// Harga beli (sen). Dipakai sebagai nilai aset bila belum ada nilai bulanan.
  IntColumn get hargaBeliSen => integer().nullable()();
  /// Tanggal garansi berakhir (FR-126).
  DateTimeColumn get garansiSampai => dateTime().nullable()();
  /// Perkiraan masa pakai dalam bulan (FR-127).
  IntColumn get masaPakaiBulan => integer().nullable()();
  /// Lokasi/penempatan aset, mis. "Rumah Surabaya".
  TextColumn get lokasi => text().nullable()();
  TextColumn get catatan => text().nullable()();
  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get diubahPada => dateTime().withDefault(currentDateAndTime)();

  // Unik (id_aset) lewat indeks SQL di `database.dart`.
}

/// Kewajiban/utang milik pengguna (FR-76; kolom bunga disiapkan untuk FR-74).

class Kewajiban extends Table {
  IntColumn get id => integer().autoIncrement()();
  /// Pengenal stabil lintas HP (FR-150). Kosong = belum pernah
  /// disinkronkan; mesin sinkron akan mengisinya sekali lalu tetap.
  TextColumn get uid => text().nullable()();
  TextColumn get idKewajiban => text()();
  TextColumn get nama => text().withLength(min: 1, max: 120)();
  /// JenisKewajiban: kartu_kredit / kpr / pinjaman / cicilan / lain.
  TextColumn get jenis => text().withDefault(const Constant('lain'))();
  IntColumn get pokokSen => integer().withDefault(const Constant(0))();
  /// Sisa saat didaftarkan (sen) — dipakai bila belum ada nilai bulanan.
  IntColumn get saldoAwalSen => integer().withDefault(const Constant(0))();
  /// Bukan nilai uang; null = belum diketahui. Tidak dipakai sebelum FR-74.
  RealColumn get sukuBungaPersenTahun => real().nullable()();
  IntColumn get minimumBayarSen => integer().nullable()();
  /// Hari 1–31 dalam bulan (bahan pengingat cicilan, FR-74).
  IntColumn get tanggalJatuhTempoHari => integer().nullable()();
  TextColumn get kodeMataUang => text().withDefault(const Constant('IDR'))();
  BoolColumn get arsip => boolean().withDefault(const Constant(false))();
  TextColumn get catatan => text().nullable()();
  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get diubahPada => dateTime().withDefault(currentDateAndTime)();

  // Unik (id_kewajiban) lewat indeks SQL di `database.dart`.
}

/// Riwayat nilai aset per bulan (FR-76: grafik tren tidak berubah retroaktif).

class NilaiAsetBulanan extends Table {
  IntColumn get id => integer().autoIncrement()();
  /// Pengenal stabil lintas HP (FR-150). Kosong = belum pernah
  /// disinkronkan; mesin sinkron akan mengisinya sekali lalu tetap.
  TextColumn get uid => text().nullable()();
  IntColumn get asetId => integer().references(Aset, #id)();
  /// 'YYYY-MM'.
  TextColumn get bulan => text()();
  IntColumn get nilaiSen => integer()();
  /// `manual` / `dihitung` / `impor`.
  TextColumn get sumber => text().withDefault(const Constant('manual'))();
  /// Unik, mis. `aset:7:2026-09`.
  TextColumn get idempotensi => text()();
  /// true = bulan yang sudah lewat: tidak berubah tanpa permintaan eksplisit.
  BoolColumn get terkunci => boolean().withDefault(const Constant(false))();
  DateTimeColumn get dikunciPada => dateTime().nullable()();
  TextColumn get catatan => text().nullable()();
  /// Jejak bila pengguna membuka kunci (anti kehilangan data: salah ketik
  /// pada bulan lalu tetap bisa diperbaiki, tetapi meninggalkan jejak).
  DateTimeColumn get dibukaKunciPada => dateTime().nullable()();
  TextColumn get alasanBukaKunci => text().nullable()();
  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get diubahPada => dateTime().withDefault(currentDateAndTime)();

  // Unik (aset_id, bulan) & unik (idempotensi) lewat indeks SQL.
}

/// Riwayat nilai kewajiban per bulan (bentuk sama dengan [NilaiAsetBulanan]).
///
/// Nilai bersih bulanan TIDAK disimpan — selalu dihitung (aset − kewajiban)
/// pada bulan yang sama, supaya tidak ada dua angka yang bisa tidak sinkron.

class NilaiKewajibanBulanan extends Table {
  IntColumn get id => integer().autoIncrement()();
  /// Pengenal stabil lintas HP (FR-150). Kosong = belum pernah
  /// disinkronkan; mesin sinkron akan mengisinya sekali lalu tetap.
  TextColumn get uid => text().nullable()();
  IntColumn get kewajibanId => integer().references(Kewajiban, #id)();
  TextColumn get bulan => text()();
  IntColumn get nilaiSen => integer()();
  TextColumn get sumber => text().withDefault(const Constant('manual'))();
  /// Unik, mis. `kewajiban:3:2026-09`.
  TextColumn get idempotensi => text()();
  BoolColumn get terkunci => boolean().withDefault(const Constant(false))();
  DateTimeColumn get dikunciPada => dateTime().nullable()();
  TextColumn get catatan => text().nullable()();
  DateTimeColumn get dibukaKunciPada => dateTime().nullable()();
  TextColumn get alasanBukaKunci => text().nullable()();
  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get diubahPada => dateTime().withDefault(currentDateAndTime)();

  // Unik (kewajiban_id, bulan) & unik (idempotensi) lewat indeks SQL.
}


// ---------------------------------------------------------------------------
// SKEMA v4 — PILAR KEHIDUPAN (V2), ditambahkan Dinda 15 Sep 2026
// ---------------------------------------------------------------------------
//
// Aturan yang dipegang di seluruh blok ini:
//  1. Tabel BARU saja — tidak ada kolom tabel lama yang diubah, jadi migrasi
//     v3 -> v4 tidak pernah menyentuh data pengguna.
//  2. Tidak ada tabel yang menyimpan nilai turunan yang bisa dihitung
//     (mis. durasi tidur, total air harian) kecuali bila nilainya ditulis
//     pengguna sendiri dan harus bertahan apa adanya (mis. `durasiMenit` tidur
//     disimpan karena jam tidur bisa lintas tengah malam & pengguna boleh
//     mengoreksi hasil hitungan).
//  3. Nilai uang selalu bilangan bulat dalam satuan terkecil (sen).
//  4. Nilai kesehatan memakai `real` supaya berat 72,5 kg tidak dibulatkan.
//  5. Setiap kolom yang dipakai untuk "satu baris per kunci bisnis" diberi
//     indeks UNIK lewat SQL di `database.dart` (gaya PB-05/PB-07), bukan
//     anotasi tabel, supaya jaminan tetap ada walau `database.g.dart`
//     diregenerasi.

// =========================== AKSI & TUJUAN (FR-78/79/80/83) ================

/// Visi (FR-82) — puncak rantai: Visi -> Area hidup -> Tujuan -> Proyek -> Tugas.
///
/// Vision boleh kosong: aplikasi tidak memaksa pengguna menulis visi dulu
/// sebelum bisa mencatat tujuan. Menghapus visi **tidak** menghapus isi di
/// bawahnya (area hanya dilepas) — itu yang dijaga repository.

class Visi extends Table {
  IntColumn get id => integer().autoIncrement()();
  /// Pengenal stabil lintas HP (FR-150). Kosong = belum pernah
  /// disinkronkan; mesin sinkron akan mengisinya sekali lalu tetap.
  TextColumn get uid => text().nullable()();
  /// Pengenal stabil untuk impor/ekspor & sinkron. Unik.
  TextColumn get idVisi => text()();
  TextColumn get nama => text().withLength(min: 1, max: 160)();
  TextColumn get keterangan => text().nullable()();
  /// aktif / tercapai / arsip.
  TextColumn get status => text().withDefault(const Constant('aktif'))();
  IntColumn get urutan => integer().withDefault(const Constant(0))();
  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get diubahPada => dateTime().withDefault(currentDateAndTime)();

  // Unik (id_visi) lewat indeks SQL di `database.dart`.
}

/// Area hidup (FR-82) — lapisan antara visi dan tujuan.
///
/// `visiId` boleh null: area bisa berdiri tanpa visi, dan melepas visi tidak
/// menghapus area.

class AreaHidup extends Table {
  IntColumn get id => integer().autoIncrement()();
  /// Pengenal stabil lintas HP (FR-150). Kosong = belum pernah
  /// disinkronkan; mesin sinkron akan mengisinya sekali lalu tetap.
  TextColumn get uid => text().nullable()();
  TextColumn get idArea => text()();
  IntColumn get visiId => integer().nullable().references(Visi, #id)();
  TextColumn get nama => text().withLength(min: 1, max: 120)();
  TextColumn get keterangan => text().nullable()();
  BoolColumn get aktif => boolean().withDefault(const Constant(true))();
  IntColumn get urutan => integer().withDefault(const Constant(0))();
  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get diubahPada => dateTime().withDefault(currentDateAndTime)();

  // Unik (id_area) lewat indeks SQL di `database.dart`.
}

/// Tujuan (FR-78) — puncak rantai Goal -> Project -> Task.
///
/// `targetAngka` + `satuan` dipakai untuk tujuan terukur (mis. 12 buku/bulan);
/// `targetTeks` untuk tujuan yang tidak berupa angka. Keduanya boleh kosong:
/// aplikasi tidak memaksa pengguna mengukur hidupnya dengan angka.

class Tujuan extends Table {
  IntColumn get id => integer().autoIncrement()();
  /// Pengenal stabil lintas HP (FR-150). Kosong = belum pernah
  /// disinkronkan; mesin sinkron akan mengisinya sekali lalu tetap.
  TextColumn get uid => text().nullable()();
  /// Pengenal stabil untuk impor/ekspor & sinkron. Unik.
  TextColumn get idTujuan => text()();
  TextColumn get nama => text().withLength(min: 1, max: 120)();
  /// Area hidup: pribadi / keluarga / kerja / keuangan / ibadah / kesehatan.
  TextColumn get area => text().withDefault(const Constant('pribadi'))();
  /// Penyambung ke tabel `area_hidup` (FR-82). null = belum disambungkan;
  /// tujuan lama tidak kehilangan apa pun saat kolom ini ditambahkan.
  IntColumn get areaId => integer().nullable().references(AreaHidup, #id)();
  TextColumn get targetTeks => text().nullable()();
  IntColumn get targetAngka => integer().nullable()();
  TextColumn get satuan => text().nullable()();
  DateTimeColumn get tanggalTarget => dateTime().nullable()();
  /// aktif / tercapai / dijeda / arsip.
  TextColumn get status => text().withDefault(const Constant('aktif'))();
  IntColumn get urutan => integer().withDefault(const Constant(0))();
  TextColumn get catatan => text().nullable()();
  DateTimeColumn get selesaiPada => dateTime().nullable()();
  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get diubahPada => dateTime().withDefault(currentDateAndTime)();

  // Unik (id_tujuan) lewat indeks SQL di `database.dart`.
}

/// Proyek (FR-78) — kumpulan tugas di bawah satu tujuan.
///
/// `tujuanId` boleh null: proyek boleh berdiri sendiri. Menghapus tujuan tidak
/// menghapus proyek (kolom ini disetel null oleh repository), supaya pekerjaan
/// pengguna tidak hilang karena satu salah ketuk.

class Proyek extends Table {
  IntColumn get id => integer().autoIncrement()();
  /// Pengenal stabil lintas HP (FR-150). Kosong = belum pernah
  /// disinkronkan; mesin sinkron akan mengisinya sekali lalu tetap.
  TextColumn get uid => text().nullable()();
  TextColumn get idProyek => text()();
  IntColumn get tujuanId => integer().nullable().references(Tujuan, #id)();
  TextColumn get nama => text().withLength(min: 1, max: 120)();
  TextColumn get catatan => text().nullable()();
  /// aktif / selesai / dijeda / arsip.
  TextColumn get status => text().withDefault(const Constant('aktif'))();
  DateTimeColumn get tenggat => dateTime().nullable()();
  IntColumn get urutan => integer().withDefault(const Constant(0))();
  DateTimeColumn get selesaiPada => dateTime().nullable()();
  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get diubahPada => dateTime().withDefault(currentDateAndTime)();

  // Unik (id_proyek) lewat indeks SQL di `database.dart`.
}

/// Tugas (FR-78/79) — satuan pekerjaan terkecil; boleh menempel ke proyek,
/// langsung ke tujuan, atau berdiri sendiri (tugas cepat FR-79).
