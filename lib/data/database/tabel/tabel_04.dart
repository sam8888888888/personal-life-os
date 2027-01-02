// Bagian tabel 4 dari 5 — dipecah dari tabel.dart (audit P3-5).
// Berkas ini bagian dari pustaka tabel.dart; jangan diimpor langsung.
part of '../tabel.dart';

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
