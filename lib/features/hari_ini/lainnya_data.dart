/// Data 8 kategori tab Lainnya (panduan desain 27 Des 2026 §7).
///
/// SATU sumber: layar induk (8 kartu) dan layar kategori memakai daftar ini.
/// Semua `Key('buka_...')` dan rute lama DIPERTAHANKAN supaya uji regresi
/// jalur menu tetap sahih.
library;

import 'package:phosphor_glyphs/phosphor_glyphs.dart';

import '../../core/theme/app_tema.dart';
import '../../core/utils/bahasa.dart';

/// Satu baris menu di dalam kategori.
class ButirLainnya {
  const ButirLainnya({
    required this.judul,
    required this.keterangan,
    required this.ikon,
    required this.warna,
    required this.kunci,
    required this.rute,
  });

  final String judul;
  final String keterangan;
  final PhosphorDuotoneIconData ikon;
  final PasanganWarna warna;
  final String kunci;
  final String rute;
}

/// Satu kategori (kartu di layar induk + satu layar daftar).
class KategoriLainnya {
  const KategoriLainnya({
    required this.nama,
    required this.judul,
    required this.kalimat,
    required this.ikon,
    required this.warna,
    required this.butir,
  });

  /// Kunci pendek: rute `/lainnya/<nama>` dan `Key('kategori_<nama>')`.
  final String nama;
  final String judul;
  final String kalimat;
  final PhosphorDuotoneIconData ikon;
  final PasanganWarna warna;
  final List<ButirLainnya> butir;
}

