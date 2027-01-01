/// Skema tabel Drift — SAM Life OS (skema v1).
/// Kolom sengaja memakai teks untuk enum & nilai masa depan (PRD §10):
/// kodeMataUang (default 'IDR') & kanalPengingat (default 'push') sudah
/// disiapkan agar ekspansi multi-mata uang & kanal notifikasi murah (F7).
///
/// Skema v3 (Aaron, 15 Sep 2026 — fondasi V1.5): tabel kas & kekayaan untuk
/// FR-68 (Langganan), FR-71 (Transaksi), FR-72 (AnggaranBulanan) dan FR-76
/// (Aset/Kewajiban + riwayat nilai bulanan). Rancangan kolom mengikuti
/// `rancangan/TABEL_DB_V1_5.md` milik Dinda; keputusan yang saya ambil
/// dicatat di komentar tiap tabel + HANDOVER_V15_DATA_AARON.md.
library;

import 'package:drift/drift.dart';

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
class Tugas extends Table {
  IntColumn get id => integer().autoIncrement()();
  /// Pengenal stabil lintas HP (FR-150). Kosong = belum pernah
  /// disinkronkan; mesin sinkron akan mengisinya sekali lalu tetap.
  TextColumn get uid => text().nullable()();
  TextColumn get idTugas => text()();
  IntColumn get tujuanId => integer().nullable().references(Tujuan, #id)();
  IntColumn get proyekId => integer().nullable().references(Proyek, #id)();
  TextColumn get nama => text().withLength(min: 1, max: 200)();
  TextColumn get catatan => text().nullable()();
  DateTimeColumn get jatuhTempo => dateTime().nullable()();
  /// Jam pengingat "HH:mm"; null = tanpa jam (pengingat memakai jam bawaan).
  TextColumn get jamPengingat => text().nullable()();
  /// sekali / harian / mingguan / bulanan / kustom_hari (memakai mesin
  /// tagihan agar tidak ada dua mesin pengulangan di aplikasi).
  TextColumn get frekuensi => text().withDefault(const Constant('sekali'))();
  IntColumn get kustomHariN => integer().nullable()();
  TextColumn get prioritas => text().withDefault(const Constant('biasa'))();
  /// Lead days notifikasi, teks "1,0". "0" = pada hari itu.
  TextColumn get pengingatLeadHari => text().withDefault(const Constant('1'))();
  TextColumn get kanalPengingat => text().withDefault(const Constant('push'))();
  BoolColumn get selesai => boolean().withDefault(const Constant(false))();
  DateTimeColumn get selesaiPada => dateTime().nullable()();
  // --- FR-131 (skema v13): pemilik & penanggung jawab item --------------
  // PENANDA_BATCH6_PEMILIK
  /// Anggota keluarga yang memiliki item ini (mis. tagihan sekolah → anak).
  IntColumn get pemilikId => integer().nullable()();
  /// Anggota keluarga yang menanggung/mengerjakan item ini.
  IntColumn get penanggungJawabId => integer().nullable()();
  IntColumn get urutan => integer().withDefault(const Constant(0))();
  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get diubahPada => dateTime().withDefault(currentDateAndTime)();

  // Unik (id_tugas) lewat indeks SQL di `database.dart`.
}

/// Kebiasaan (FR-80) — maksimal 5 yang dipromosikan ke Today (dijaga di
/// lapisan fitur, bukan di basis data, supaya pengguna tidak terkunci).
class Kebiasaan extends Table {
  IntColumn get id => integer().autoIncrement()();
  /// Pengenal stabil lintas HP (FR-150). Kosong = belum pernah
  /// disinkronkan; mesin sinkron akan mengisinya sekali lalu tetap.
  TextColumn get uid => text().nullable()();
  TextColumn get idKebiasaan => text()();
  TextColumn get nama => text().withLength(min: 1, max: 120)();
  TextColumn get ikon => text().withDefault(const Constant('repeat'))();
  TextColumn get warna => text().withDefault(const Constant('#4A90D9'))();
  /// Target berapa kali per minggu (1–7). Bukan hukuman bila tidak tercapai.
  IntColumn get targetPerMinggu => integer().withDefault(const Constant(7))();
  /// true = tampil di Today (maksimal 5 baris, diatur lapisan fitur).
  BoolColumn get dipromosikan => boolean().withDefault(const Constant(false))();
  BoolColumn get aktif => boolean().withDefault(const Constant(true))();
  IntColumn get urutan => integer().withDefault(const Constant(0))();
  TextColumn get catatan => text().nullable()();
  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();

  // Unik (id_kebiasaan) lewat indeks SQL di `database.dart`.
}

/// Riwayat kebiasaan per hari (FR-80) — satu baris per kebiasaan per tanggal.
///
/// `nilai` berupa pecahan (0,0–1,0) supaya kebiasaan "minum 8 gelas" bisa
/// dicatat setengah jalan tanpa memaksa selesai/belum.
class LogKebiasaan extends Table {
  IntColumn get id => integer().autoIncrement()();
  /// Pengenal stabil lintas HP (FR-150). Kosong = belum pernah
  /// disinkronkan; mesin sinkron akan mengisinya sekali lalu tetap.
  TextColumn get uid => text().nullable()();
  IntColumn get kebiasaanId => integer().references(Kebiasaan, #id)();
  DateTimeColumn get tanggal => dateTime()();
  RealColumn get nilai => real().withDefault(const Constant(1))();
  TextColumn get catatan => text().nullable()();
  DateTimeColumn get dicatatPada => dateTime().withDefault(currentDateAndTime)();

  // Unik (kebiasaan_id, tanggal) lewat indeks SQL di `database.dart`.
}

/// Perawatan berkala (FR-83) — oli, servis AC, pajak, filter, ulang tahun.
///
/// `berikutnya` disimpan (bukan selalu dihitung) karena pengguna boleh
/// menetapkan tanggal yang berbeda dari hasil hitungan interval.
class Perawatan extends Table {
  IntColumn get id => integer().autoIncrement()();
  /// Pengenal stabil lintas HP (FR-150). Kosong = belum pernah
  /// disinkronkan; mesin sinkron akan mengisinya sekali lalu tetap.
  TextColumn get uid => text().nullable()();
  TextColumn get nama => text().withLength(min: 1, max: 120)();
  /// kendaraan / rumah / dokumen / keluarga / perangkat / lain.
  TextColumn get kategori => text().withDefault(const Constant('lain'))();
  IntColumn get intervalHari => integer().withDefault(const Constant(365))();
  DateTimeColumn get terakhirDilakukan => dateTime().nullable()();
  DateTimeColumn get berikutnya => dateTime()();
  /// Kode template bawaan (mis. `oli_mobil`); null = dibuat pengguna sendiri.
  TextColumn get templateKode => text().nullable()();
  /// Aset yang dirawat (FR-125). null = perawatan lepas (tidak terikat aset).
  IntColumn get asetId => integer().nullable()();

  /// Lead days notifikasi, teks "7,1".
  TextColumn get leadHari => text().withDefault(const Constant('7,1'))();
  IntColumn get urutan => integer().withDefault(const Constant(0))();
  TextColumn get kanalPengingat => text().withDefault(const Constant('push'))();
  BoolColumn get aktif => boolean().withDefault(const Constant(true))();
  TextColumn get catatan => text().nullable()();
  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get diubahPada => dateTime().withDefault(currentDateAndTime)();
}

// =========================== KESEHATAN (FR-101/102/103/106/111) ===========
//
// Prinsip modul (PRD §7.4): aplikasi MENCATAT & MENUNJUKKAN TREN, tidak
// mendiagnosis. Tidak ada kolom "status bahaya", tidak ada saran dosis.

/// Satu angka tubuh yang dicatat pengguna (FR-101): berat, tekanan darah,
/// lingkar perut, gula darah, dst. Satuan disimpan apa adanya.
class UkuranTubuh extends Table {
  IntColumn get id => integer().autoIncrement()();
  /// Pengenal stabil lintas HP (FR-150). Kosong = belum pernah
  /// disinkronkan; mesin sinkron akan mengisinya sekali lalu tetap.
  TextColumn get uid => text().nullable()();
  /// berat / sistolik / diastolik / lingkar_perut / gula_darah / suhu / lain.
  TextColumn get jenis => text()();
  RealColumn get nilai => real()();
  TextColumn get satuan => text().withDefault(const Constant('kg'))();
  DateTimeColumn get tanggal => dateTime()();
  TextColumn get catatan => text().nullable()();
  DateTimeColumn get dicatatPada => dateTime().withDefault(currentDateAndTime)();
}

/// Aktivitas fisik (FR-102).
class Aktivitas extends Table {
  IntColumn get id => integer().autoIncrement()();
  /// Pengenal stabil lintas HP (FR-150). Kosong = belum pernah
  /// disinkronkan; mesin sinkron akan mengisinya sekali lalu tetap.
  TextColumn get uid => text().nullable()();
  /// jalan / lari / sepeda / renang / gym / peregangan / olahraga / rumah.
  TextColumn get jenis => text()();
  IntColumn get durasiMenit => integer()();
  /// Jarak dalam km; boleh kosong untuk aktivitas tanpa jarak.
  RealColumn get jarakKm => real().nullable()();
  /// ringan / sedang / berat.
  TextColumn get intensitas => text().withDefault(const Constant('sedang'))();
  DateTimeColumn get tanggal => dateTime()();
  TextColumn get catatan => text().nullable()();

  // --- skema v26: pembakaran kalori (menu Kalori) ---------------------
  // Semua nullable: catatan aktivitas lama tetap utuh tanpa diisi apa pun.
  /// Perkiraan kalori terbakar (kkal) — dihitung dari MET × berat × waktu.
  RealColumn get kalori => real().nullable()();
  /// Nilai MET yang dipakai saat menghitung (disimpan supaya bisa ditelusuri).
  RealColumn get met => real().nullable()();
  /// Jumlah ulangan bila aktivitas dihitung per ulangan (mis. 100 push up).
  IntColumn get ulangan => integer().nullable()();
  /// Cara hitung: menit / km / ulangan.
  TextColumn get satuanHitung => text().nullable()();

  DateTimeColumn get dicatatPada => dateTime().withDefault(currentDateAndTime)();
}

/// Tidur (FR-103) — satu baris per "malam" (tanggal bangun).
///
/// `durasiMenit` disimpan karena dihitung sekali dari jam tidur & jam bangun
/// (termasuk lintas tengah malam) lalu boleh dikoreksi pengguna.
class Tidur extends Table {
  IntColumn get id => integer().autoIncrement()();
  /// Pengenal stabil lintas HP (FR-150). Kosong = belum pernah
  /// disinkronkan; mesin sinkron akan mengisinya sekali lalu tetap.
  TextColumn get uid => text().nullable()();
  /// Tanggal (hari bangun) — kunci "satu catatan per malam".
  DateTimeColumn get tanggal => dateTime()();
  DateTimeColumn get jamTidur => dateTime()();
  DateTimeColumn get jamBangun => dateTime()();
  IntColumn get durasiMenit => integer()();
  /// Kualitas 1–5 (persepsi pengguna, bukan penilaian aplikasi); null = tidak diisi.
  IntColumn get kualitas => integer().nullable()();
  IntColumn get tidurSiangMenit => integer().withDefault(const Constant(0))();
  TextColumn get catatan => text().nullable()();
  DateTimeColumn get dicatatPada => dateTime().withDefault(currentDateAndTime)();

  // --- FR-84 (skema v15): energi & fokus harian + jam produktif ----------
  // Semua nullable: malam yang tidak diisi tetap sah, dan data lama tidak
  // tersentuh saat migrasi.
  /// Tingkat energi hari itu (1–5); null = tidak diisi.
  IntColumn get energi => integer().nullable()();
  /// Tingkat fokus hari itu (1–5); null = tidak diisi.
  IntColumn get fokus => integer().nullable()();
  /// Jam paling produktif menurut pengguna, dalam MENIT dari tengah malam
  /// (mis. 08.30 → 510). Dasar "jam produktif" di FR-84, bukan tebakan mesin.
  IntColumn get jamProduktifMenit => integer().nullable()();

  // Unik (tanggal) lewat indeks SQL di `database.dart`.
}

/// Obat/vitamin (FR-106). `dosisTeks` diambil apa adanya dari label/kemasan —
/// aplikasi TIDAK menghitung atau menyarankan dosis.
class Obat extends Table {
  IntColumn get id => integer().autoIncrement()();
  /// Pengenal stabil lintas HP (FR-150). Kosong = belum pernah
  /// disinkronkan; mesin sinkron akan mengisinya sekali lalu tetap.
  TextColumn get uid => text().nullable()();
  TextColumn get nama => text().withLength(min: 1, max: 120)();
  TextColumn get dosisTeks => text().nullable()();
  IntColumn get jumlahPerMinum => integer().withDefault(const Constant(1))();
  /// tablet / kapsul / ml / tetes / sachet / lain.
  TextColumn get satuan => text().withDefault(const Constant('tablet'))();
  DateTimeColumn get mulai => dateTime().nullable()();
  DateTimeColumn get selesai => dateTime().nullable()();
  BoolColumn get aktif => boolean().withDefault(const Constant(true))();
  TextColumn get catatan => text().nullable()();
  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get diubahPada => dateTime().withDefault(currentDateAndTime)();
  /// FR-107: sisa obat di rumah (dalam satuan di atas). null = belum diisi.
  IntColumn get sisa => integer().nullable()();
  DateTimeColumn get sisaDiperbaruiPada => dateTime().nullable()();
}

/// Jam minum obat (FR-106) — satu baris per jam, mis. 08:00 dan 20:00.
class JadwalObat extends Table {
  IntColumn get id => integer().autoIncrement()();
  /// Pengenal stabil lintas HP (FR-150). Kosong = belum pernah
  /// disinkronkan; mesin sinkron akan mengisinya sekali lalu tetap.
  TextColumn get uid => text().nullable()();
  IntColumn get obatId => integer().references(Obat, #id)();
  /// "HH:mm".
  TextColumn get jam => text()();
  BoolColumn get aktif => boolean().withDefault(const Constant(true))();
  IntColumn get urutan => integer().withDefault(const Constant(0))();
}

/// Catatan "sudah diminum" (FR-106) — satu baris per jadwal per waktu rencana.
class MinumObat extends Table {
  IntColumn get id => integer().autoIncrement()();
  /// Pengenal stabil lintas HP (FR-150). Kosong = belum pernah
  /// disinkronkan; mesin sinkron akan mengisinya sekali lalu tetap.
  TextColumn get uid => text().nullable()();
  IntColumn get obatId => integer().references(Obat, #id)();
  IntColumn get jadwalId => integer().nullable().references(JadwalObat, #id)();
  DateTimeColumn get waktuRencana => dateTime()();
  DateTimeColumn get waktuMinum => dateTime().nullable()();
  /// diminum / ditunda / dilewati. Bukan penilaian: hanya keadaan catatan.
  TextColumn get status => text().withDefault(const Constant('diminum'))();
  TextColumn get catatan => text().nullable()();

  // Unik (obat_id, waktu_rencana) lewat indeks SQL di `database.dart`.
}

/// Pencatat air (FR-111) — satu baris per gelas/botol; total harian dihitung.
class CatatanAir extends Table {
  IntColumn get id => integer().autoIncrement()();
  /// Pengenal stabil lintas HP (FR-150). Kosong = belum pernah
  /// disinkronkan; mesin sinkron akan mengisinya sekali lalu tetap.
  TextColumn get uid => text().nullable()();
  DateTimeColumn get waktu => dateTime()();
  IntColumn get jumlahMl => integer().withDefault(const Constant(250))();
  TextColumn get catatan => text().nullable()();
}

// =========================== DOKUMEN (FR-128/129) =========================

/// Brankas dokumen (FR-128) + masa berlaku (FR-129).
///
/// `berkasNama` = nama berkas DI DALAM folder aplikasi (bukan path penuh),
/// supaya cadangan/pemulihan di perangkat lain tetap bisa menemukannya.
class Dokumen extends Table {
  IntColumn get id => integer().autoIncrement()();
  /// Pengenal stabil lintas HP (FR-150). Kosong = belum pernah
  /// disinkronkan; mesin sinkron akan mengisinya sekali lalu tetap.
  TextColumn get uid => text().nullable()();
  TextColumn get idDokumen => text()();
  TextColumn get nama => text().withLength(min: 1, max: 120)();
  /// ktp / kk / paspor / sim / stnk / sertifikat / ijazah / kontrak / polis /
  /// anak / lain.
  TextColumn get jenis => text().withDefault(const Constant('lain'))();
  TextColumn get nomor => text().nullable()();
  /// Nama pemilik dokumen (untuk dokumen anggota keluarga).
  TextColumn get pemilik => text().nullable()();
  DateTimeColumn get terbit => dateTime().nullable()();
  DateTimeColumn get berlakuSampai => dateTime().nullable()();
  TextColumn get berkasNama => text().nullable()();
  TextColumn get catatan => text().nullable()();
  /// Lead days berlapis FR-129, teks "90,30,7,1".
  TextColumn get leadHari => text().withDefault(const Constant('90,30,7,1'))();
  TextColumn get kanalPengingat => text().withDefault(const Constant('push'))();
  BoolColumn get aktif => boolean().withDefault(const Constant(true))();
  BoolColumn get arsip => boolean().withDefault(const Constant(false))();
  /// Kapan terakhir ditandai "sudah diperpanjang" (jejak, bukan penilaian).
  DateTimeColumn get diperpanjangPada => dateTime().nullable()();
  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get diubahPada => dateTime().withDefault(currentDateAndTime)();

  // Unik (id_dokumen) lewat indeks SQL di `database.dart`.
}

// =========================== PLATFORM (FR-136/137/138/139/147/148) ========

/// Audit log lokal (FR-138) — mencatat perubahan angka penting.
///
/// Lokal, tanpa telemetri. `nilaiSebelum`/`nilaiSesudah` disimpan sebagai teks
/// supaya bisa memuat nominal, tanggal, atau status tanpa kolom tambahan.
class AuditLog extends Table {
  IntColumn get id => integer().autoIncrement()();
  DateTimeColumn get waktu => dateTime()();
  /// tagihan / transaksi / langganan / aset / kewajiban / tugas / kesehatan /
  /// dokumen / pengaturan / notifikasi / lain.
  TextColumn get modul => text()();
  /// buat / ubah / hapus / tandai / tunda / pulihkan / ekspor / impor.
  TextColumn get aksi => text()();
  TextColumn get entitas => text().nullable()();
  TextColumn get entitasId => text().nullable()();
  TextColumn get nilaiSebelum => text().nullable()();
  TextColumn get nilaiSesudah => text().nullable()();
  /// Kalimat siap tampil, mis. "Tagihan #18 ditandai lunas".
  TextColumn get ringkas => text()();
  /// sumber: layar / pengingat / kerja_latar / impor.
  TextColumn get sumber => text().withDefault(const Constant('layar'))();
}

/// Riwayat notifikasi (FR-147) — untuk Notification Center.
class NotifikasiRiwayat extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get pengingatId => integer().nullable()();
  DateTimeColumn get waktu => dateTime()();
  /// mendesak / penting / biasa.
  TextColumn get tingkat => text().withDefault(const Constant('biasa'))();
  TextColumn get kanal => text().withDefault(const Constant('push'))();
  TextColumn get judul => text()();
  TextColumn get isi => text()();
  /// baru / dibaca / selesai / ditunda.
  TextColumn get status => text().withDefault(const Constant('baru'))();
  DateTimeColumn get selesaiPada => dateTime().nullable()();
  /// Modul asal: tagihan / sholat / briefing / tugas / obat / dokumen / lain.
  TextColumn get sumber => text().withDefault(const Constant('lain'))();
}

/// Penundaan pengingat (FR-148).
///
/// **Jatuh tempo asli tidak pernah diubah** oleh tabel ini — hanya waktu
/// pengingat yang ditunda. Satu baris per pengingat (ditunda lagi = diperbarui).
class TundaPengingat extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get pengingatId => integer()();
  DateTimeColumn get kapan => dateTime()();
  TextColumn get alasan => text().nullable()();
  /// Berapa kali pengingat ini sudah ditunda (batas dijaga lapisan fitur).
  IntColumn get jumlahTunda => integer().withDefault(const Constant(1))();
  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();

  // Unik (pengingat_id) lewat indeks SQL di `database.dart`.
}

// =========================== UANG LANJUTAN (FR-73/74/75/77) ===============

/// Pembayaran kewajiban/utang (FR-74) — memisahkan pokok & bunga.
class PembayaranKewajiban extends Table {
  IntColumn get id => integer().autoIncrement()();
  /// Pengenal stabil lintas HP (FR-150). Kosong = belum pernah
  /// disinkronkan; mesin sinkron akan mengisinya sekali lalu tetap.
  TextColumn get uid => text().nullable()();
  IntColumn get kewajibanId => integer().references(Kewajiban, #id)();
  DateTimeColumn get tanggal => dateTime()();
  IntColumn get jumlahSen => integer()();
  /// Bagian pokok (mengurangi sisa utang) — boleh 0 bila skema bunga dulu.
  IntColumn get pokokSen => integer().withDefault(const Constant(0))();
  IntColumn get bungaSen => integer().withDefault(const Constant(0))();
  TextColumn get catatan => text().nullable()();
  DateTimeColumn get dicatatPada => dateTime().withDefault(currentDateAndTime)();
}

/// Pengeluaran terencana (FR-73) — uang yang HARUS tersedia sebelum tanggal
/// tertentu, tetapi belum menjadi transaksi.
class PengeluaranTerencana extends Table {
  IntColumn get id => integer().autoIncrement()();
  /// Pengenal stabil lintas HP (FR-150). Kosong = belum pernah
  /// disinkronkan; mesin sinkron akan mengisinya sekali lalu tetap.
  TextColumn get uid => text().nullable()();
  TextColumn get nama => text().withLength(min: 1, max: 120)();
  IntColumn get jumlahSen => integer()();
  DateTimeColumn get tanggal => dateTime()();
  IntColumn get kategoriId => integer().nullable()();
  TextColumn get catatan => text().nullable()();
  BoolColumn get aktif => boolean().withDefault(const Constant(true))();
  BoolColumn get sudahTerjadi => boolean().withDefault(const Constant(false))();
  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();
}

// =========================== IBADAH LANJUTAN (FR-91/92/93/95/100) =========

/// Pelacakan puasa (FR-92) — satu baris per tanggal per jenis puasa.
class LogPuasa extends Table {
  IntColumn get id => integer().autoIncrement()();
  /// Pengenal stabil lintas HP (FR-150). Kosong = belum pernah
  /// disinkronkan; mesin sinkron akan mengisinya sekali lalu tetap.
  TextColumn get uid => text().nullable()();
  DateTimeColumn get tanggal => dateTime()();
  /// ramadan / senin_kamis / ayyamul_bidh / sunnah / qadha / custom.
  TextColumn get jenis => text()();
  /// puasa / tidak. "tidak" dicatat apa adanya, tanpa penilaian.
  TextColumn get status => text().withDefault(const Constant('puasa'))();
  TextColumn get catatan => text().nullable()();
  DateTimeColumn get dicatatPada => dateTime().withDefault(currentDateAndTime)();

  // Unik (tanggal, jenis) lewat indeks SQL di `database.dart`.
}

/// Pelacakan Quran (FR-93) — baca, dengar, hafal baru, murajaah.
class LogQuran extends Table {
  IntColumn get id => integer().autoIncrement()();
  /// Pengenal stabil lintas HP (FR-150). Kosong = belum pernah
  /// disinkronkan; mesin sinkron akan mengisinya sekali lalu tetap.
  TextColumn get uid => text().nullable()();
  DateTimeColumn get tanggal => dateTime()();
  /// baca / dengar / hafal / murajaah.
  TextColumn get jenis => text()();
  RealColumn get jumlah => real().withDefault(const Constant(0))();
  /// halaman / ayat / menit / juz.
  TextColumn get satuan => text().withDefault(const Constant('halaman'))();
  /// Surah/ayat bila pengguna mengisi (mis. "Al-Baqarah 1-5").
  TextColumn get bagian => text().nullable()();
  TextColumn get catatan => text().nullable()();
  DateTimeColumn get dicatatPada => dateTime().withDefault(currentDateAndTime)();
}

/// Dzikir & doa (FR-95) — penghitung per sesi.
class LogDzikir extends Table {
  IntColumn get id => integer().autoIncrement()();
  /// Pengenal stabil lintas HP (FR-150). Kosong = belum pernah
  /// disinkronkan; mesin sinkron akan mengisinya sekali lalu tetap.
  TextColumn get uid => text().nullable()();
  DateTimeColumn get tanggal => dateTime()();
  /// pagi / petang / sebelum_tidur / custom.
  TextColumn get jenis => text()();
  TextColumn get nama => text().withLength(min: 1, max: 120)();
  IntColumn get target => integer().withDefault(const Constant(33))();
  IntColumn get tercatat => integer().withDefault(const Constant(0))();
  DateTimeColumn get selesaiPada => dateTime().nullable()();
  TextColumn get catatan => text().nullable()();
  DateTimeColumn get dicatatPada => dateTime().withDefault(currentDateAndTime)();
}

/// Refleksi malam / muhasabah (FR-100) — satu baris per tanggal.
///
/// Semua kolom bernilai "sudah/belum saya lakukan hari ini" dari sudut pandang
/// pengguna, BUKAN penilaian aplikasi. Tidak ada kolom skor.
class RefleksiMuhasabah extends Table {
  IntColumn get id => integer().autoIncrement()();
  /// Pengenal stabil lintas HP (FR-150). Kosong = belum pernah
  /// disinkronkan; mesin sinkron akan mengisinya sekali lalu tetap.
  TextColumn get uid => text().nullable()();
  DateTimeColumn get tanggal => dateTime()();
  /// Lima daftar refleksi bawaan PRD; null = tidak diisi (bukan berarti tidak).
  BoolColumn get sholatTerjaga => boolean().nullable()();
  BoolColumn get mengingatAllah => boolean().nullable()();
  BoolColumn get membantuOrang => boolean().nullable()();
  BoolColumn get menghindariDisesali => boolean().nullable()();
  BoolColumn get belajar => boolean().nullable()();
  BoolColumn get bersyukur => boolean().nullable()();
  TextColumn get catatan => text().nullable()();
  DateTimeColumn get dicatatPada => dateTime().withDefault(currentDateAndTime)();

  // Unik (tanggal) lewat indeks SQL di `database.dart`.
}


/// Catatan perubahan lokal yang belum terkirim (pola "outbox", FR-150).
///
/// Setiap tambah/ubah/hapus mencatatkan satu penanda. Penanda dibersihkan
/// HANYA setelah server menerima, jadi tidak ada perubahan yang bisa terlewat
/// — dan baris yang sudah dihapus tidak mungkin "hidup lagi" di HP lain.
class SinkronKotor extends Table {
  TextColumn get tabel => text()();
  TextColumn get uid => text()();

  /// true = baris ini dihapus di perangkat ini.
  BoolColumn get hapus => boolean().withDefault(const Constant(false))();
  DateTimeColumn get waktu => dateTime()();

  @override
  Set<Column> get primaryKey => {tabel, uid};
}

/// FR-105 — Jurnal kesehatan berbentuk angka (tekanan darah, gula darah, dst).
///
/// Menyimpan ANGKA apa adanya + satuan yang dipakai pengguna. Aplikasi hanya
/// menampilkan tren, tidak menafsirkan sebagai diagnosis.
class CatatanKesehatan extends Table {
  IntColumn get id => integer().autoIncrement()();
  /// Pengenal stabil lintas HP (FR-150). Kosong = belum pernah
  /// disinkronkan; mesin sinkron akan mengisinya sekali lalu tetap.
  TextColumn get uid => text().nullable()();

  /// tekanan_darah · detak_jantung · gula_darah · suhu · saturasi · kolesterol · lab
  TextColumn get jenis => text()();
  DateTimeColumn get waktu => dateTime()();

  /// Nilai utama (mis. sistolik, atau angka tunggal).
  RealColumn get nilai => real()();

  /// Nilai kedua bila jenisnya berpasangan (mis. diastolik).
  RealColumn get nilaiKedua => real().nullable()();

  /// Satuan yang dipakai pengguna (mis. mmHg, mg/dL) — disimpan apa adanya.
  TextColumn get satuan => text().withDefault(const Constant(''))();
  TextColumn get catatan => text().nullable()();

  /// Konteks pembacaan (khusus gula darah): puasa · sebelum_makan ·
  /// sesudah_makan · sewaktu · malam. Null = tidak diisi (data lama).
  TextColumn get konteks => text().nullable()();

  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();
}

/// FR-109 — Janji dokter / tes lab / kontrol, dengan pengingat 7 hari, 1 hari,
/// dan 2 jam sebelum jadwal.
class JanjiKesehatan extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get judul => text()();

  /// kontrol · lab · vaksin · gigi · lain
  TextColumn get jenis => text().withDefault(const Constant('kontrol'))();
  DateTimeColumn get waktu => dateTime()();
  TextColumn get tempat => text().nullable()();
  TextColumn get catatan => text().nullable()();
  BoolColumn get selesai => boolean().withDefault(const Constant(false))();

  /// Lead hari yang dipakai (mis. "7,1"); 2 jam sebelum diatur lewat saklar.
  TextColumn get pengingatHari => text().withDefault(const Constant('7,1'))();
  BoolColumn get ingatkanDuaJam =>
      boolean().withDefault(const Constant(true))();
  TextColumn get jamPengingat => text().withDefault(const Constant('08:00'))();

  /// Pengenal stabil untuk sinkron antar perangkat.
  TextColumn get uid => text().nullable()();
  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get diubahPada => dateTime().withDefault(currentDateAndTime)();
}

/// FR-51 — Catatan kas & utang informal (warung, kontrakan, utang-piutang, COD).
class KasInformal extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// utang (kita berutang) · piutang (orang berutang) · tunai (catatan kas)
  TextColumn get jenis => text()();

  /// Nama warung/orang tempat berutang.
  TextColumn get pihak => text()();
  DateTimeColumn get tanggal => dateTime()();
  IntColumn get jumlahSen => integer()();
  TextColumn get kodeMataUang => text().withDefault(const Constant('IDR'))();
  BoolColumn get lunas => boolean().withDefault(const Constant(false))();
  DateTimeColumn get tanggalLunas => dateTime().nullable()();
  DateTimeColumn get jatuhTempo => dateTime().nullable()();
  TextColumn get catatan => text().nullable()();
  TextColumn get uid => text().nullable()();
  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get diubahPada => dateTime().withDefault(currentDateAndTime)();
}

/// FR-94 — Pelacakan hafalan (hifz): baru, murajaah, perlu diulang.
class Hafalan extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// juz · surah
  TextColumn get jenis => text().withDefault(const Constant('surah'))();
  TextColumn get nama => text()();
  IntColumn get nomor => integer().nullable()();

  /// baru · murajaah · perlu_diulang · kuat
  TextColumn get status => text().withDefault(const Constant('baru'))();
  DateTimeColumn get terakhir => dateTime()();

  /// Aturan ulangan pilihan pengguna (hari). 0 = tidak dijadwalkan ulang.
  IntColumn get ulangSetiapHari => integer().withDefault(const Constant(7))();
  TextColumn get catatan => text().nullable()();
  TextColumn get uid => text().nullable()();
  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get diubahPada => dateTime().withDefault(currentDateAndTime)();
}

/// FR-96 — Zakat & sedekah: catatan infaq/sedekah (perhitungan zakat memakai
/// aset yang sudah ada + acuan nisab yang diisi pengguna).
class ZakatSedekah extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// zakat_maal · zakat_fitrah · infaq · sedekah · wakaf
  TextColumn get jenis => text()();
  DateTimeColumn get tanggal => dateTime()();
  IntColumn get jumlahSen => integer()();
  TextColumn get kodeMataUang => text().withDefault(const Constant('IDR'))();
  TextColumn get penerima => text().nullable()();
  TextColumn get catatan => text().nullable()();
  TextColumn get uid => text().nullable()();
  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get diubahPada => dateTime().withDefault(currentDateAndTime)();
}

/// FR-118 — Catatan & ide bebas (modul Pengetahuan).
class CatatanPengetahuan extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get judul => text()();
  TextColumn get isi => text()();

