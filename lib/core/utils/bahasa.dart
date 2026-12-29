/// FR-152 — Lapisan bahasa (Indonesia · Melayu · Inggris).
///
/// Cara pakai: layar memanggil `tr('kunci')` (atau `tr('kunci', {'n': '3'})`
/// untuk teks berparameter) supaya teks ikut pilihan bahasa di Pengaturan.
///
/// Kejujuran status: lapisan ini + kamus + pemasangannya sudah berlaku untuk
/// kerangka aplikasi (judul tab, Pengaturan, dan semua layar baru). Layar yang
/// dibuat SEBELUM lapisan ini masih berbahasa Indonesia — dicatat apa adanya
/// di peta fitur (FR-152 SEBAGIAN), bukan diklaim tuntas.
library;

import 'package:flutter/widgets.dart';

enum Bahasa {
  indonesia('id', 'ID', 'Indonesia', Locale('id', 'ID')),
  melayu('ms', 'MS', 'Melayu', Locale('ms', 'MY')),
  inggris('en', 'EN', 'English', Locale('en', 'US'));

  const Bahasa(this.kode, this.kodePendek, this.label, this.locale);

  final String kode;
  final String kodePendek;
  final String label;
  final Locale locale;
}

Bahasa _aktif = Bahasa.indonesia;

Bahasa get bahasaAktif => _aktif;

/// Ganti bahasa aktif — dipanggil saat aplikasi mulai & dari Pengaturan.
void pakaiBahasa(Bahasa b) => _aktif = b;

Bahasa bahasaDariKode(String? kode) {
  if (kode == null) return Bahasa.indonesia;
  final k = kode.trim().toLowerCase();
  for (final b in Bahasa.values) {
    if (b.kode == k || b.kodePendek.toLowerCase() == k) return b;
  }
  return Bahasa.indonesia;
}