final List<KategoriLainnya> kategoriLainnya = <KategoriLainnya>[
  KategoriLainnya(
    nama: 'catat',
    judul: 'Catat & Cari',
    kalimat: 'Tangkap dulu, temukan kapan saja',
    ikon: PhosphorIconsDuotone.magnifyingGlass,
    warna: WarnaMenu.ungu,
    butir: <ButirLainnya>[
      ButirLainnya(
        judul: 'Cari',
        keterangan: 'Semua catatan dan data',
        ikon: PhosphorIconsDuotone.magnifyingGlass,
        warna: WarnaMenu.ungu,
        kunci: 'buka_cari',
        rute: '/cari',
      ),
      ButirLainnya(
        judul: 'Catat Cepat',
        keterangan: 'Simpan dulu, rapikan nanti',
        ikon: PhosphorIconsDuotone.lightning,
        warna: WarnaMenu.oranye,
        kunci: 'buka_kotak_masuk',
        rute: '/kotak-masuk',
      ),
      ButirLainnya(
        judul: 'Ucapkan atau tulis',
        keterangan: 'Satu kalimat jadi draf',
        ikon: PhosphorIconsDuotone.microphone,
        warna: WarnaMenu.pink,
        kunci: 'buka_suara',
        rute: '/suara',
      ),
      ButirLainnya(
        judul: 'Catatan Harian',
        keterangan: 'Cerita hari ini',
        ikon: PhosphorIconsDuotone.notePencil,
        warna: WarnaMenu.biru,
        kunci: 'buka_catatan_harian',
        rute: '/catatan-harian',
      ),
      ButirLainnya(
        judul: 'AI Copilot',
        keterangan: 'Tanya jawab atas data sendiri',
        ikon: PhosphorIconsDuotone.sparkle,
        warna: WarnaMenu.hijau,
        kunci: 'buka_copilot',
        rute: '/copilot',
      ),
    ],
  ),
  KategoriLainnya(
    nama: 'uang',
    judul: 'Uang & Rumah Tangga',
    kalimat: 'Tagihan, aset, dan uang keluarga',
    ikon: PhosphorIconsDuotone.houseLine,
    warna: WarnaMenu.hijau,
    butir: <ButirLainnya>[
      ButirLainnya(
        judul: 'Impor dari foto',
        keterangan: 'Struk dan nota',
        ikon: PhosphorIconsDuotone.camera,
        warna: WarnaMenu.ungu,
        kunci: 'buka_impor_foto',
        rute: '/tagihan/impor-foto',
      ),
      ButirLainnya(
        judul: 'Aset & Rumah',
        keterangan: 'Barang berharga keluarga',
        ikon: PhosphorIconsDuotone.houseLine,
        warna: WarnaMenu.hijau,
        kunci: 'buka_aset',
        rute: '/rumah/aset',
      ),
      ButirLainnya(
        judul: 'Siapa Bayar Apa',
        keterangan: 'Pembagian tugas rumah',
        ikon: PhosphorIconsDuotone.usersThree,
        warna: WarnaMenu.oranye,
        kunci: 'buka_rumah_tangga',
        rute: '/rumah-tangga',
      ),
      ButirLainnya(
        judul: 'Tagihan Bersama',
        keterangan: 'Undang dengan kode',
        ikon: PhosphorIconsDuotone.receipt,
        warna: WarnaMenu.biru,
        kunci: 'buka_mode_rumah_tangga',
        rute: '/rumah/mode-rumah-tangga',
      ),
      ButirLainnya(
        judul: 'Patungan',
        keterangan: 'Bagi tagihan grup',
        ikon: PhosphorIconsDuotone.chartPieSlice,
        warna: WarnaMenu.pink,
        kunci: 'buka_patungan',
        rute: '/patungan',
      ),
      ButirLainnya(
        judul: 'Dana persiapan',
        keterangan: 'Sisihkan untuk nanti',
        ikon: PhosphorIconsDuotone.piggyBank,
        warna: WarnaMenu.merah,
        kunci: 'buka_dana_persiapan',
        rute: '/laporan/dana-persiapan',
      ),
      ButirLainnya(
        judul: 'Ramalan saldo',
        keterangan: 'Perkiraan 3–6 bulan',
        ikon: PhosphorIconsDuotone.chartLineUp,
        warna: WarnaMenu.teal,
        kunci: 'buka_ramalan_saldo',
        rute: '/ramalan-saldo',
      ),
      ButirLainnya(
        judul: 'Delegasi WhatsApp',
        keterangan: 'Teruskan pengingat',
        ikon: PhosphorIconsDuotone.whatsappLogo,
        warna: WarnaMenu.hijau,
        kunci: 'buka_delegasi',
        rute: '/tagihan/delegasi',
      ),
      ButirLainnya(
        judul: 'Laporan bulanan',
        keterangan: 'Ringkasan satu bulan',
        ikon: PhosphorIconsDuotone.fileText,
        warna: WarnaMenu.emas,
        kunci: 'buka_laporan_hidup',
        rute: '/laporan-hidup',
      ),
    ],
  ),
  KategoriLainnya(
    nama: 'waktu',
    judul: 'Waktu & Agenda',
    kalimat: 'Jadwal keluarga dan pengingat',
    ikon: PhosphorIconsDuotone.clock,
    warna: WarnaMenu.oranye,
    butir: <ButirLainnya>[
      ButirLainnya(
        judul: 'Kalender keluarga',
        keterangan: 'Warna berbeda tiap anggota',
        ikon: PhosphorIconsDuotone.calendarDots,
        warna: WarnaMenu.oranye,
        kunci: 'buka_kalender_keluarga',
        rute: '/kalender-keluarga',
      ),
      ButirLainnya(
        judul: 'Pengingat & Izin',
        keterangan: 'Status dan uji notifikasi',
        ikon: PhosphorIconsDuotone.bellRinging,
        warna: WarnaMenu.ungu,
        kunci: 'buka_pengingat',
        rute: '/pengingat',
      ),
      ButirLainnya(
        judul: 'Riwayat Notifikasi',
        keterangan: 'Tandai dibaca atau tunda',
        ikon: PhosphorIconsDuotone.clockCounterClockwise,
        warna: WarnaMenu.biru,
        kunci: 'buka_notifikasi',
        rute: '/notifikasi',
      ),
    ],
  ),
  KategoriLainnya(
    nama: 'kesehatan',
    judul: 'Kesehatan',
    kalimat: 'Tubuh, obat, dan berkas medis',
    ikon: PhosphorIconsDuotone.heartbeat,
    warna: WarnaMenu.merah,
    butir: <ButirLainnya>[
      ButirLainnya(
        judul: 'Kesehatan',
        keterangan: 'Angka terakhir Anda',
        ikon: PhosphorIconsDuotone.heartbeat,
        warna: WarnaMenu.merah,
        kunci: 'buka_kesehatan',
        rute: '/kesehatan',
      ),
      ButirLainnya(
        judul: 'Kartu darurat',
        keterangan: 'Profil kesehatan',
        ikon: PhosphorIconsDuotone.firstAidKit,
        warna: WarnaMenu.oranye,
        kunci: 'buka_profil_kesehatan',
        rute: '/kesehatan/profil-kesehatan',
      ),
      ButirLainnya(
        judul: 'Brankas medis',
        keterangan: 'Catatan dan hasil periksa',
        ikon: PhosphorIconsDuotone.folderLock,
        warna: WarnaMenu.ungu,
        kunci: 'buka_catatan_medis',
        rute: '/kesehatan/catatan-medis',
      ),
      ButirLainnya(
        judul: 'Peringatan dini',
        keterangan: 'Hal yang perlu diperhatikan',
        ikon: PhosphorIconsDuotone.warning,
        warna: WarnaMenu.emas,
        kunci: 'buka_peringatan_dini',
        rute: '/kesehatan/peringatan-dini',
      ),
      ButirLainnya(
        judul: 'Kunjungan dokter',
        keterangan: 'Ringkasan 30 hari, PDF',
        ikon: PhosphorIconsDuotone.stethoscope,
        warna: WarnaMenu.teal,
        kunci: 'buka_kunjungan',
        rute: '/kesehatan/kunjungan',
      ),
    ],
  ),
  KategoriLainnya(
    nama: 'tinjau',
    judul: 'Kelola & Tinjau',
    kalimat: 'Lihat pola pekan, bulan, tahun',
    ikon: PhosphorIconsDuotone.chartBar,
    warna: WarnaMenu.biru,
    butir: <ButirLainnya>[
      ButirLainnya(
        judul: 'Analitik pribadi',
        keterangan: 'Ringkasan 7, 30, 90 hari',
        ikon: PhosphorIconsDuotone.chartBar,
        warna: WarnaMenu.biru,
        kunci: 'buka_analitik',
        rute: '/analitik',
      ),
      ButirLainnya(
        judul: 'Tinjauan pekan',
        keterangan: 'Yang membaik dan perlu perhatian',
        ikon: PhosphorIconsDuotone.calendarCheck,
        warna: WarnaMenu.hijau,
        kunci: 'buka_tinjauan_pekan',
        rute: '/tinjauan-pekan',
      ),
      ButirLainnya(
        judul: 'Tinjauan tahun',
        keterangan: 'Kilas balik hidup Anda',
        ikon: PhosphorIconsDuotone.confetti,
        warna: WarnaMenu.pink,
        kunci: 'buka_tinjauan_tahun',
        rute: '/tinjauan-tahun',
      ),
      ButirLainnya(
        judul: 'Lini masa hidup',
        keterangan: 'Kejadian per bulan',
        ikon: PhosphorIconsDuotone.path,
        warna: WarnaMenu.ungu,
        kunci: 'buka_lini_masa',
        rute: '/lini-masa',
      ),
      ButirLainnya(
        judul: 'Temuan pintar',
        keterangan: 'Yang menyimpang dari biasa',
        ikon: PhosphorIconsDuotone.lightbulb,
        warna: WarnaMenu.emas,
        kunci: 'buka_temuan_pintar',
        rute: '/temuan-pintar',
      ),
      ButirLainnya(
        judul: 'Pola di Catatan',
        keterangan: 'Hubungan antar catatan',
        ikon: PhosphorIconsDuotone.graph,
        warna: WarnaMenu.teal,
        kunci: 'buka_temuan',
        rute: '/temuan',
      ),
    ],
  ),
  KategoriLainnya(
    nama: 'keluarga',
    judul: 'Keluarga & Dokumen',
    kalimat: 'Orang tercinta, dokumen, perjalanan',
    ikon: PhosphorIconsDuotone.usersThree,
    warna: WarnaMenu.pink,
    butir: <ButirLainnya>[
      ButirLainnya(
        judul: 'Keluarga & Anggota',
        keterangan: 'Data tiap anggota',
        ikon: PhosphorIconsDuotone.usersThree,
        warna: WarnaMenu.pink,
        kunci: 'buka_keluarga',
        rute: '/keluarga',
      ),
      ButirLainnya(
        judul: 'Orang & Kontak',
        keterangan: 'Jaga hubungan baik',
        ikon: PhosphorIconsDuotone.addressBook,
        warna: WarnaMenu.biru,
        kunci: 'buka_orang',
        rute: '/orang',
      ),
      ButirLainnya(
        judul: 'Sub-akses keluarga',
        keterangan: 'Anda yang menentukan',
        ikon: PhosphorIconsDuotone.userCircleGear,
        warna: WarnaMenu.ungu,
        kunci: 'buka_sub_akses_keluarga',
        rute: '/keluarga/sub-akses',
      ),
      ButirLainnya(
        judul: 'Dokumen',
        keterangan: 'Pantau masa berlaku',
        ikon: PhosphorIconsDuotone.identificationCard,
        warna: WarnaMenu.teal,
        kunci: 'buka_dokumen',
        rute: '/dokumen',
      ),
      ButirLainnya(
        judul: 'Perjalanan',
        keterangan: 'Tiket, hotel, anggaran',
        ikon: PhosphorIconsDuotone.airplaneTilt,
        warna: WarnaMenu.oranye,
        kunci: 'buka_perjalanan',
        rute: '/perjalanan',
      ),
    ],
  ),
  KategoriLainnya(
    nama: 'belajar',
    judul: 'Belajar & Pikiran',
    kalimat: 'Tumbuh sedikit demi sedikit',
    ikon: PhosphorIconsDuotone.bookOpen,
    warna: WarnaMenu.teal,
    butir: <ButirLainnya>[
      ButirLainnya(
        judul: 'Pengetahuan',
        keterangan: 'Semua alat berpikir',
        ikon: PhosphorIconsDuotone.brain,
        warna: WarnaMenu.ungu,
        kunci: 'buka_pengetahuan',
        rute: '/pengetahuan',
      ),
      ButirLainnya(
        judul: tr('Catatan & Ide'),
        keterangan: 'Saling tertaut',
        ikon: PhosphorIconsDuotone.notebook,
        warna: WarnaMenu.oranye,
        kunci: 'buka_pengetahuan_catatan',
        rute: '/pengetahuan/catatan',
      ),
      ButirLainnya(
        judul: 'Jurnal Keputusan',
        keterangan: 'Pilihan, alasan, hasil',
        ikon: PhosphorIconsDuotone.scales,
        warna: WarnaMenu.biru,
        kunci: 'buka_pengetahuan_keputusan',
        rute: '/pengetahuan/keputusan',
      ),
      ButirLainnya(
        judul: 'Pembelajaran',
        keterangan: 'Sejauh mana kemajuan',
        ikon: PhosphorIconsDuotone.graduationCap,
        warna: WarnaMenu.teal,
        kunci: 'buka_pengetahuan_belajar',
        rute: '/pengetahuan/pembelajaran',
      ),
      ButirLainnya(
        judul: 'Pengulangan Berkala',
        keterangan: 'Biar tidak cepat lupa',
        ikon: PhosphorIconsDuotone.arrowsClockwise,
        warna: WarnaMenu.hijau,
        kunci: 'buka_pengetahuan_ulangan',
        rute: '/pengetahuan/ulangan',
      ),
      ButirLainnya(
        judul: 'Buku & Bacaan',
        keterangan: 'Sedang dan sudah dibaca',
        ikon: PhosphorIconsDuotone.books,
        warna: WarnaMenu.merah,
        kunci: 'buka_pengetahuan_bacaan',
        rute: '/pengetahuan/bacaan',
      ),
      ButirLainnya(
        judul: 'Penghubung',
        keterangan: 'Tautkan pengetahuan',
        ikon: PhosphorIconsDuotone.link,
        warna: WarnaMenu.pink,
        kunci: 'buka_pengetahuan_tautan',
        rute: '/pengetahuan/tautan',
      ),
    ],
  ),
  KategoriLainnya(
    nama: 'aplikasi',
    judul: 'Aplikasi & Data',
    kalimat: 'Akun, cadangan, dan pengaturan',
    ikon: PhosphorIconsDuotone.shieldCheck,
    warna: WarnaMenu.nila,
    butir: <ButirLainnya>[
      ButirLainnya(
        judul: 'Akun & Sinkron',
        keterangan: 'Status masuk dan sinkron',
        ikon: PhosphorIconsDuotone.userCircle,
        warna: WarnaMenu.biru,
        kunci: 'buka_akun',
        rute: '/akun',
      ),
      ButirLainnya(
        judul: 'Jejak Perubahan',
        keterangan: 'Riwayat data di HP ini',
        ikon: PhosphorIconsDuotone.clockClockwise,
        warna: WarnaMenu.emas,
        kunci: 'buka_audit',
        rute: '/audit',
      ),
      ButirLainnya(
        judul: 'Cadangan & Pemulihan',
        keterangan: 'Amankan data Anda',
        ikon: PhosphorIconsDuotone.cloudArrowUp,
        warna: WarnaMenu.teal,
        kunci: 'buka_cadangan_lainnya',
        rute: '/cadangan',
      ),
      ButirLainnya(
        judul: 'Pengaturan',
        keterangan: 'Pemasukan, ibadah, versi',
        ikon: PhosphorIconsDuotone.gearSix,
        warna: WarnaMenu.grafit,
        kunci: 'buka_pengaturan',
        rute: '/pengaturan',
      ),
      ButirLainnya(
        judul: 'Semua Fitur',
        keterangan: 'Daftar lengkap',
        ikon: PhosphorIconsDuotone.squaresFour,
        warna: WarnaMenu.ungu,
        kunci: 'buka_peta_fitur',
        rute: '/peta-fitur',
      ),
    ],
  ),
];

/// Cari kategori menurut [nama]; `null` bila tidak ada.
KategoriLainnya? kategoriLainnyaDari(String nama) {
  for (final k in kategoriLainnya) {
    if (k.nama == nama) return k;
  }
  return null;
}