  /// Gagasan · rencana · kutipan · pelajaran · lain
  TextColumn get kategori => text().withDefault(const Constant('gagasan'))();
  TextColumn get tag => text().nullable()();
  BoolColumn get disematkan => boolean().withDefault(const Constant(false))();
  BoolColumn get arsip => boolean().withDefault(const Constant(false))();
  TextColumn get uid => text().nullable()();
  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get diubahPada => dateTime().withDefault(currentDateAndTime)();
}

/// FR-119 — Jurnal keputusan (Decision OS): apa diputuskan, pilihan yang
/// dipertimbangkan, keyakinan, dan hasil yang ditinjau kemudian.
class Keputusan extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get judul => text()();
  TextColumn get konteks => text().nullable()();

  /// Pilihan yang dipertimbangkan — satu pilihan per baris (apa adanya).
  TextColumn get pilihan => text().nullable()();
  TextColumn get dipilih => text().nullable()();
  TextColumn get alasan => text().nullable()();
  TextColumn get harapan => text().nullable()();
  /// Risiko yang disadari saat memutuskan (boleh kosong).
  TextColumn get risiko => text().nullable()();
  /// Biaya/ongkos yang disadari saat memutuskan, ditulis bebas (boleh kosong).
  TextColumn get biaya => text().nullable()();

  /// Keyakinan saat memutuskan (0–100 %).
  IntColumn get keyakinan => integer().withDefault(const Constant(50))();
  DateTimeColumn get diputuskanPada => dateTime()();

  /// Tanggal rencana meninjau hasil (boleh kosong).
  DateTimeColumn get tinjauPada => dateTime().nullable()();
  TextColumn get hasil => text().nullable()();
  DateTimeColumn get hasilPada => dateTime().nullable()();
  TextColumn get uid => text().nullable()();
  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get diubahPada => dateTime().withDefault(currentDateAndTime)();
}

