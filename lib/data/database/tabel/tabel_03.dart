// Bagian tabel 3 dari 5 — dipecah dari tabel.dart (audit P3-5).
// Berkas ini bagian dari pustaka tabel.dart; jangan diimpor langsung.
part of '../tabel.dart';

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
