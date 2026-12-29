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

  // ── fase bahasa 3: Kalender, Kekayaan, Langganan, Dokumen, Rumah tangga, Lab ──
  'Aksi lain': ['Aksi lain', 'Tindakan lain', 'Other actions'],
  'Aktif': ['Aktif', 'Aktif', 'Active'],
  'Alasan perbaikan': ['Alasan perbaikan', 'Sebab pembetulan', 'Correction reason'],
  'Angka hasil': ['Angka hasil', 'Angka keputusan', 'Result value'],
  'Arsipkan': ['Arsipkan', 'Arkibkan', 'Archive'],
  'Aset': ['Aset', 'Aset', 'Assets'],
  'Bagian anggota belum diisi.': ['Bagian anggota belum diisi.', 'Bahagian anggota belum diisi.', 'Member shares not filled in yet.'],
  'Bagikan': ['Bagikan', 'Kongsi', 'Share'],
  'Bagikan tersamar': ['Bagikan tersamar', 'Kongsi bertopeng', 'Share masked'],
  'Belum ada lampiran tersimpan.': ['Belum ada lampiran tersimpan.', 'Belum ada lampiran disimpan.', 'No attachments saved yet.'],
  'Belum ada rumah tangga.': ['Belum ada rumah tangga.', 'Belum ada rumah tangga.', 'No household yet.'],
  'Belum bisa dihitung': ['Belum bisa dihitung', 'Belum boleh dikira', 'Not computable yet'],
  'Berhenti': ['Berhenti', 'Henti', 'Stop'],
  'Berkas terenkripsi ini akan dihapus dari HP ini.': ['Berkas terenkripsi ini akan dihapus dari HP ini.', 'Fail tersulit ini akan dipadam dari peranti ini.', 'This encrypted file will be deleted from this phone.'],
  'Berlaku sampai': ['Berlaku sampai', 'Sah hingga', 'Valid until'],
  'Buat satu dulu, lalu isi anggota dan tagihan bersamanya.': ['Buat satu dulu, lalu isi anggota dan tagihan bersamanya.', 'Buat satu dahulu, kemudian isi anggota dan bil bersamanya.', 'Create one first, then fill in members and shared bills.'],
  'Buka kunci & simpan': ['Buka kunci & simpan', 'Buka kunci & simpan', 'Unlock & save'],
  'Buka sementara': ['Buka sementara', 'Buka sementara', 'Open temporarily'],
  'Catat bayar penuh': ['Catat bayar penuh', 'Catat bayar penuh', 'Record full payment'],
  'Daftar dokumen': ['Daftar dokumen', 'Senarai dokumen', 'Document list'],
  'Daftar ini mungkin belum yang terbaru.': ['Daftar ini mungkin belum yang terbaru.', 'Senarai ini mungkin belum yang terkini.', 'This list may not be the latest.'],
  'Di arsip': ['Di arsip', 'Dalam arkib', 'Archived'],
  'Dibagi rata ke:': ['Dibagi rata ke:', 'Dibahagi sama rata kepada:', 'Split equally to:'],
  'Dokumen': ['Dokumen', 'Dokumen', 'Documents'],
  'Dokumen arsip tidak dibuatkan pengingat.': ['Dokumen arsip tidak dibuatkan pengingat.', 'Dokumen arkib tidak dijadualkan peringatan.', 'Archived documents get no reminders.'],
  'Dokumen penting': ['Dokumen penting', 'Dokumen penting', 'Important documents'],
  'Hapus dokumen?': ['Hapus dokumen?', 'Hapus dokumen?', 'Delete document?'],
  'Hapus lampiran': ['Hapus lampiran', 'Hapus lampiran', 'Delete attachment'],
  'Hapus lampiran?': ['Hapus lampiran?', 'Hapus lampiran?', 'Delete attachment?'],
  'Hapus rumah tangga': ['Hapus rumah tangga', 'Hapus rumah tangga', 'Delete household'],
  'Hasil Laboratorium': ['Hasil Laboratorium', 'Keputusan Makmal', 'Lab results'],
  'Isi nilai bulan ini': ['Isi nilai bulan ini', 'Isi nilai bulan ini', 'Fill this month\'s value'],
  'Isi tanggal berakhir yang baru (boleh dikosongkan).': ['Isi tanggal berakhir yang baru (boleh dikosongkan).', 'Isi tarikh tamat yang baharu (boleh dikosongkan).', 'Enter the new expiry date (optional).'],
  'Jangan ubah': ['Jangan ubah', 'Jangan ubah', 'Don\'t change'],
  'Jatuh tempo': ['Jatuh tempo', 'Tarikh akhir', 'Due date'],
  'Judul': ['Judul', 'Tajuk', 'Title'],
  'Judul tagihan masih kosong.': ['Judul tagihan masih kosong.', 'Tajuk bil masih kosong.', 'Bill title is still empty.'],
  'Kalau bukan angka (mis. negatif)': ['Kalau bukan angka (mis. negatif)', 'Kalau bukan angka (mis. negatif)', 'If not a number (e.g. negative)'],
  'Kekayaan Bersih': ['Kekayaan Bersih', 'Kekayaan Bersih', 'Net worth'],
  'Kembalikan': ['Kembalikan', 'Pulihkan', 'Restore'],
  'Kembalikan ke daftar': ['Kembalikan ke daftar', 'Pulangkan ke senarai', 'Back to list'],
  'Kewajiban': ['Kewajiban', 'Kewajiban', 'Liabilities'],
  'Laboratorium (boleh dikosongkan)': ['Laboratorium (boleh dikosongkan)', 'Makmal (boleh dikosongkan)', 'Laboratory (optional)'],
  'Lampiran': ['Lampiran', 'Lampiran', 'Attachment'],
  'Lampirkan berkas': ['Lampirkan berkas', 'Lampirkan fail', 'Attach file'],
  'Langganan': ['Langganan', 'Langganan', 'Subscriptions'],
  'Lihat tren analit ini': ['Lihat tren analit ini', 'Lihat trend analit ini', 'View this analyte\'s trend'],
  'Masa berlaku dekat ini': ['Masa berlaku dekat ini', 'Tempoh sah hampir tamat', 'Expiring soon'],
  'Memuat data kekayaan…': ['Memuat data kekayaan…', 'Memuatkan data kekayaan…', 'Loading net worth data…'],
  'Mode Rumah Tangga': ['Mode Rumah Tangga', 'Mod Rumah Tangga', 'Household mode'],
  'Nama panel (mis. Darah Lengkap)': ['Nama panel (mis. Darah Lengkap)', 'Nama panel (mis. Darah Lengkap)', 'Panel name (e.g. Full blood count)'],
  'Nama rumah tangga': ['Nama rumah tangga', 'Nama rumah tangga', 'Household name'],
  'Nilai (Rp)': ['Nilai (Rp)', 'Nilai (Rp)', 'Value (Rp)'],
  'Panel hasil lab': ['Panel hasil lab', 'Panel keputusan makmal', 'Lab result panel'],
  'Pause': ['Pause', 'Jeda', 'Pause'],
  'Pengingat dimatikan': ['Pengingat dimatikan', 'Peringatan dimatikan', 'Reminder turned off'],
  'Perjalanan nilai': ['Perjalanan nilai', 'Perjalanan nilai', 'Value history'],
  'Perlu diperiksa': ['Perlu diperiksa', 'Perlu diperiksa', 'Needs review'],
  'Perpanjangan otomatis: mati': ['Perpanjangan otomatis: mati', 'Pembaharuan automatik: mati', 'Auto-renew: off'],
  'Pilih tanggal sendiri': ['Pilih tanggal sendiri', 'Pilih tarikh sendiri', 'Pick a date yourself'],
  'Rujukan atas (dari lab)': ['Rujukan atas (dari lab)', 'Rujukan atas (dari makmal)', 'Upper reference (from lab)'],
  'Rujukan bawah (dari lab)': ['Rujukan bawah (dari lab)', 'Rujukan bawah (dari makmal)', 'Lower reference (from lab)'],
  'Rumah baru': ['Rumah baru', 'Rumah baharu', 'New household'],
  'Rumah tangga & tagihan bersama': ['Rumah tangga & tagihan bersama', 'Rumah tangga & bil bersama', 'Household & shared bills'],
  'Rumah tangga baru': ['Rumah tangga baru', 'Rumah tangga baharu', 'New household'],
  'Salin daftar': ['Salin daftar', 'Salin senarai', 'Copy list'],
  'Salin nomor': ['Salin nomor', 'Salin nombor', 'Copy number'],
  'Satuan (g/dL)': ['Satuan (g/dL)', 'Unit (g/dL)', 'Unit (g/dL)'],
  'Semua': ['Semua', 'Semua', 'All'],
  'Semua dokumen': ['Semua dokumen', 'Semua dokumen', 'All documents'],
  'Sertakan berkas asli': ['Sertakan berkas asli', 'Sertakan fail asal', 'Include original file'],
  'Sesuaikan': ['Sesuaikan', 'Sesuaikan', 'Adjust'],
  'Sesuaikan nominal langganan?': ['Sesuaikan nominal langganan?', 'Sesuaikan jumlah langganan?', 'Adjust subscription amount?'],
  'Siapa bayar apa': ['Siapa bayar apa', 'Siapa bayar apa', 'Who pays what'],
  'Siapkan pengingat': ['Siapkan pengingat', 'Sediakan peringatan', 'Set up reminder'],
  'Simpan analit': ['Simpan analit', 'Simpan analit', 'Save analyte'],
  'Simpan panel': ['Simpan panel', 'Simpan panel', 'Save panel'],
  'Sudah diperpanjang': ['Sudah diperpanjang', 'Sudah diperbaharui', 'Extended'],
  'Tagihan bersama': ['Tagihan bersama', 'Bil bersama', 'Shared bills'],
  'Tagihan bersama dan bagian anggotanya ikut terhapus.': ['Tagihan bersama dan bagian anggotanya ikut terhapus.', 'Bil bersama dan bahagian anggotanya turut dihapuskan.', 'Shared bills and member shares are deleted too.'],
  'Tagihan ini belum punya penanda simpan.': ['Tagihan ini belum punya penanda simpan.', 'Bil ini belum ada penanda simpan.', 'This bill has no save marker yet.'],
  'Tambah analit': ['Tambah analit', 'Tambah analit', 'Add analyte'],
  'Tambah aset': ['Tambah aset', 'Tambah aset', 'Add asset'],
  'Tambah kewajiban': ['Tambah kewajiban', 'Tambah kewajiban', 'Add liability'],
  'Tambah panel': ['Tambah panel', 'Tambah panel', 'Add panel'],
  'Tambah tagihan bersama': ['Tambah tagihan bersama', 'Tambah bil bersama', 'Add shared bill'],
  'Tampilkan arsip': ['Tampilkan arsip', 'Tunjukkan arkib', 'Show archive'],
  'Tandai': ['Tandai', 'Tanda', 'Mark'],
  'Tautkan ke tagihan mana?': ['Tautkan ke tagihan mana?', 'Pautkan ke bil mana?', 'Link to which bill?'],
  'Tidak bisa memuat daftar langganan saat ini.': ['Tidak bisa memuat daftar langganan saat ini.', 'Tidak boleh memuatkan senarai langganan sekarang.', 'Can\'t load the subscription list right now.'],
  'Tidak ikut dihitung pada nilai bersih.': ['Tidak ikut dihitung pada nilai bersih.', 'Tidak dikira dalam nilai bersih.', 'Not counted in net worth.'],
  'Total (mis. 250000)': ['Total (mis. 250000)', 'Jumlah (mis. 250000)', 'Total (e.g. 250000)'],
  'Total langganan per bulan': ['Total langganan per bulan', 'Jumlah langganan sebulan', 'Total subscriptions per month'],
  'Total tagihan belum benar.': ['Total tagihan belum benar.', 'Jumlah bil belum betul.', 'Bill total is not correct yet.'],
  'Yang dibagikan (nomor sudah disamarkan):': ['Yang dibagikan (nomor sudah disamarkan):', 'Yang dikongsi (nombor telah disamarkan):', 'Shared (number masked):'],

  // ── fase bahasa 4a: Ibadah & Kesehatan ──
  '0 = tanpa jadwal': ['0 = tanpa jadwal', '0 = tanpa jadual', '0 = no schedule'],
  '30 hari': ['30 hari', '30 hari', '30 days'],
  '7 hari': ['7 hari', '7 hari', '7 days'],
  'Acuan Hijriah': ['Acuan Hijriah', 'Rujukan Hijrah', 'Hijri reference'],
  'Acuan perhitungan': ['Acuan perhitungan', 'Rujukan pengiraan', 'Calculation reference'],
  'Aktivitas': ['Aktivitas', 'Aktiviti', 'Activity'],
  'Ambang peringatan': ['Ambang peringatan', 'Ambang peringatan', 'Alert threshold'],
  'Anak yang diukur': ['Anak yang diukur', 'Anak yang diukur', 'Child measured'],
  'Angka baru': ['Angka baru', 'Angka baharu', 'New reading'],
  'Apa yang dimakan': ['Apa yang dimakan', 'Apa yang dimakan', 'What was eaten'],
  'Ashar madzhab Hanafi': ['Ashar madzhab Hanafi', 'Asar mazhab Hanafi', 'Asr (Hanafi)'],
  'Asisten perhitungan zakat maal': ['Asisten perhitungan zakat maal', 'Pembantu pengiraan zakat mal', 'Zakat maal calculator'],
  'Atur ambang batas': ['Atur ambang batas', 'Tetapkan ambang had', 'Set threshold'],
  'Atur kota & cara perhitungan': ['Atur kota & cara perhitungan', 'Tetapkan bandar & cara pengiraan', 'Set city & calculation method'],
  'Bagian (opsional)': ['Bagian (opsional)', 'Bahagian (pilihan)', 'Share (optional)'],
  'Batalkan catatan terakhir': ['Batalkan catatan terakhir', 'Batalkan catatan terakhir', 'Undo last entry'],
  'Bawaan mati — nyalakan bila Anda mau.': ['Bawaan mati — nyalakan bila Anda mau.', 'Bawaan mati — hidupkan jika anda mahu.', 'Off by default — turn on if you want.'],
  'Belum ada catatan': ['Belum ada catatan', 'Belum ada catatan', 'No entries yet'],
  'Belum ada catatan angka kesehatan.': ['Belum ada catatan angka kesehatan.', 'Belum ada catatan angka kesihatan.', 'No health readings yet.'],
  'Belum ada catatan pada rentang ini': ['Belum ada catatan pada rentang ini', 'Belum ada catatan dalam julat ini', 'No entries in this range'],
  'Belum ada catatan tidur': ['Belum ada catatan tidur', 'Belum ada catatan tidur', 'No sleep entries yet'],
  'Belum ada catatan ukuran tubuh.': ['Belum ada catatan ukuran tubuh.', 'Belum ada catatan ukuran badan.', 'No body measurements yet.'],
  'Belum ada catatan zakat/sedekah.': ['Belum ada catatan zakat/sedekah.', 'Belum ada catatan zakat/sedekah.', 'No zakat/charity entries yet.'],
  'Belum ada catatan.': ['Belum ada catatan.', 'Belum ada catatan.', 'No entries yet.'],
  'Belum ada data hari besar pada bulan ini': ['Belum ada data hari besar pada bulan ini', 'Belum ada data hari besar bulan ini', 'No major dates this month'],
  'Belum ada gejala yang dicatat.': ['Belum ada gejala yang dicatat.', 'Belum ada gejala direkodkan.', 'No symptoms recorded.'],
  'Belum ada hafalan yang tercatat.': ['Belum ada hafalan yang tercatat.', 'Belum ada hafalan direkodkan.', 'No memorisation recorded.'],
  'Belum ada janji tercatat.': ['Belum ada janji tercatat.', 'Belum ada janji direkodkan.', 'No appointments recorded.'],
  'Belum ada pengukuran untuk anak ini.': ['Belum ada pengukuran untuk anak ini.', 'Belum ada pengukuran untuk anak ini.', 'No measurements for this child.'],
  'Belum ada rencana': ['Belum ada rencana', 'Belum ada rancangan', 'No plans yet'],
  'Belum ada yang perlu diperhatikan': ['Belum ada yang perlu diperhatikan', 'Belum ada yang perlu diberi perhatian', 'Nothing needs attention'],
  'Belum tercatat': ['Belum tercatat', 'Belum direkodkan', 'Not recorded yet'],
  'Berat & ukuran tubuh': ['Berat & ukuran tubuh', 'Berat & ukuran badan', 'Weight & body measurements'],
  'Berat (kg)': ['Berat (kg)', 'Berat (kg)', 'Weight (kg)'],
  'Berikutnya': ['Berikutnya', 'Seterusnya', 'Next'],
  'Bila dimatikan: madzhab Syafii (lazim di Indonesia)': ['Bila dimatikan: madzhab Syafii (lazim di Indonesia)', 'Jika dimatikan: mazhab Syafie (lazim di Indonesia)', 'When off: Shafi\'i (common in Indonesia)'],
  'Brankas catatan medis': ['Brankas catatan medis', 'Peti catatan perubatan', 'Medical records vault'],
  'Buat PDF 1 halaman & bagikan': ['Buat PDF 1 halaman & bagikan', 'Buat PDF 1 halaman & kongsi', 'Make a 1-page PDF & share'],
  'Buka (didekripsi sementara)': ['Buka (didekripsi sementara)', 'Buka (dinyahsulit sementara)', 'Open (temporarily decrypted)'],
  'Buka kartu darurat': ['Buka kartu darurat', 'Buka kad kecemasan', 'Open emergency card'],
  'Bukan diagnosis': ['Bukan diagnosis', 'Bukan diagnosis', 'Not a diagnosis'],
  'Cari kata (mis. kolesterol, dokter, lab)': ['Cari kata (mis. kolesterol, dokter, lab)', 'Cari perkataan (mis. kolesterol, doktor, makmal)', 'Search keywords (e.g. cholesterol, doctor, lab)'],
  'Cari kota atau provinsi': ['Cari kota atau provinsi', 'Cari bandar atau wilayah', 'Search city or province'],
  'Cari masjid di sekitar kota ini': ['Cari masjid di sekitar kota ini', 'Cari masjid di sekitar bandar ini', 'Find mosques near this city'],
  'Catat angka baru': ['Catat angka baru', 'Catat angka baharu', 'Record a new reading'],
  'Catat gejala': ['Catat gejala', 'Catat gejala', 'Record symptom'],
  'Catat imunisasi': ['Catat imunisasi', 'Catat imunisasi', 'Record immunisation'],
  'Catat infaq/sedekah/zakat': ['Catat infaq/sedekah/zakat', 'Catat infak/sedekah/zakat', 'Record infaq/charity/zakat'],
  'Catat janji baru': ['Catat janji baru', 'Catat janji baharu', 'New appointment'],
  'Catat pengukuran': ['Catat pengukuran', 'Catat pengukuran', 'Record measurement'],
  'Catat suasana hati': ['Catat suasana hati', 'Catat suasana hati', 'Record mood'],
  'Catatan': ['Catatan', 'Catatan', 'Notes'],
  'Catatan (boleh dikosongkan)': ['Catatan (boleh dikosongkan)', 'Catatan (boleh dikosongkan)', 'Note (optional)'],
  'Catatan (boleh kosong)': ['Catatan (boleh kosong)', 'Catatan (boleh kosong)', 'Note (optional)'],
  'Catatan (mis. kurang tidur, habis makan apa)': ['Catatan (mis. kurang tidur, habis makan apa)', 'Catatan (mis. kurang tidur, selepas makan apa)', 'Note (e.g. lack of sleep, what was eaten)'],
  'Catatan Gejala': ['Catatan Gejala', 'Catatan Gejala', 'Symptom log'],
  'Catatan Quran tersimpan di perangkat Anda': ['Catatan Quran tersimpan di perangkat Anda', 'Catatan Quran disimpan pada peranti anda', 'Quran log stays on your device'],
  'Catatan Ramadan tanpa puasa': ['Catatan Ramadan tanpa puasa', 'Catatan Ramadan tanpa puasa', 'Ramadan days without fasting'],
  'Catatan belum bisa dibaca saat ini': ['Catatan belum bisa dibaca saat ini', 'Catatan belum boleh dibaca sekarang', 'Notes can\'t be read right now'],
  'Catatan belum bisa disimpan saat ini': ['Catatan belum bisa disimpan saat ini', 'Catatan belum boleh disimpan sekarang', 'Notes can\'t be saved right now'],
  'Catatan berstatus puasa': ['Catatan berstatus puasa', 'Catatan berstatus puasa', 'Entry marked as fasting'],
  'Catatan berstatus tidak puasa': ['Catatan berstatus tidak puasa', 'Catatan berstatus tidak puasa', 'Entry marked as not fasting'],
  'Catatan hari ini': ['Catatan hari ini', 'Catatan hari ini', 'Today\'s entry'],
  'Catatan makan': ['Catatan makan', 'Catatan makan', 'Food log'],
  'Catatan medis baru': ['Catatan medis baru', 'Catatan perubatan baharu', 'New medical record'],
  'Catatan singkat': ['Catatan singkat', 'Catatan ringkas', 'Short note'],
  'Catatan tambahan sebelum dicetak (opsional)': ['Catatan tambahan sebelum dicetak (opsional)', 'Catatan tambahan sebelum dicetak (pilihan)', 'Extra note before printing (optional)'],
  'Catatan tersimpan': ['Catatan tersimpan', 'Catatan disimpan', 'Note saved'],
  'Catatan tersimpan di perangkat Anda': ['Catatan tersimpan di perangkat Anda', 'Catatan disimpan pada peranti anda', 'Notes stay on your device'],
  'Contoh: 06:15': ['Contoh: 06:15', 'Contoh: 06:15', 'e.g. 06:15'],
  'Contoh: 08:00': ['Contoh: 08:00', 'Contoh: 08:00', 'e.g. 08:00'],
  'Contoh: 1 tablet, sesuai tulisan di kemasan': ['Contoh: 1 tablet, sesuai tulisan di kemasan', 'Contoh: 1 tablet, seperti tertulis pada pembungkusan', 'e.g. 1 tablet, as written on the pack'],
  'Contoh: 200': ['Contoh: 200', 'Contoh: 200', 'e.g. 200'],
  'Contoh: 22:30': ['Contoh: 22:30', 'Contoh: 22:30', 'e.g. 22:30'],
  'Contoh: 30': ['Contoh: 30', 'Contoh: 30', 'e.g. 30'],
  'Contoh: 5,2': ['Contoh: 5,2', 'Contoh: 5.2', 'e.g. 5.2'],
  'Contoh: jalan': ['Contoh: jalan', 'Contoh: berjalan', 'e.g. walking'],
  'Daftar hafalan': ['Daftar hafalan', 'Senarai hafalan', 'Memorisation list'],
  'Daftar janji': ['Daftar janji', 'Senarai janji', 'Appointment list'],
  'Diastolik': ['Diastolik', 'Diastolik', 'Diastolic'],
  'Dilewati': ['Dilewati', 'Dilangkau', 'Skipped'],
  'Dipakai untuk kartu darurat': ['Dipakai untuk kartu darurat', 'Digunakan untuk kad kecemasan', 'Used for the emergency card'],
  'Ditunda': ['Ditunda', 'Ditangguh', 'Snoozed'],
  'Diulang setiap (hari)': ['Diulang setiap (hari)', 'Diulang setiap (hari)', 'Repeat every (days)'],
  'Dosis ke': ['Dosis ke', 'Dos ke', 'Dose no.'],
  'Dosis sesuai kemasan (teks bebas)': ['Dosis sesuai kemasan (teks bebas)', 'Dos seperti pembungkusan (teks bebas)', 'Dose as on pack (free text)'],
  'Durasi (menit)': ['Durasi (menit)', 'Tempoh (minit)', 'Duration (minutes)'],
  'Dzikir': ['Dzikir', 'Zikir', 'Dhikr'],
  'Emas (gram)': ['Emas (gram)', 'Emas (gram)', 'Gold (grams)'],
  'Energi & jam produktif': ['Energi & jam produktif', 'Tenaga & jam produktif', 'Energy & productive hours'],
  'Energi (boleh dikosongkan)': ['Energi (boleh dikosongkan)', 'Tenaga (boleh dikosongkan)', 'Energy (optional)'],
  'Energi hari itu (1–5)': ['Energi hari itu (1–5)', 'Tenaga hari itu (1–5)', 'Energy that day (1–5)'],
  'Fasilitas (opsional)': ['Fasilitas (opsional)', 'Kemudahan (pilihan)', 'Facilities (optional)'],
  'Fokus hari itu (1–5)': ['Fokus hari itu (1–5)', 'Fokus hari itu (1–5)', 'Focus that day (1–5)'],
  'Gejala apa?': ['Gejala apa?', 'Gejala apa?', 'Which symptom?'],
  'Geser': ['Geser', 'Leret', 'Swipe'],
  'Golongan darah': ['Golongan darah', 'Kumpulan darah', 'Blood type'],
  'Hafalan (hifz)': ['Hafalan (hifz)', 'Hafalan (hifz)', 'Memorisation (hifz)'],
  'Hapus catatan': ['Hapus catatan', 'Hapus catatan', 'Delete entry'],
  'Hapus catatan ini': ['Hapus catatan ini', 'Hapus catatan ini', 'Delete this entry'],
  'Hapus obat': ['Hapus obat', 'Hapus ubat', 'Delete medicine'],
  'Hapus rencana': ['Hapus rencana', 'Hapus rancangan', 'Delete plan'],
  'Harga beras/kg (Rp)': ['Harga beras/kg (Rp)', 'Harga beras/kg (Rp)', 'Rice price/kg (Rp)'],
  'Harga emas per gram (Rp)': ['Harga emas per gram (Rp)', 'Harga emas segram (Rp)', 'Gold price per gram (Rp)'],
  'Hari besar bulan ini': ['Hari besar bulan ini', 'Hari besar bulan ini', 'Major dates this month'],
  'Hari ini 1 Syawal menurut perhitungan': ['Hari ini 1 Syawal menurut perhitungan', 'Hari ini 1 Syawal menurut pengiraan', 'Today is 1 Syawal by calculation'],
  'Hasil / angka penting (opsional)': ['Hasil / angka penting (opsional)', 'Keputusan / angka penting (pilihan)', 'Result / key value (optional)'],
  'Hitung': ['Hitung', 'Kira', 'Calculate'],
  'Hitung ulang': ['Hitung ulang', 'Kira semula', 'Recalculate'],
  'Hitungan belum bisa disimpan saat ini': ['Hitungan belum bisa disimpan saat ini', 'Pengiraan belum boleh disimpan sekarang', 'Calculation can\'t be saved right now'],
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