/// FR-120 — Pelacakan pembelajaran: topik, sumber, menit belajar per catatan.
class Pembelajaran extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get topik => text()();
  TextColumn get sumber => text().nullable()();
  IntColumn get menit => integer().withDefault(const Constant(0))();
  DateTimeColumn get tanggal => dateTime()();

  /// belajar · latihan · selesai
  TextColumn get status => text().withDefault(const Constant('belajar'))();
  TextColumn get catatan => text().nullable()();
  TextColumn get uid => text().nullable()();
  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get diubahPada => dateTime().withDefault(currentDateAndTime)();
}

/// FR-121 — Pengulangan berkala: kartu tanya-jawab dengan kotak (box) dan
/// jadwal ulangan yang dihitung dari jawaban pengguna.
class KartuUlangan extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get pertanyaan => text()();
  TextColumn get jawaban => text()();
  TextColumn get topik => text().nullable()();

  /// Kotak 0–6; makin tinggi = makin lama jaraknya (lihat ulangan_berkala.dart).
  IntColumn get kotak => integer().withDefault(const Constant(0))();
  DateTimeColumn get ulanganBerikut => dateTime()();
  DateTimeColumn get terakhirDiulang => dateTime().nullable()();
  IntColumn get jumlahDiulang => integer().withDefault(const Constant(0))();
  IntColumn get jumlahBenar => integer().withDefault(const Constant(0))();
  TextColumn get uid => text().nullable()();
  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get diubahPada => dateTime().withDefault(currentDateAndTime)();
}