/// Kamus: kunci → [Indonesia, Melayu, Inggris].
///
/// Hanya kunci yang SUDAH ada di sini yang diterjemahkan. Kunci tak dikenal
/// dikembalikan apa adanya (tidak pernah menampilkan kunci mentah ke pengguna
/// karena pemanggil memakai bentuk `tr('kunci', ...)` dengan kunci yang ada).
const Map<String, List<String>> _kamus = {
  // ── kerangka aplikasi ────────────────────────────────────────────────
  'tab.hariIni': ['Hari Ini', 'Hari Ini', 'Today'],
  'tab.uang': ['Uang', 'Wang', 'Money'],
  'tab.kerja': ['Kerja', 'Kerja', 'Work'],
  'tab.ibadah': ['Ibadah', 'Ibadah', 'Worship'],
  'tab.lainnya': ['Lainnya', 'Lain-lain', 'More'],
  'umum.tagihan': ['Tagihan', 'Bil', 'Bills'],
  'umum.simpan': ['Simpan', 'Simpan', 'Save'],
  'umum.batal': ['Batal', 'Batal', 'Cancel'],
  'umum.hapus': ['Hapus', 'Hapus', 'Delete'],
  'umum.tutup': ['Tutup', 'Tutup', 'Close'],
  'umum.tambah': ['Tambah', 'Tambah', 'Add'],
  'umum.ubah': ['Ubah', 'Ubah', 'Edit'],
  'umum.belumAda': ['Belum ada data.', 'Belum ada data.', 'No data yet.'],
  'umum.belumBisa': ['Belum bisa dihitung', 'Belum boleh dikira', 'Not computable yet'],
  // Batch 11 — FR-47/48/54/55/149.
  'dana.judul': ['Dana persiapan', 'Dana persiapan', 'Sinking funds'],
  'dana.tambah': ['Dana baru', 'Dana baharu', 'New fund'],
  'dana.ubah': ['Ubah dana', 'Ubah dana', 'Edit fund'],
  'dana.setor': ['Setor', 'Setor', 'Deposit'],
  'obat.judul': [
    'Pengingat obat & suplemen',
    'Peringatan ubat & suplemen',
    'Medicine & supplement reminders'
  ],
  'obat.tambah': ['Jadwal baru', 'Jadual baharu', 'New schedule'],
  'obat.izin': [
    'Izinkan pengingat obat',
    'Benarkan peringatan ubat',
    'Allow medicine reminders'
  ],
  'obat.minum': ['Sudah minum', 'Sudah makan ubat', 'Taken'],
  'obat.terlewat': ['Terlewat', 'Terlepas', 'Missed'],
  'patungan.judul': ['Patungan', 'Patungan', 'Split bill'],
  'patungan.tambah': ['Grup baru', 'Kumpulan baharu', 'New group'],
  'patungan.anggota': ['Anggota', 'Anggota', 'Members'],
  'patungan.belanja': ['Belanja', 'Belanja', 'Expenses'],
  'patungan.hasil': [
    'Siapa bayar ke siapa',
    'Siapa bayar kepada siapa',
    'Who pays whom'
  ],
  'delegasi.judul': [
    'Delegasi pengingat',
    'Delegasi peringatan',
    'Reminder delegation'
  ],
  'delegasi.tambah': ['Pengingat baru', 'Peringatan baharu', 'New reminder'],
  'delegasi.kirim': ['Kirim pengingat', 'Hantar peringatan', 'Send reminder'],
  'copilot.judul': ['AI Copilot', 'AI Copilot', 'AI Copilot'],
  'copilot.izin': [
    'Izinkan AI Copilot membaca data saya',
    'Benarkan AI Copilot membaca data saya',
    'Allow AI Copilot to read my data'
  ],
  'copilot.tanya': ['Tanya', 'Tanya', 'Ask'],
  'copilot.dataDikirim': [
    'Data yang akan dikirim',
    'Data yang akan dihantar',
    'Data to be sent'
  ],

  'umum.dasarData': ['Dasar data', 'Asas data', 'Data basis'],
  'umum.wajibDiisi': ['Wajib diisi.', 'Wajib diisi.', 'Required.'],
  'umum.selesai': ['Selesai', 'Selesai', 'Done'],
  'umum.laporan': ['Laporan', 'Laporan', 'Report'],
  // ── pengaturan ───────────────────────────────────────────────────────
  'pengaturan.judul': ['Pengaturan', 'Tetapan', 'Settings'],
  'pengaturan.bahasa': ['Bahasa', 'Bahasa', 'Language'],
  'pengaturan.mataUang': ['Mata uang', 'Mata wang', 'Currency'],
  'pengaturan.kurs': ['Kurs & sumbernya', 'Kadar tukaran & sumbernya', 'Rates & source'],
  'pengaturan.tema': ['Tema', 'Tema', 'Theme'],
  'pengaturan.izinPengingatRumah':
      ['Izinkan pengingat rumah tangga', 'Benarkan peringatan rumah', 'Allow household reminders'],
  // ── perjalanan (FR-134/135) ──────────────────────────────────────────
  'perjalanan.judul': ['Perjalanan', 'Perjalanan', 'Trips'],
  'perjalanan.baru': ['Perjalanan baru', 'Perjalanan baharu', 'New trip'],
  'perjalanan.tujuan': ['Tujuan', 'Destinasi', 'Destination'],
  'perjalanan.berangkat': ['Berangkat', 'Bertolak', 'Departure'],
  'perjalanan.pulang': ['Pulang', 'Pulang', 'Return'],
  'perjalanan.anggaran': ['Anggaran', 'Bajet', 'Budget'],
  'perjalanan.agenda': ['Agenda', 'Agenda', 'Itinerary'],
  'perjalanan.tiket': ['Tiket', 'Tiket', 'Tickets'],
  'perjalanan.hotel': ['Hotel', 'Hotel', 'Hotel'],
  'perjalanan.bawaan': ['Daftar bawaan', 'Senarai bawaan', 'Packing list'],
  'perjalanan.dokumen': ['Dokumen', 'Dokumen', 'Documents'],
  'perjalanan.jurnal': ['Jurnal perjalanan', 'Jurnal perjalanan', 'Trip journal'],
  'perjalanan.pengeluaran': ['Pengeluaran', 'Perbelanjaan', 'Expense'],
  'perjalanan.penilaian': ['Penilaian', 'Penilaian', 'Rating'],
  'perjalanan.tempat': ['Tempat', 'Tempat', 'Place'],
  'perjalanan.cerita': ['Kenangan', 'Kenangan', 'Memory'],
  'perjalanan.masukKeuangan':
      ['Tercatat di laporan keuangan', 'Tercatat dalam laporan kewangan', 'Recorded in finance report'],
  // ── rumah tangga (FR-133) ────────────────────────────────────────────
  'rumah.judul': ['Tanggung jawab rumah', 'Tanggungjawab rumah', 'Household duties'],
  'rumah.siapaBayarApa': ['Siapa bayar apa', 'Siapa bayar apa', 'Who pays what'],
  'rumah.ingatkan': ['Ingatkan', 'Ingatkan', 'Remind'],
  'rumah.pengingatHalus':
      ['Pengingat halus (satu ketukan)', 'Peringatan halus (satu ketuk)', 'Gentle reminder (one tap)'],
  'rumah.lunas': ['Lunas', 'Lunas', 'Paid'],
  'rumah.catatanPelunasan':
      ['Catatan pelunasan', 'Catatan pelunasan', 'Payment note'],
  'rumah.riwayat': ['Riwayat pelunasan', 'Riwayat pelunasan', 'Payment history'],
  // ── kiblat (FR-98) ───────────────────────────────────────────────────
  'kiblat.judul': ['Arah kiblat', 'Arah kiblat', 'Qibla direction'],
  'kiblat.masjid': ['Masjid terdekat', 'Masjid terdekat', 'Nearby mosques'],
  'kiblat.kalibrasi': ['Kalibrasi kompas', 'Kalibrasi kompas', 'Compass calibration'],
  'kiblat.tanpaSensor':
      ['Tanpa sensor kompas', 'Tanpa sensor kompas', 'Without compass sensor'],
  // ── kurs (FR-152) ────────────────────────────────────────────────────
  'kurs.judul': ['Kurs mata uang', 'Kadar mata wang', 'Currency rates'],
  'kurs.sumber': ['Sumber', 'Sumber', 'Source'],
  'kurs.diperbarui': ['Diperbarui', 'Dikemas kini', 'Updated'],
  'kurs.manual': ['Isi kurs manual', 'Isi kadar manual', 'Enter rate manually'],
  'kurs.ambil': ['Ambil kurs terbaru', 'Dapatkan kadar terkini', 'Fetch latest rate'],

  // ── fase bahasa 1: teks inti (kunci = kalimat Indonesia apa adanya) ──
  'Belum ada data': ['Belum ada data', 'Belum ada data', 'No data yet'],
  'Batal': ['Batal', 'Batal', 'Cancel'],
  'Hapus': ['Hapus', 'Hapus', 'Delete'],
  'Catat': ['Catat', 'Catat', 'Record'],
  'Lainnya': ['Lainnya', 'Lain-lain', 'More'],
  'Kategori': ['Kategori', 'Kategori', 'Category'],
  'Kategori *': ['Kategori *', 'Kategori *', 'Category *'],
  'Transaksi': ['Transaksi', 'Transaksi', 'Transaction'],
  'Pemasukan': ['Pemasukan', 'Pemasukan', 'Income'],
  'Pengeluaran': ['Pengeluaran', 'Perbelanjaan', 'Expense'],
  'Terlambat': ['Terlambat', 'Lewat', 'Overdue'],
  'Lihat semua': ['Lihat semua', 'Lihat semua', 'See all'],
  'Semua bulan': ['Semua bulan', 'Semua bulan', 'All months'],
  'Semua kategori': ['Semua kategori', 'Semua kategori', 'All categories'],
  'Tanpa kategori': ['Tanpa kategori', 'Tanpa kategori', 'Uncategorised'],
  'Pilih kategori': ['Pilih kategori', 'Pilih kategori', 'Choose category'],
  'Kategori tidak ditemukan': ['Kategori tidak ditemukan', 'Kategori tidak ditemui', 'No category found'],
  'Ringkasan pagi': ['Ringkasan pagi', 'Ringkasan pagi', 'Morning summary'],
  'Terdekat 30 hari': ['Terdekat 30 hari', 'Terdekat 30 hari', 'Next 30 days'],
  'Uang tersisa bulan ini': ['Uang tersisa bulan ini', 'Wang berbaki bulan ini', 'Left this month'],
  'Uang bulan ini kurang': ['Uang bulan ini kurang', 'Wang bulan ini kurang', 'Short this month'],
  'Arus Kas': ['Arus Kas', 'Aliran Tunai', 'Cash Flow'],
  'Bulan sebelumnya': ['Bulan sebelumnya', 'Bulan sebelumnya', 'Previous month'],
  'Bulan berikutnya': ['Bulan berikutnya', 'Bulan seterusnya', 'Next month'],
  'Tanggal *': ['Tanggal *', 'Tarikh *', 'Date *'],
  'Nominal (Rp) *': ['Nominal (Rp) *', 'Jumlah (Rp) *', 'Amount (Rp) *'],
  'Catatan (opsional)': ['Catatan (opsional)', 'Catatan (pilihan)', 'Note (optional)'],
  'Contoh: makan siang bersama keluarga': ['Contoh: makan siang bersama keluarga', 'Contoh: makan tengah hari bersama keluarga', 'e.g. lunch with family'],
  '150000 atau 150rb': ['150000 atau 150rb', '150000 atau 150rb', '150000 or 150k'],
  'Tambah Transaksi': ['Tambah Transaksi', 'Tambah Transaksi', 'Add transaction'],
  'Ubah Transaksi': ['Ubah Transaksi', 'Ubah Transaksi', 'Edit transaction'],
  'Tambah tagihan': ['Tambah tagihan', 'Tambah bil', 'Add bill'],
  'Tandai sudah dibayar': ['Tandai sudah dibayar', 'Tanda sudah dibayar', 'Mark as paid'],
  'Ditandai sudah dibayar': ['Ditandai sudah dibayar', 'Ditanda sudah dibayar', 'Marked as paid'],
  'Batalkan': ['Batalkan', 'Batalkan', 'Undo'],
  'Batalkan status lunas': ['Batalkan status lunas', 'Batalkan status lunas', 'Mark as unpaid'],
  'Duplikat tagihan': ['Duplikat tagihan', 'Pendua bil', 'Duplicate bill'],
  'Ubah salinan': ['Ubah salinan', 'Ubah salinan', 'Edit copy'],
  'Isi dari template (contoh)': ['Isi dari template (contoh)', 'Isi daripada templat (contoh)', 'Fill from template (example)'],
  'Status lunas dibatalkan.': ['Status lunas dibatalkan.', 'Status lunas dibatalkan.', 'Paid status removed.'],
  'Belum ada tagihan tercatat.': ['Belum ada tagihan tercatat.', 'Belum ada bil direkodkan.', 'No bills recorded yet.'],
  'Tidak ada tagihan di filter ini.': ['Tidak ada tagihan di filter ini.', 'Tiada bil dalam penapis ini.', 'No bills in this filter.'],
  'Cari nama tagihan atau catatan': ['Cari nama tagihan atau catatan', 'Cari nama bil atau catatan', 'Search bill name or note'],
  'Belum ada transaksi di bulan ini.': ['Belum ada transaksi di bulan ini.', 'Belum ada transaksi bulan ini.', 'No transactions this month.'],
  'Angka dihitung dari transaksi bulan ini saja.': ['Angka dihitung dari transaksi bulan ini saja.', 'Angka dikira daripada transaksi bulan ini sahaja.', 'Figures computed from this month\'s transactions only.'],
  'Hapus transaksi ini?': ['Hapus transaksi ini?', 'Hapus transaksi ini?', 'Delete this transaction?'],
  'Transaksi dihapus.': ['Transaksi dihapus.', 'Transaksi dihapus.', 'Transaction deleted.'],
  'Transaksi tidak ditemukan.': ['Transaksi tidak ditemukan.', 'Transaksi tidak ditemui.', 'Transaction not found.'],
  'Penundaan belum bisa disimpan sekarang.': ['Penundaan belum bisa disimpan sekarang.', 'Penangguhan belum boleh disimpan sekarang.', 'Snooze can\'t be saved yet.'],
  'Modul ini menyusul.': ['Modul ini menyusul.', 'Modul ini akan datang.', 'This module is coming soon.'],
  'Membaca catatan sholat…': ['Membaca catatan sholat…', 'Membaca catatan solat…', 'Reading prayer log…'],
  'Tekan tombol "Transaksi" untuk mencatat pemasukan atau pengeluaran.': ['Tekan tombol "Transaksi" untuk mencatat pemasukan atau pengeluaran.', 'Tekan butang "Transaksi" untuk merekod pemasukan atau perbelanjaan.', 'Tap "Transaction" to record income or expense.'],

  // ── fase bahasa 2: Pengaturan, Kalender, Kesehatan, kartu hari berat ──
  'Angka terakhir': ['Angka terakhir', 'Angka terakhir', 'Latest reading'],
  'Buka pencatat': ['Buka pencatat', 'Buka pencatat', 'Open log'],
  'Cadangan & pemulihan': ['Cadangan & pemulihan', 'Sandaran & pemulihan', 'Backup & restore'],
  'Contoh: 8000000 atau 8jt': ['Contoh: 8000000 atau 8jt', 'Contoh: 8000000 atau 8jt', 'e.g. 8000000 or 8m'],
  'Hapus semua': ['Hapus semua', 'Hapus semua', 'Delete all'],
  'Hapus semua data tagihan': ['Hapus semua data tagihan', 'Hapus semua data bil', 'Delete all bill data'],
  'Hapus semua data?': ['Hapus semua data?', 'Hapus semua data?', 'Delete all data?'],
  'Hari ini': ['Hari ini', 'Hari ini', 'Today'],
  'Ikon & widget layar utama': ['Ikon & widget layar utama', 'Ikon & widget skrin utama', 'Home screen icons & widgets'],
  'Isi contoh data (7 template)': ['Isi contoh data (7 template)', 'Isi contoh data (7 templat)', 'Fill sample data (7 templates)'],
  'Jadwal sholat': ['Jadwal sholat', 'Jadual solat', 'Prayer times'],
  'Kalender Hijriah': ['Kalender Hijriah', 'Kalendar Hijrah', 'Hijri calendar'],
  'Kesehatan': ['Kesehatan', 'Kesihatan', 'Health'],
  'Kunci aplikasi': ['Kunci aplikasi', 'Kunci aplikasi', 'App lock'],
  'Masukkan angka yang valid, contoh 8000000': ['Masukkan angka yang valid, contoh 8000000', 'Masukkan angka yang sah, contoh 8000000', 'Enter a valid number, e.g. 8000000'],
  'Mata uang': ['Mata uang', 'Mata wang', 'Currency'],
  'Menghitung pengingat…': ['Menghitung pengingat…', 'Mengira peringatan…', 'Scheduling reminders…'],
  'Nama': ['Nama', 'Nama', 'Name'],
  'Nama panggilan': ['Nama panggilan', 'Nama panggilan', 'Nickname'],
  'Nama panggilan: ': ['Nama panggilan: ', 'Nama panggilan: ', 'Nickname: '],
  'Pemasukan (Rp)': ['Pemasukan (Rp)', 'Pemasukan (Rp)', 'Income (Rp)'],
  'Pemasukan tersimpan.': ['Pemasukan tersimpan.', 'Pemasukan disimpan.', 'Income saved.'],
  'Pengingat & izin': ['Pengingat & izin', 'Peringatan & kebenaran', 'Reminders & permissions'],
  'Pengingat berjalan di perangkat (tanpa internet).': ['Pengingat berjalan di perangkat (tanpa internet).', 'Peringatan berjalan pada peranti (tanpa internet).', 'Reminders run on the device (no internet).'],
  'Profil (pribadi / keluarga / usaha)': ['Profil (pribadi / keluarga / usaha)', 'Profil (peribadi / keluarga / perniagaan)', 'Profile (personal / family / business)'],
  'Segarkan': ['Segarkan', 'Segar semula', 'Refresh'],
  'Semua data dihapus.': ['Semua data dihapus.', 'Semua data dihapuskan.', 'All data deleted.'],
  'Simpan': ['Simpan', 'Simpan', 'Save'],
  'Simpan pemasukan': ['Simpan pemasukan', 'Simpan pemasukan', 'Save income'],
  'Tunda': ['Tunda', 'Tunda', 'Snooze'],
  'Zona waktu & format: Indonesia (id-ID), Rupiah': ['Zona waktu & format: Indonesia (id-ID), Rupiah', 'Zon waktu & format: Indonesia (id-ID), Rupiah', 'Time zone & format: Indonesia (id-ID), Rupiah'],
};

/// Terjemahkan [kunci] ke bahasa aktif. [nilai] mengisi `{nama}` di dalam teks.
String tr(String kunci, [Map<String, String>? nilai]) {
  final baris = _kamus[kunci];
  var teks = baris == null
      ? kunci
      : baris[bahasaAktif.index].isEmpty
          ? baris[0]
          : baris[bahasaAktif.index];
  if (nilai != null) {
    for (final e in nilai.entries) {
      teks = teks.replaceAll('{${e.key}}', e.value);
    }
  }
  return teks;
}

/// Jumlah kunci yang sudah ada (dipakai uji & laporan cakupan).
int get jumlahKunciKamus => _kamus.length;

/// Kunci yang dipakai aplikasi — dijaga uji supaya tidak ada kunci kosong.
List<String> get semuaKunciKamus => _kamus.keys.toList()..sort();