/// FR-122 — Pelacakan buku & bacaan.
class Bacaan extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get judul => text()();
  TextColumn get penulis => text().nullable()();

  /// buku · artikel · jurnal · audio · lain
  TextColumn get jenis => text().withDefault(const Constant('buku'))();
  IntColumn get halamanTotal => integer().nullable()();
  IntColumn get halamanKini => integer().withDefault(const Constant(0))();

  /// antre · dibaca · selesai · berhenti
  TextColumn get status => text().withDefault(const Constant('antre'))();
  DateTimeColumn get mulaiPada => dateTime().nullable()();
  DateTimeColumn get selesaiPada => dateTime().nullable()();

  /// Penilaian pengguna 0–5 (boleh kosong).
  IntColumn get nilai => integer().nullable()();
  TextColumn get catatan => text().nullable()();
  TextColumn get uid => text().nullable()();
  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get diubahPada => dateTime().withDefault(currentDateAndTime)();
}

/// FR-123 — Penghubung pengetahuan: tautan antar butir (catatan, keputusan,
/// bacaan, kartu ulangan) tanpa mengubah isi butir yang ditautkan.
class TautanPengetahuan extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// catatan · keputusan · bacaan · kartu · pembelajaran
  TextColumn get jenisA => text()();
  IntColumn get idA => integer()();
  TextColumn get judulA => text().withDefault(const Constant(''))();
  TextColumn get jenisB => text()();
  IntColumn get idB => integer()();
  TextColumn get judulB => text().withDefault(const Constant(''))();
  TextColumn get label => text().nullable()();
  TextColumn get uid => text().nullable()();
  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();
}

/// FR-110 — Catatan makan ringkas (quick log).
class CatatanMakan extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// sarapan · makan_siang · makan_malam · camilan
  TextColumn get jenis => text()();
  TextColumn get isi => text()();
  TextColumn get porsi => text().nullable()();
  /// Penilaian pengguna sendiri: baik / cukup / kurang (boleh kosong).
  TextColumn get mutu => text().nullable()();
  /// Perkiraan kalori makanan (kkal) — diisi pengguna sendiri, boleh kosong.
  RealColumn get kalori => real().nullable()();
  TextColumn get catatan => text().nullable()();
  DateTimeColumn get waktu => dateTime()();
  TextColumn get uid => text().nullable()();
  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get diubahPada => dateTime().withDefault(currentDateAndTime)();
}

/// FR-112 — Jurnal suasana hati & stres (skala 1–5, apa adanya dari pengguna).
class SuasanaHati extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// 1 = paling berat … 5 = paling ringan (label ada di layar).
  IntColumn get skor => integer()();
  IntColumn get energi => integer().nullable()();
  IntColumn get stres => integer().nullable()();
  TextColumn get pemicu => text().nullable()();
  TextColumn get catatan => text().nullable()();
  DateTimeColumn get waktu => dateTime()();
  TextColumn get uid => text().nullable()();
  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get diubahPada => dateTime().withDefault(currentDateAndTime)();
}

// ======================= PENDUKUNG SINKRON SEMUA MODUL (FR-150) ============

/// Sidik baris yang terakhir sudah tersinkron.
///
/// Dipakai mesin sinkron untuk mengetahui baris mana yang berubah/terhapus
/// TANPA mengubah satu pun berkas repositori lama (tidak ada jalur tulis baru
/// yang harus diingat): cukup bandingkan sidik isi baris.
class SinkronSidik extends Table {
  TextColumn get tabel => text()();
  TextColumn get uid => text()();
  /// Sidik isi baris (64 bit, heksadesimal) saat terakhir tersinkron.
  TextColumn get sidik => text()();
  DateTimeColumn get waktu => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {tabel, uid};
}

/// Kaitan antar-tabel yang belum bisa dipasang (baris induk belum turun dari
/// server). Disimpan apa adanya, dicoba ulang pada sinkron berikutnya — supaya
/// baris tidak pernah dipasang ke induk yang salah.
class SinkronTautanBelum extends Table {
  TextColumn get tabel => text()();
  TextColumn get uid => text()();
  /// Nama kolom foreign key di tabel anak, mis. `tagihan_id`.
  TextColumn get kolom => text()();
  /// uid baris induk yang ditunggu.
  TextColumn get uidInduk => text()();

  @override
  Set<Column> get primaryKey => {tabel, uid, kolom};
}

/// Lampiran (foto & rekaman suara) untuk catatan — FR-118.
///
/// Isi berkas dikirim sebagai potongan terenkripsi memakai kunci sinkron akun;
/// path lokal tidak pernah dikirim. HP penerima memverifikasi hash penuh lalu
/// menyimpan ulang ciphertext lokal melalui Android Keystore.
class Lampiran extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uid => text().nullable()();
  /// Tabel pemilik lampiran, mis. `catatan_pengetahuan`.
  TextColumn get indukTabel => text()();
  /// uid baris pemilik (bukan id angka, supaya tetap cocok antar HP).
  TextColumn get indukUid => text()();
  /// foto · suara
  TextColumn get jenis => text()();
  /// Jalur berkas di HP ini (folder dokumen aplikasi, bukan cache).
  TextColumn get berkas => text()();
  TextColumn get keterangan => text().withDefault(const Constant(''))();
  IntColumn get ukuranByte => integer().withDefault(const Constant(0))();
  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();
}


/// Riwayat perawatan/perbaikan aset — FR-125.
///
/// Dipisah dari [Perawatan] (yang menyimpan JADWAL) karena riwayat bisa
/// banyak baris per aset dan menyimpan biaya. `transaksiId` opsional mengaitkan
/// biaya ke pengeluaran yang sudah dicatat, jadi laporan tidak menghitung biaya
/// dua kali; biaya yang belum dikaitkan tetap dijumlahkan terpisah.
class RiwayatPerawatanAset extends Table {
  IntColumn get id => integer().autoIncrement()();
  /// Pengenal stabil lintas HP (FR-150).
  TextColumn get uid => text().nullable()();
  IntColumn get asetId => integer()();
  /// Uraian pekerjaan, mis. "ganti oli + filter udara".
  TextColumn get uraian => text().withLength(min: 1, max: 200)();
  DateTimeColumn get tanggal => dateTime()();
  /// Biaya (sen). 0 = belum diisi.
  IntColumn get biayaSen => integer().withDefault(const Constant(0))();
  /// Transaksi pengeluaran terkait (opsional) — FR-125.
  IntColumn get transaksiId => integer().nullable()();
  TextColumn get catatan => text().nullable()();
  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get diubahPada => dateTime().withDefault(currentDateAndTime)();
}


// =================== BATCH 6 (skema v13) ==================================
// FR-131 Family OS, FR-117 profil kesehatan, FR-108 brankas catatan medis.

/// Anggota keluarga & tanggung jawab — FR-131.
///
/// `pribadi` = data anggota ini terbatas: item yang pemilik/penanggung
/// jawabnya anggota ini disembunyikan di daftar sampai perangkat dibuka
/// (kunci layar dilepas). Dipakai untuk data anak.
class AnggotaKeluarga extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uid => text().nullable()();
  /// Pengenal stabil lintas HP.
  TextColumn get idAnggota => text()();
  TextColumn get nama => text().withLength(min: 1, max: 120)();
  /// pasangan / anak / orangtua / saudara / lain.
  TextColumn get hubungan => text().withDefault(const Constant('lain'))();
  DateTimeColumn get tanggalLahir => dateTime().nullable()();
  /// true = data anggota ini dibatasi (mis. anak).
  BoolColumn get pribadi => boolean().withDefault(const Constant(false))();
  TextColumn get catatan => text().nullable()();
  BoolColumn get arsip => boolean().withDefault(const Constant(false))();
  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get diubahPada => dateTime().withDefault(currentDateAndTime)();
}

/// Profil kesehatan & kontak darurat — FR-117.
///
/// Satu baris (id = 1) yang menyimpan keadaan Anda. `sembunyikanRincianDikunci`
/// menentukan apakah rincian sensitif (kondisi/obat/catatan) disembunyikan saat
/// kartu dibuka dari pintasan DI LAYAR KUNCI.
class ProfilKesehatan extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uid => text().nullable()();
  TextColumn get golonganDarah => text().nullable()();
  TextColumn get alergi => text().nullable()();
  TextColumn get kondisi => text().nullable()();
  TextColumn get obatPenting => text().nullable()();
  TextColumn get kontakNama => text().nullable()();
  TextColumn get kontakHubungan => text().nullable()();
  TextColumn get kontakTelepon => text().nullable()();
  TextColumn get catatan => text().nullable()();
  BoolColumn get sembunyikanRincianDikunci =>
      boolean().withDefault(const Constant(true))();
  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get diubahPada => dateTime().withDefault(currentDateAndTime)();
}

/// Brankas catatan medis — FR-108.
///
/// Berkas lampiran disimpan di `lampiran` (induk_tabel = `catatan_medis`) dan
/// DIENKRIPSI lewat Android Keystore (kanal `lifeos/berkas_medis`); bila
/// perangkat tidak mendukung, berkas TIDAK disimpan — layar menyatakannya apa
/// adanya, bukan menyimpan berkas mentah diam-diam.
class CatatanMedis extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uid => text().nullable()();
  /// lab / tahunan / resep / imunisasi / tagihan_medis / dokter / pencitraan / lain
  TextColumn get jenis => text().withDefault(const Constant('lab'))();
  TextColumn get judul => text().withLength(min: 1, max: 200)();
  DateTimeColumn get tanggal => dateTime()();
  /// Dokter / tenaga kesehatan yang menangani (opsional).
  TextColumn get tenagaKesehatan => text().nullable()();
  /// Laboratorium / rumah sakit / klinik (opsional).
  TextColumn get fasilitas => text().nullable()();
  /// Angka & hasil penting (opsional) — ikut pencarian.
  TextColumn get hasil => text().nullable()();
  /// Kesimpulan/ringkasan dari tenaga kesehatan (opsional).
  TextColumn get ringkasan => text().nullable()();
  TextColumn get catatan => text().nullable()();
  BoolColumn get arsip => boolean().withDefault(const Constant(false))();
  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get diubahPada => dateTime().withDefault(currentDateAndTime)();
}


/// FR-144 — tinjauan mingguan per pilar.
///
/// Satu baris per pekan (kunci: Senin pekan itu). Bagian yang diisi pengguna
/// hanya tiga kalimat bebas: apa yang membaik, apa yang perlu perhatian, dan
/// fokus pekan depan. Angka pendukungnya dihitung dari data, bukan disimpan di
/// sini, supaya tidak ada angka basi.
class TinjauanMingguan extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uid => text().nullable()();
  /// Senin awal pekan (jam 00:00) — penanda unik satu pekan.
  DateTimeColumn get pekanMulai => dateTime()();
  TextColumn get membaik => text().nullable()();
  TextColumn get perluPerhatian => text().nullable()();
  TextColumn get fokusPekanDepan => text().nullable()();
  BoolColumn get selesai => boolean().withDefault(const Constant(false))();
  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get diubahPada => dateTime().withDefault(currentDateAndTime)();
}

/// FR-145 — arsip laporan bulanan (signature).
///
/// Teks ringkas disimpan supaya laporan yang sudah dibuat bisa dibaca ulang
/// atau dibagikan tanpa menghitung ulang; angka kunci disimpan sebagai JSON
/// supaya bisa dibandingkan antar bulan ("apa yang membaik / berubah").
class ArsipLaporanBulanan extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uid => text().nullable()();
  /// 'YYYY-MM'.
  TextColumn get bulan => text()();
  TextColumn get ringkasTeks => text()();
  TextColumn get angkaJson => text().withDefault(const Constant('{}'))();
  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();
}


// ══════════════════════════════════════════════════════════════════════════
// Batch 9 — FR-97 Rencana Haji & Umrah (skema v15)
// ══════════════════════════════════════════════════════════════════════════

/// Rencana haji/umrah: target dana & tanggal keberangkatan (FR-97).
///
/// Aplikasi TIDAK menyarankan produk keuangan dan TIDAK menyimpan nomor
/// dokumen — hanya nama butir persiapan & statusnya (di `persiapan_ibadah`).
class RencanaIbadah extends Table {
  IntColumn get id => integer().autoIncrement()();
  /// Pengenal stabil lintas HP (FR-150). Kosong = belum pernah disinkronkan.
  TextColumn get uid => text().nullable()();
  /// `haji` / `umrah`.
  TextColumn get jenis => text().withDefault(const Constant('haji'))();
  TextColumn get nama => text().withLength(min: 1, max: 120)();
  /// Target dana dalam sen.
  IntColumn get targetSen => integer().withDefault(const Constant(0))();
  /// Dana yang sudah disisihkan (diisi manual oleh pengguna), satuan sen.
  IntColumn get terkumpulSen => integer().withDefault(const Constant(0))();
  DateTimeColumn get targetTanggal => dateTime()();
  TextColumn get catatan => text().nullable()();
  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get diubahPada => dateTime().withDefault(currentDateAndTime)();
}

/// Butir persiapan (dokumen/berkas) milik satu rencana (FR-97).
class PersiapanIbadah extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uid => text().nullable()();
  IntColumn get rencanaId => integer().references(RencanaIbadah, #id)();
  TextColumn get nama => text().withLength(min: 1, max: 160)();
  BoolColumn get selesai => boolean().withDefault(const Constant(false))();
  DateTimeColumn get tanggalTarget => dateTime().nullable()();
  TextColumn get catatan => text().nullable()();
  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();
}


/// Perjalanan (FR-134) — satu perjalanan menyatukan jadwal, anggaran
/// (terhubung Finance lewat `transaksi.perjalanan_uid`) dan dokumen
/// (lewat `item_perjalanan.dokumen_uid`).
class Perjalanan extends Table {
  IntColumn get id => integer().autoIncrement()();
  /// Pengenal stabil lintas HP (FR-150).
  TextColumn get uid => text().nullable()();
  TextColumn get idPerjalanan => text()();
  TextColumn get nama => text().withLength(min: 1, max: 120)();
  TextColumn get tujuan => text().withDefault(const Constant(''))();
  DateTimeColumn get mulai => dateTime()();
  DateTimeColumn get sampai => dateTime()();
  /// Anggaran dalam sen; 0 = belum diisi (layar menyebut apa adanya).
  IntColumn get anggaranSen => integer().withDefault(const Constant(0))();
  TextColumn get catatan => text().nullable()();
  BoolColumn get arsip => boolean().withDefault(const Constant(false))();
  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get diubahPada => dateTime().withDefault(currentDateAndTime)();
}

/// Isi perjalanan (FR-134): agenda, tiket, hotel, dokumen, daftar bawaan.
class ItemPerjalanan extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uid => text().nullable()();
  TextColumn get idItem => text()();
  /// uid perjalanan induk (bukan id angka) supaya tetap cocok antar HP.
  TextColumn get perjalananUid => text()();
  /// agenda / tiket / hotel / bawaan / dokumen / lain.
  TextColumn get jenis => text().withDefault(const Constant('lain'))();
  TextColumn get judul => text().withLength(min: 1, max: 160)();
  DateTimeColumn get waktu => dateTime().nullable()();
  TextColumn get tempat => text().nullable()();
  /// Perkiraan biaya (sen) — rencana, bukan realisasi.
  IntColumn get biayaSen => integer().withDefault(const Constant(0))();
  /// Untuk bawaan/agenda: sudah dibawa/dikerjakan.
  BoolColumn get selesai => boolean().withDefault(const Constant(false))();
  /// uid dokumen pada Document OS (FR-128/129) bila item ini menautkan dokumen.
  TextColumn get dokumenUid => text().nullable()();
  TextColumn get catatan => text().nullable()();
  IntColumn get urutan => integer().withDefault(const Constant(0))();
  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();
}

/// Catatan jurnal perjalanan (FR-135): tempat, kenangan, penilaian, foto.
///
/// `transaksiId` adalah tautan ke baris keuangan yang DIBUAT OTOMATIS saat
/// pengeluaran diisi — inilah yang membuat pengeluaran perjalanan masuk
/// laporan keuangan tanpa input ulang.
class CatatanPerjalanan extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uid => text().nullable()();
  TextColumn get idCatatan => text()();
  TextColumn get perjalananUid => text()();
  DateTimeColumn get tanggal => dateTime()();
  TextColumn get judul => text().withLength(min: 1, max: 160)();
  TextColumn get tempat => text().nullable()();
  TextColumn get cerita => text().nullable()();
  /// 1–5; null = belum dinilai.
  IntColumn get penilaian => integer().nullable()();
  IntColumn get pengeluaranSen => integer().withDefault(const Constant(0))();
  IntColumn get transaksiId =>
      integer().nullable().references(Transaksi, #id)();
  IntColumn get jumlahFoto => integer().withDefault(const Constant(0))();
  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get diubahPada => dateTime().withDefault(currentDateAndTime)();
}

/// Kas & tanggung jawab rumah tangga (FR-133): "siapa bayar apa".
class TanggungJawabRumah extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uid => text().nullable()();
  TextColumn get idTanggungJawab => text()();
  TextColumn get nama => text().withLength(min: 1, max: 120)();
  IntColumn get jumlahSen => integer().withDefault(const Constant(0))();
  DateTimeColumn get jatuhTempo => dateTime()();
  /// sekali / bulanan / tahunan.
  TextColumn get frekuensi => text().withDefault(const Constant('bulanan'))();
  /// Untuk siapa (pemilik manfaat) & siapa yang membayar.
  TextColumn get pemilikNama => text().nullable()();
  TextColumn get penanggungJawabNama => text().nullable()();
  BoolColumn get lunas => boolean().withDefault(const Constant(false))();
  DateTimeColumn get tanggalBayar => dateTime().nullable()();
  TextColumn get catatanPelunasan => text().nullable()();
  /// Kapan pengingat halus terakhir dikirim (pembatas sekali sehari).
  DateTimeColumn get diingatkanPada => dateTime().nullable()();
  TextColumn get catatan => text().nullable()();
  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get diubahPada => dateTime().withDefault(currentDateAndTime)();
}


/// FR-48 — Dana persiapan: uang yang disisihkan untuk kebutuhan terencana.
class DanaPersiapan extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uid => text().nullable()();
  TextColumn get nama => text().withLength(min: 1, max: 120)();
  IntColumn get targetSen => integer().withDefault(const Constant(0))();
  IntColumn get tersediaSen => integer().withDefault(const Constant(0))();
  DateTimeColumn get tanggalTarget => dateTime().nullable()();
  TextColumn get catatan => text().nullable()();
  BoolColumn get arsip => boolean().withDefault(const Constant(false))();
  DateTimeColumn get diubahPada => dateTime().withDefault(currentDateAndTime)();
}

/// FR-48 — riwayat setoran tiap dana persiapan.
class SetoranDana extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uid => text().nullable()();
  TextColumn get danaUid => text()();
  IntColumn get jumlahSen => integer()();
  DateTimeColumn get tanggal => dateTime()();
  TextColumn get catatan => text().nullable()();
  DateTimeColumn get diubahPada => dateTime().withDefault(currentDateAndTime)();
}

/// FR-47 — grup patungan.
class GrupPatungan extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uid => text().nullable()();
  TextColumn get nama => text().withLength(min: 1, max: 120)();
  TextColumn get catatan => text().nullable()();
  TextColumn get kodeUndangan => text().nullable()();
  BoolColumn get arsip => boolean().withDefault(const Constant(false))();
  DateTimeColumn get diubahPada => dateTime().withDefault(currentDateAndTime)();
}

/// FR-47 — anggota grup patungan.
class AnggotaPatungan extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uid => text().nullable()();
  TextColumn get grupUid => text()();
  TextColumn get nama => text().withLength(min: 1, max: 120)();
  DateTimeColumn get diubahPada => dateTime().withDefault(currentDateAndTime)();
}

/// FR-47 — belanja/nota di dalam grup.
class BelanjaPatungan extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uid => text().nullable()();
  TextColumn get grupUid => text()();
  TextColumn get judul => text().withLength(min: 1, max: 160)();
  IntColumn get totalSen => integer().withDefault(const Constant(0))();
  TextColumn get pembayar => text().withDefault(const Constant(''))();
  DateTimeColumn get tanggal => dateTime()();
  TextColumn get cara => text().withDefault(const Constant('sama'))();
  TextColumn get catatan => text().nullable()();
  DateTimeColumn get diubahPada => dateTime().withDefault(currentDateAndTime)();
}

/// FR-47 — bagian tiap anggota pada satu belanja.
class BagianPatungan extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uid => text().nullable()();
  TextColumn get belanjaUid => text()();
  TextColumn get anggota => text().withDefault(const Constant(''))();
  IntColumn get jumlahSen => integer().withDefault(const Constant(0))();
  DateTimeColumn get diubahPada => dateTime().withDefault(currentDateAndTime)();
}

/// FR-55 — catatan delegasi pengingat (siapa diminta apa, kapan).
class DelegasiPengingat extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uid => text().nullable()();
  TextColumn get judul => text().withLength(min: 1, max: 160)();
  TextColumn get keNama => text().withDefault(const Constant(''))();
  TextColumn get nomor => text().withDefault(const Constant(''))();
  TextColumn get kanal => text().withDefault(const Constant('wa'))();
  DateTimeColumn get waktu => dateTime()();
  TextColumn get teks => text().withDefault(const Constant(''))();
  DateTimeColumn get diubahPada => dateTime().withDefault(currentDateAndTime)();
}


/// FR-43 — rumah tangga (wadah tagihan bersama; anggota memakai tabel
/// `anggota_keluarga` yang sudah ada, jadi orangnya satu sumber).
class RumahTangga extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uid => text().nullable()();
  TextColumn get nama => text().withLength(min: 1, max: 120)();
  TextColumn get kodeUndangan => text().nullable()();
  TextColumn get catatan => text().nullable()();
  BoolColumn get arsip => boolean().withDefault(const Constant(false))();
  DateTimeColumn get diubahPada => dateTime().withDefault(currentDateAndTime)();
}

/// FR-43 — tagihan bersama di dalam satu rumah tangga.
class TagihanRumahBersama extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uid => text().nullable()();
  TextColumn get rumahUid => text()();
  TextColumn get judul => text().withLength(min: 1, max: 160)();
  IntColumn get totalSen => integer().withDefault(const Constant(0))();
  DateTimeColumn get jatuhTempo => dateTime()();
  TextColumn get penanggung => text().withDefault(const Constant(''))();
  TextColumn get catatan => text().nullable()();
  BoolColumn get arsip => boolean().withDefault(const Constant(false))();
  DateTimeColumn get diubahPada => dateTime().withDefault(currentDateAndTime)();
}

/// FR-43 — bagian satu anggota pada satu tagihan bersama + catatan bayarnya.
class BagianTagihanRumah extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uid => text().nullable()();
  TextColumn get tagihanUid => text()();
  TextColumn get anggota => text().withLength(min: 1, max: 120)();
  IntColumn get jumlahSen => integer().withDefault(const Constant(0))();
  IntColumn get dibayarSen => integer().withDefault(const Constant(0))();
  DateTimeColumn get waktuBayar => dateTime().nullable()();
  TextColumn get catatan => text().nullable()();
  DateTimeColumn get diubahPada => dateTime().withDefault(currentDateAndTime)();
}

/// FR-56 — izin sub-akses keluarga per anggota × modul (bawaan: tidak aktif).
class IzinSubAksesKeluarga extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uid => text().nullable()();
  IntColumn get anggotaId => integer()();
  TextColumn get modul => text()();
  BoolColumn get bolehLihat => boolean().withDefault(const Constant(true))();
  BoolColumn get bolehTambah => boolean().withDefault(const Constant(false))();
  BoolColumn get aktif => boolean().withDefault(const Constant(true))();
  DateTimeColumn get diubahPada => dateTime().withDefault(currentDateAndTime)();
}

/// FR-39/FR-59 — hasil pemindaian SMS bank (on-device, opt-in).
class PemindaianBank extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uid => text().nullable()();
  IntColumn get pesanId => integer().nullable()();
  TextColumn get sumber => text()();
  TextColumn get teks => text()();
  DateTimeColumn get waktuPesan => dateTime()();
  IntColumn get nominalSen => integer().nullable()();
  TextColumn get jenis => text().withDefault(const Constant('tidak'))();
  TextColumn get keterangan => text().nullable()();
  IntColumn get saldoSen => integer().nullable()();
  IntColumn get keyakinan => integer().withDefault(const Constant(0))();
  TextColumn get status => text().withDefault(const Constant('baru'))();
  TextColumn get tagihanUid => text().nullable()();
  DateTimeColumn get diubahPada => dateTime().withDefault(currentDateAndTime)();
}

// ───────────────────────────────────────────────────────────────────────────
// v19 — Gelombang 1 SDD v19 (Aaron, 23 Sep 2026): empat tabel "jaringan ikat".
// Kotak masuk (tangkap cepat < 3 detik), catatan harian (tulang punggung
// kronologis), tautan (backlink lintas SEMUA entitas), sorotan (kutipan yang
// ditinggikan). Pola polimorfik mengikuti `lampiran.induk_tabel` + `induk_uid`
// yang sudah ada; pengenal antar HP memakai `uid`, bukan id angka.
// ───────────────────────────────────────────────────────────────────────────

/// SDD-B1 · Kotak Masuk — pintu masuk universal (tangkap cepat).
///
/// Satu tempat untuk menaruh APA SAJA tanpa memilih kategori lebih dulu;
/// penyortiran dilakukan belakangan (triase). `jenisTebakan` +
/// `tebakanKeyakinan` hanya **usulan mesin** — pengguna yang memutuskan.
class KotakMasuk extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uid => text().nullable()();

  /// Isi mentah: diketik, ditempel, atau hasil transkripsi suara.
  TextColumn get isi => text().withDefault(const Constant(''))();

  /// teks · gambar · suara · berkas · tautan
  TextColumn get jenisMedia => text().withDefault(const Constant('teks'))();

  /// uid baris `lampiran` bila ada (pola `lampiran.induk_uid`).
  TextColumn get lampiranUid => text().nullable()();

  /// Alamat sumber bila [jenisMedia] = 'tautan'.
  TextColumn get tautan => text().nullable()();

  /// widget · bagikan · suara · pintasan · process_text · notifikasi · layar
  TextColumn get sumber => text().withDefault(const Constant('layar'))();

  /// Tebakan tujuan oleh pengurai cerdas (tagihan/transaksi/pengetahuan/…).
  TextColumn get jenisTebakan => text().nullable()();

  /// 0.0–1.0; 0 = tidak ada tebakan (usulan lemah disembunyikan).
  RealColumn get tebakanKeyakinan => real().withDefault(const Constant(0.0))();

  /// baru · diproses · diarsipkan · dibuang
  TextColumn get status => text().withDefault(const Constant('baru'))();

  /// Nama tabel tujuan setelah triase; null = belum dipindahkan.
  TextColumn get tujuanTabel => text().nullable()();

  /// uid baris tujuan (BUKAN id angka).
  TextColumn get tujuanUid => text().nullable()();

  /// Anggota keluarga pemilik catatan (opsional).
  IntColumn get anggotaId =>
      integer().nullable().references(AnggotaKeluarga, #id)();

  /// Kapan triase selesai; null = belum.
  DateTimeColumn get diprosesPada => dateTime().nullable()();

  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get diubahPada => dateTime().withDefault(currentDateAndTime)();
}

/// SDD-B2 · Catatan Harian — tulang punggung kronologis (satu halaman/hari).
///
/// Ringkasan mesin disimpan TERPISAH dari [isi] supaya tulisan pengguna tidak
/// pernah tertimpa proses otomatis. [tanggalKunci] ('YYYY-MM-DD') yang menjamin
/// "satu halaman per hari", bukan kolom tanggal — bentuk penyimpanan DateTime
/// di proyek ini bercampur (angka unix atau teks).
class CatatanHarian extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uid => text().nullable()();

  /// Hari yang diwakili (tengah malam waktu lokal).
  DateTimeColumn get tanggal => dateTime()();

  /// 'YYYY-MM-DD' — kunci unik satu halaman per hari.
  TextColumn get tanggalKunci => text()();

  /// Tulisan bebas pengguna (markdown ringan).
  TextColumn get isi => text().withDefault(const Constant(''))();

  /// Ringkasan buatan mesin — TIDAK PERNAH menimpa [isi].
  TextColumn get ringkasanMesin => text().nullable()();

  /// Sorotan otomatis hari itu, JSON array (agenda, tagihan, sholat, tidur…).
  TextColumn get sorotan => text().withDefault(const Constant('[]'))();

  /// Salinan skor suasana 0–5 untuk grafik cepat; sumber tetap `suasana_hati`.
  IntColumn get suasana => integer().nullable()();

  /// Menit tidur (denormalisasi sengaja, untuk ringkasan cepat).
  IntColumn get tidurMenit => integer().nullable()();

  /// 1–5 tingkat energi (denormalisasi).
  IntColumn get energi => integer().nullable()();

  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get diubahPada => dateTime().withDefault(currentDateAndTime)();
}

/// SDD-B3 · Tautan — graf polimorfik antar SEMUA entitas (backlink).
///
/// Generalisasi `tautan_pengetahuan` dengan perbedaan penting: tabel lama
/// memakai ID ANGKA, tabel ini memakai UID (stabil lintas HP). Tautan berarah
/// (A→B); panel "Dirujuk oleh" membaca arah balik lewat `idx_tautan_balik`.
class Tautan extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uid => text().nullable()();

  /// Nama tabel SQL entitas A (mis. `tagihan`, `catatan_pengetahuan`).
  TextColumn get entitasA => text()();

  /// uid baris A.
  TextColumn get uidA => text()();

  /// Judul A saat tautan dibuat (panel backlink tampil tanpa join).
  TextColumn get judulA => text().withDefault(const Constant(''))();

  TextColumn get entitasB => text()();
  TextColumn get uidB => text()();
  TextColumn get judulB => text().withDefault(const Constant(''))();

  /// manual · mesin · impor
  TextColumn get sumber => text().withDefault(const Constant('manual'))();

  /// Label relasi opsional: "dibayar ke", "dokter penangan", "dipakai di".
  TextColumn get label => text().nullable()();

  /// 0.0–1.0 untuk tautan mesin (unlinked mention).
  RealColumn get kekuatan => real().nullable()();

  /// true = usulan mesin yang belum diterima pengguna.
  BoolColumn get usulan => boolean().withDefault(const Constant(false))();

  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();
}

/// SDD-B4 · Sorotan — kutipan yang ditinggikan dari entitas apa pun.
///
/// Bahan baku ringkasan progresif: sorotan → ringkasan → artikel.
class Sorotan extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uid => text().nullable()();

  /// Nama tabel SQL pemilik (pola `lampiran.induk_tabel`).
  TextColumn get entitas => text()();

  /// uid baris pemilik.
  TextColumn get entitasUid => text()();

  /// Teks yang ditinggikan pengguna; tidak boleh kosong (dijaga repositori).
  TextColumn get kutipan => text()();

  /// Offset karakter di dalam isi sumber; null = tidak dilacak.
  IntColumn get mulai => integer().nullable()();
  IntColumn get akhir => integer().nullable()();

  /// Penanda warna opsional (#RRGGBB), mengikuti pola kolom `warna` repo.
  TextColumn get warna => text().nullable()();

  /// Catatan pengguna atas sorotan ini.
  TextColumn get catatan => text().nullable()();

  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();
}


// ═══════════════════════════════════════════════════════════════════════════════
// SDD v19 Gelombang 2 — lima tabel kesehatan (skema v20)
//
// Aturan yang dipegang seluruh tabel di bawah:
//   * aplikasi MENYAJIKAN, tidak mendiagnosis;
//   * rentang rujukan/ambang berasal dari laboratorium atau tenaga kesehatan
//     PENGGUNA, bukan dari aplikasi;
//   * nilai yang tidak bisa dihitung dengan jujur dibiarkan kosong (null),
//     tidak ditebak.
// ═══════════════════════════════════════════════════════════════════════════════

/// SDD-H1 — Hasil laboratorium (kepala panel).
///
/// Satu lembar hasil lab = satu induk + banyak [AnalitLab]. Sebelumnya
/// `CatatanKesehatan` menyimpan satu nilai per baris sehingga satu lembar
/// laporan darah lengkap memaksa pengguna membuat belasan baris terpisah.
class HasilLab extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uid => text().nullable()();

  /// Pengenal stabil lintas HP (pola id_dokumen / id_anggota / id_transaksi).
  TextColumn get idHasil => text()();

  /// Tanggal pengambilan sampel.
  DateTimeColumn get tanggal => dateTime()();

  /// Darah Lengkap · Lipid · Fungsi Hati · Fungsi Ginjal · HbA1c ·
  /// Urinalisis · Tiroid · lain.
  TextColumn get namaPanel => text()();

  TextColumn get laboratorium => text().nullable()();
  TextColumn get dokter => text().nullable()();

  /// Anggota keluarga pemilik hasil.
  IntColumn get anggotaId =>
      integer().nullable().references(AnggotaKeluarga, #id)();

  /// uid baris `lampiran` (foto/PDF hasil) — pola lampiran.induk_uid.
  TextColumn get lampiranUid => text().nullable()();

  TextColumn get catatan => text().nullable()();

  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get diubahPada => dateTime().withDefault(currentDateAndTime)();
}

/// SDD-H2 — Satu baris per analit di dalam satu panel hasil lab.
///
/// Rentang rujukan berasal dari LABORATORIUM PENGGUNA (diisi manual atau dari
/// pembacaan laporan), BUKAN dari aplikasi. Aplikasi hanya menyatakan "di luar
/// rentang yang Anda catat" — tidak pernah "Anda sakit".
class AnalitLab extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uid => text().nullable()();

  IntColumn get hasilLabId => integer().references(HasilLab, #id)();

  /// Hemoglobin · Leukosit · Hematokrit · Trombosit · Kolesterol Total ·
  /// LDL · HDL · Trigliserida · SGOT · SGPT · Kreatinin · Ureum · HbA1c · TSH.
  TextColumn get nama => text()();

  /// Nilai angka. Kosong bila hasilnya non-numerik (mis. "negatif").
  RealColumn get nilai => real().nullable()();

  /// Nilai non-numerik apa adanya dari laporan lab (mis. "negatif", "<0,5").
  TextColumn get nilaiTeks => text().nullable()();

  /// Satuan dari laporan pengguna (mis. g/dL, mg/dL, mmol/L).
  TextColumn get satuan => text().withDefault(const Constant(''))();

  /// Rentang RUJUKAN DARI LABORATORIUM PENGGUNA — bukan dari aplikasi.
  RealColumn get rujukanBawah => real().nullable()();
  RealColumn get rujukanAtas => real().nullable()();

  /// normal · rendah · tinggi · kritis · tidak_dinilai.
  ///
  /// Diisi dari bendera laporan lab, atau dihitung HANYA bila rentang rujukan
  /// diisi. Bila rentang kosong → wajib 'tidak_dinilai', tidak menebak.
  TextColumn get bendera =>
      text().withDefault(const Constant('tidak_dinilai'))();

  TextColumn get catatan => text().nullable()();
  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();
}

/// SDD-H3 — Log gejala terstruktur.
///
/// `berat` adalah PERSEPSI PENGGUNA (1–5), bukan penilaian aplikasi —
/// mengikuti disiplin kolom `tidur.kualitas` yang sudah ada.
class Gejala extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uid => text().nullable()();

  /// sakit kepala · pusing · mual · nyeri perut · lemas · batuk ·
  /// nyeri sendi · sesak · demam · lain.
  TextColumn get nama => text()();

  /// 1–5 (persepsi pengguna). Kosong = tidak diisi. Bukan penilaian aplikasi.
  IntColumn get berat => integer().nullable()();

  DateTimeColumn get mulai => dateTime()();

  /// Kosong = masih berlangsung.
  DateTimeColumn get selesai => dateTime().nullable()();

  IntColumn get durasiMenit => integer().nullable()();

  /// kepala · perut · punggung · sendi · dada · tenggorokan · lain.
  TextColumn get lokasiTubuh => text().nullable()();

  IntColumn get anggotaId =>
      integer().nullable().references(AnggotaKeluarga, #id)();

  TextColumn get catatan => text().nullable()();

  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get diubahPada => dateTime().withDefault(currentDateAndTime)();
}

/// SDD-H4 — Register imunisasi (rekaman, bukan janji).
///
/// `janji_kesehatan` mencatat JANJI vaksinasi; tabel ini mencatat REKAMANNYA.
/// Ini satu-satunya tabel v19 dengan kaitan anggota yang WAJIB terisi —
/// imunisasi selalu milik seseorang.
class Imunisasi extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uid => text().nullable()();

  IntColumn get anggotaId => integer().references(AnggotaKeluarga, #id)();

  /// BCG, Hepatitis B, Polio, DPT, Campak, dan seterusnya.
  TextColumn get namaVaksin => text()();

  IntColumn get dosisKe => integer().withDefault(const Constant(1))();

  DateTimeColumn get tanggal => dateTime()();

  /// Untuk penelusuran batch.
  TextColumn get nomorBatch => text().nullable()();

  /// Posyandu / puskesmas / klinik.
  TextColumn get tempat => text().nullable()();

  /// Nama petugas.
  TextColumn get pemberi => text().nullable()();

  /// Reaksi yang dicatat pengguna (mis. "demam ringan 1 hari").
  TextColumn get reaksi => text().nullable()();

  /// Perkiraan dosis berikutnya — DIISI pengguna/bidan, BUKAN dihitung
  /// aplikasi. Jadwal imunisasi adalah keputusan klinis.
  DateTimeColumn get berikutnyaPada => dateTime().nullable()();

  TextColumn get catatan => text().nullable()();
  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get diubahPada => dateTime().withDefault(currentDateAndTime)();
}

/// SDD-H5 — Tumbuh kembang anak.
///
/// `persentilBmi` dihitung dari tabel referensi yang DIBUNDEL di aplikasi
/// (data publik, tanpa internet). Aplikasi MENYAJIKAN posisi anak pada kurva
/// referensi — tidak pernah menyatakan anak "normal" atau "bermasalah".
class TumbuhKembang extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uid => text().nullable()();

  IntColumn get anggotaId => integer().references(AnggotaKeluarga, #id)();

  DateTimeColumn get tanggal => dateTime()();

  /// Dihitung dari tanggal lahir anggota.
  IntColumn get umurBulan => integer()();

  RealColumn get beratKg => real().nullable()();
  RealColumn get tinggiCm => real().nullable()();
  RealColumn get lingkarKepalaCm => real().nullable()();

  /// Persentil BMI dari kurva referensi; kosong bila data kurang (mis. tinggi
  /// belum diisi). Aplikasi tidak menebak.
  RealColumn get persentilBmi => real().nullable()();

  TextColumn get catatan => text().nullable()();
  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();
}


/// SDD-R1 — Orang (CRM pribadi).
///
/// Anggota keluarga inti ada di `anggota_keluarga`; tabel ini untuk manusia
/// di LUAR lingkaran itu: dokter, guru anak, tetangga, atasan, montir, pemilik
/// kontrakan. Bila orang yang sama juga anggota keluarga, isi [anggotaId] —
/// dan hanya boleh ada SATU baris `orang` per anggota keluarga.
class Orang extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uid => text().nullable()();

  /// Pengenal stabil lintas HP (pola id_anggota / id_dokumen).
  TextColumn get idOrang => text()();

  TextColumn get nama => text().withLength(min: 1, max: 120)();

  /// keluarga · teman · rekan · dokter · guru · vendor · tetangga · lain
  TextColumn get hubungan => text().withDefault(const Constant('lain'))();

  /// Peran bebas (mis. "dokter gigi anak", "montir langganan").
  TextColumn get peran => text().nullable()();

  TextColumn get telepon => text().nullable()();
  TextColumn get email => text().nullable()();
  DateTimeColumn get ulangTahun => dateTime().nullable()();

  /// Bila orang ini juga anggota keluarga inti — memakai pola FK yang sama.
  IntColumn get anggotaId =>
      integer().nullable().references(AnggotaKeluarga, #id)();

  /// Terakhir dihubungi — DIISI PENGGUNA, bukan dilacak otomatis.
  DateTimeColumn get terakhirDihubungi => dateTime().nullable()();

  TextColumn get catatan => text().nullable()();
  BoolColumn get arsip => boolean().withDefault(const Constant(false))();

  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get diubahPada => dateTime().withDefault(currentDateAndTime)();
}

/// SDD-A1 — Temuan korelasi lintas domain.
///
/// Disiplin statistik yang WAJIB dipegang `temuan_repository.dart`:
///   * minimal n = 14 pasangan sebelum temuan boleh ditampilkan;
///   * n SELALU ditampilkan ke pengguna;
///   * bahasa selalu "pola terlihat di catatan Anda", TIDAK PERNAH diagnosis.
///
/// Catatan penamaan: kelas ini bernama `Temuan` (tabel drift). Ada kelas lain
/// bernama `Temuan` di `lib/core/analitik/temuan_pintar.dart` (temuan sesaat,
/// FR-142). Berkas yang butuh keduanya wajib memakai `hide`/`as`.
class Temuan extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uid => text().nullable()();

  /// Kode stabil pasangan yang diuji, mis. `tidur~suasana_hati`.
  TextColumn get kode => text()();

  TextColumn get judul => text()();
  TextColumn get uraian => text()();

  /// Koefisien korelasi Spearman — tandanya menentukan arah.
  RealColumn get kekuatan => real()();

  /// Jumlah pasangan (n). WAJIB >= 14 untuk ditampilkan.
  IntColumn get ukuranSampel => integer()();

  /// Nilai-p. Null bila tidak dihitung.
  RealColumn get nilaiP => real().nullable()();

  DateTimeColumn get rentangMulai => dateTime()();
  DateTimeColumn get rentangSelesai => dateTime()();

  /// Kapan mesin terakhir menghitung ulang temuan ini.
  DateTimeColumn get dihitungPada => dateTime().withDefault(currentDateAndTime)();

  /// Reaksi pengguna: null = belum, true = "ya, saya sadar", false = "bukan begitu".
  BoolColumn get dikonfirmasiPengguna => boolean().nullable()();

  BoolColumn get diabaikan => boolean().withDefault(const Constant(false))();
}

/// Siklus haid (ditambahkan 12 Okt 2026).
///
/// Satu baris = satu periode haid. `selesai` kosong berarti masih berlangsung.
/// Aplikasi hanya MENGHITUNG perkiraan siklus berikutnya dari riwayat ini;
/// tidak ada diagnosis, tidak ada saran obat, dan perkiraan ini bukan alat
/// kontrasepsi.
class CatatanSiklus extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uid => text().nullable()();

  /// Hari pertama haid.
  DateTimeColumn get mulai => dateTime()();

  /// Hari terakhir haid. Kosong = masih berlangsung.
  DateTimeColumn get selesai => dateTime().nullable()();

  /// ringan · sedang · berat (persepsi pengguna, boleh kosong).
  TextColumn get aliran => text().nullable()();

  /// Gejala yang dirasa, dipisah koma (mis. `kram,lelah,mood`).
  TextColumn get gejala => text().nullable()();

  TextColumn get catatan => text().nullable()();

  DateTimeColumn get dibuatPada => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get diubahPada => dateTime().withDefault(currentDateAndTime)();
}
