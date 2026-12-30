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
    nama: tr('catat'),
    judul: tr('Catat & Cari'),
    kalimat: 'Tangkap dulu, temukan kapan saja',
    ikon: PhosphorIconsDuotone.magnifyingGlass,
    warna: WarnaMenu.ungu,
    butir: <ButirLainnya>[
      ButirLainnya(
        judul: tr('Cari'),
        keterangan: tr('Semua catatan dan data'),
        ikon: PhosphorIconsDuotone.magnifyingGlass,
        warna: WarnaMenu.ungu,
        kunci: 'buka_cari',
        rute: '/cari',
      ),
      ButirLainnya(
        judul: tr('Catat Cepat'),
        keterangan: tr('Simpan dulu, rapikan nanti'),
        ikon: PhosphorIconsDuotone.lightning,
        warna: WarnaMenu.oranye,
        kunci: 'buka_kotak_masuk',
        rute: '/kotak-masuk',
      ),
      ButirLainnya(
        judul: tr('Ucapkan atau tulis'),
        keterangan: tr('Satu kalimat jadi draf'),
        ikon: PhosphorIconsDuotone.microphone,
        warna: WarnaMenu.pink,
        kunci: 'buka_suara',
        rute: '/suara',
      ),
      ButirLainnya(
        judul: tr('Catatan Harian'),
        keterangan: tr('Cerita hari ini'),
        ikon: PhosphorIconsDuotone.notePencil,
        warna: WarnaMenu.biru,
        kunci: 'buka_catatan_harian',
        rute: '/catatan-harian',
      ),
      ButirLainnya(
        judul: tr('AI Copilot'),
        keterangan: tr('Tanya jawab atas data sendiri'),
        ikon: PhosphorIconsDuotone.sparkle,
        warna: WarnaMenu.hijau,
        kunci: 'buka_copilot',
        rute: '/copilot',
      ),
    ],
  ),
  KategoriLainnya(
    nama: tr('uang'),
    judul: tr('Uang & Rumah Tangga'),
    kalimat: 'Tagihan, aset, dan uang keluarga',
    ikon: PhosphorIconsDuotone.houseLine,
    warna: WarnaMenu.hijau,
    butir: <ButirLainnya>[
      ButirLainnya(
        judul: tr('Impor dari foto'),
        keterangan: tr('Struk dan nota'),
        ikon: PhosphorIconsDuotone.camera,
        warna: WarnaMenu.ungu,
        kunci: 'buka_impor_foto',
        rute: '/tagihan/impor-foto',
      ),
      ButirLainnya(
        judul: tr('Aset & Rumah'),
        keterangan: tr('Barang berharga keluarga'),
        ikon: PhosphorIconsDuotone.houseLine,
        warna: WarnaMenu.hijau,
        kunci: 'buka_aset',
        rute: '/rumah/aset',
      ),
      ButirLainnya(
        judul: tr('Siapa Bayar Apa'),
        keterangan: tr('Pembagian tugas rumah'),
        ikon: PhosphorIconsDuotone.usersThree,
        warna: WarnaMenu.oranye,
        kunci: 'buka_rumah_tangga',
        rute: '/rumah-tangga',
      ),
      ButirLainnya(
        judul: tr('Tagihan Bersama'),
        keterangan: tr('Undang dengan kode'),
        ikon: PhosphorIconsDuotone.receipt,
        warna: WarnaMenu.biru,
        kunci: 'buka_mode_rumah_tangga',
        rute: '/rumah/mode-rumah-tangga',
      ),
      ButirLainnya(
        judul: tr('Patungan'),
        keterangan: tr('Bagi tagihan grup'),
        ikon: PhosphorIconsDuotone.chartPieSlice,
        warna: WarnaMenu.pink,
        kunci: 'buka_patungan',
        rute: '/patungan',
      ),
      ButirLainnya(
        judul: tr('Dana persiapan'),
        keterangan: tr('Sisihkan untuk nanti'),
        ikon: PhosphorIconsDuotone.piggyBank,
        warna: WarnaMenu.merah,
        kunci: 'buka_dana_persiapan',
        rute: '/laporan/dana-persiapan',
      ),
      ButirLainnya(
        judul: tr('Ramalan saldo'),
        keterangan: tr('Perkiraan 3–6 bulan'),
        ikon: PhosphorIconsDuotone.chartLineUp,
        warna: WarnaMenu.teal,
        kunci: 'buka_ramalan_saldo',
        rute: '/ramalan-saldo',
      ),
      ButirLainnya(
        judul: tr('Delegasi WhatsApp'),
        keterangan: tr('Teruskan pengingat'),
        ikon: PhosphorIconsDuotone.whatsappLogo,
        warna: WarnaMenu.hijau,
        kunci: 'buka_delegasi',
        rute: '/tagihan/delegasi',
      ),
      ButirLainnya(
        judul: tr('Laporan bulanan'),
        keterangan: tr('Ringkasan satu bulan'),
        ikon: PhosphorIconsDuotone.fileText,
        warna: WarnaMenu.emas,
        kunci: 'buka_laporan_hidup',
        rute: '/laporan-hidup',
      ),
    ],
  ),
  KategoriLainnya(
    nama: tr('waktu'),
    judul: tr('Waktu & Agenda'),
    kalimat: 'Jadwal keluarga dan pengingat',
    ikon: PhosphorIconsDuotone.clock,
    warna: WarnaMenu.oranye,
    butir: <ButirLainnya>[
      ButirLainnya(
        judul: tr('Kalender keluarga'),
        keterangan: tr('Warna berbeda tiap anggota'),
        ikon: PhosphorIconsDuotone.calendarDots,
        warna: WarnaMenu.oranye,
        kunci: 'buka_kalender_keluarga',
        rute: '/kalender-keluarga',
      ),
      ButirLainnya(
        judul: tr('Pengingat & Izin'),
        keterangan: tr('Status dan uji notifikasi'),
        ikon: PhosphorIconsDuotone.bellRinging,
        warna: WarnaMenu.ungu,
        kunci: 'buka_pengingat',
        rute: '/pengingat',
      ),
      ButirLainnya(
        judul: tr('Riwayat Notifikasi'),
        keterangan: tr('Tandai dibaca atau tunda'),
        ikon: PhosphorIconsDuotone.clockCounterClockwise,
        warna: WarnaMenu.biru,
        kunci: 'buka_notifikasi',
        rute: '/notifikasi',
      ),
    ],
  ),
  KategoriLainnya(
    nama: tr('kesehatan'),
    judul: tr('Kesehatan'),
    kalimat: 'Tubuh, obat, dan berkas medis',
    ikon: PhosphorIconsDuotone.heartbeat,
    warna: WarnaMenu.merah,
    butir: <ButirLainnya>[
      ButirLainnya(
        judul: tr('Kesehatan'),
        keterangan: tr('Angka terakhir Anda'),
        ikon: PhosphorIconsDuotone.heartbeat,
        warna: WarnaMenu.merah,
        kunci: 'buka_kesehatan',
        rute: '/kesehatan',
      ),
      ButirLainnya(
        judul: tr('Kartu darurat'),
        keterangan: tr('Profil kesehatan'),
        ikon: PhosphorIconsDuotone.firstAidKit,
        warna: WarnaMenu.oranye,
        kunci: 'buka_profil_kesehatan',
        rute: '/kesehatan/profil-kesehatan',
      ),
      ButirLainnya(
        judul: tr('Brankas medis'),
        keterangan: tr('Catatan dan hasil periksa'),
        ikon: PhosphorIconsDuotone.folderLock,
        warna: WarnaMenu.ungu,
        kunci: 'buka_catatan_medis',
        rute: '/kesehatan/catatan-medis',
      ),
      ButirLainnya(
        judul: tr('Peringatan dini'),
        keterangan: tr('Hal yang perlu diperhatikan'),
        ikon: PhosphorIconsDuotone.warning,
        warna: WarnaMenu.emas,
        kunci: 'buka_peringatan_dini',
        rute: '/kesehatan/peringatan-dini',
      ),
      ButirLainnya(
        judul: tr('Kunjungan dokter'),
        keterangan: tr('Ringkasan 30 hari, PDF'),
        ikon: PhosphorIconsDuotone.stethoscope,
        warna: WarnaMenu.teal,
        kunci: 'buka_kunjungan',
        rute: '/kesehatan/kunjungan',
      ),
    ],
  ),
  KategoriLainnya(
    nama: tr('tinjau'),
    judul: tr('Kelola & Tinjau'),
    kalimat: 'Lihat pola pekan, bulan, tahun',
    ikon: PhosphorIconsDuotone.chartBar,
    warna: WarnaMenu.biru,
    butir: <ButirLainnya>[
      ButirLainnya(
        judul: tr('Analitik pribadi'),
        keterangan: tr('Ringkasan 7, 30, 90 hari'),
        ikon: PhosphorIconsDuotone.chartBar,
        warna: WarnaMenu.biru,
        kunci: 'buka_analitik',
        rute: '/analitik',
      ),
      ButirLainnya(
        judul: tr('Tinjauan pekan'),
        keterangan: tr('Yang membaik dan perlu perhatian'),
        ikon: PhosphorIconsDuotone.calendarCheck,
        warna: WarnaMenu.hijau,
        kunci: 'buka_tinjauan_pekan',
        rute: '/tinjauan-pekan',
      ),
      ButirLainnya(
        judul: tr('Tinjauan tahun'),
        keterangan: tr('Kilas balik hidup Anda'),
        ikon: PhosphorIconsDuotone.confetti,
        warna: WarnaMenu.pink,
        kunci: 'buka_tinjauan_tahun',
        rute: '/tinjauan-tahun',
      ),
      ButirLainnya(
        judul: tr('Lini masa hidup'),
        keterangan: tr('Kejadian per bulan'),
        ikon: PhosphorIconsDuotone.path,
        warna: WarnaMenu.ungu,
        kunci: 'buka_lini_masa',
        rute: '/lini-masa',
      ),
      ButirLainnya(
        judul: tr('Temuan pintar'),
        keterangan: tr('Yang menyimpang dari biasa'),
        ikon: PhosphorIconsDuotone.lightbulb,
        warna: WarnaMenu.emas,
        kunci: 'buka_temuan_pintar',
        rute: '/temuan-pintar',
      ),
      ButirLainnya(
        judul: tr('Pola di Catatan'),
        keterangan: tr('Hubungan antar catatan'),
        ikon: PhosphorIconsDuotone.graph,
        warna: WarnaMenu.teal,
        kunci: 'buka_temuan',
        rute: '/temuan',
      ),
    ],
  ),
  KategoriLainnya(
    nama: tr('keluarga'),
    judul: tr('Keluarga & Dokumen'),
    kalimat: 'Orang tercinta, dokumen, perjalanan',
    ikon: PhosphorIconsDuotone.usersThree,
    warna: WarnaMenu.pink,
    butir: <ButirLainnya>[
      ButirLainnya(
        judul: tr('Keluarga & Anggota'),
        keterangan: tr('Data tiap anggota'),
        ikon: PhosphorIconsDuotone.usersThree,
        warna: WarnaMenu.pink,
        kunci: 'buka_keluarga',
        rute: '/keluarga',
      ),
      ButirLainnya(
        judul: tr('Orang & Kontak'),
        keterangan: tr('Jaga hubungan baik'),
        ikon: PhosphorIconsDuotone.addressBook,
        warna: WarnaMenu.biru,
        kunci: 'buka_orang',
        rute: '/orang',
      ),
      ButirLainnya(
        judul: tr('Sub-akses keluarga'),
        keterangan: tr('Anda yang menentukan'),
        ikon: PhosphorIconsDuotone.userCircleGear,
        warna: WarnaMenu.ungu,
        kunci: 'buka_sub_akses_keluarga',
        rute: '/keluarga/sub-akses',
      ),
      ButirLainnya(
        judul: tr('Dokumen'),
        keterangan: tr('Pantau masa berlaku'),
        ikon: PhosphorIconsDuotone.identificationCard,
        warna: WarnaMenu.teal,
        kunci: 'buka_dokumen',
        rute: '/dokumen',
      ),
      ButirLainnya(
        judul: tr('Perjalanan'),
        keterangan: tr('Tiket, hotel, anggaran'),
        ikon: PhosphorIconsDuotone.airplaneTilt,
        warna: WarnaMenu.oranye,
        kunci: 'buka_perjalanan',
        rute: '/perjalanan',
      ),
    ],
  ),
  KategoriLainnya(
    nama: tr('belajar'),
    judul: tr('Belajar & Pikiran'),
    kalimat: 'Tumbuh sedikit demi sedikit',
    ikon: PhosphorIconsDuotone.bookOpen,
    warna: WarnaMenu.teal,
    butir: <ButirLainnya>[
      ButirLainnya(
        judul: tr('Pengetahuan'),
        keterangan: tr('Semua alat berpikir'),
        ikon: PhosphorIconsDuotone.brain,
        warna: WarnaMenu.ungu,
        kunci: 'buka_pengetahuan',
        rute: '/pengetahuan',
      ),
      ButirLainnya(
        judul: tr('Catatan & Ide'),
        keterangan: tr('Saling tertaut'),
        ikon: PhosphorIconsDuotone.notebook,
        warna: WarnaMenu.oranye,
        kunci: 'buka_pengetahuan_catatan',
        rute: '/pengetahuan/catatan',
      ),
      ButirLainnya(
        judul: tr('Jurnal Keputusan'),
        keterangan: tr('Pilihan, alasan, hasil'),
        ikon: PhosphorIconsDuotone.scales,
        warna: WarnaMenu.biru,
        kunci: 'buka_pengetahuan_keputusan',
        rute: '/pengetahuan/keputusan',
      ),
      ButirLainnya(
        judul: tr('Pembelajaran'),
        keterangan: tr('Sejauh mana kemajuan'),
        ikon: PhosphorIconsDuotone.graduationCap,
        warna: WarnaMenu.teal,
        kunci: 'buka_pengetahuan_belajar',
        rute: '/pengetahuan/pembelajaran',
      ),
      ButirLainnya(
        judul: tr('Pengulangan Berkala'),
        keterangan: tr('Biar tidak cepat lupa'),
        ikon: PhosphorIconsDuotone.arrowsClockwise,
        warna: WarnaMenu.hijau,
        kunci: 'buka_pengetahuan_ulangan',
        rute: '/pengetahuan/ulangan',
      ),
      ButirLainnya(
        judul: tr('Buku & Bacaan'),
        keterangan: tr('Sedang dan sudah dibaca'),
        ikon: PhosphorIconsDuotone.books,
        warna: WarnaMenu.merah,
        kunci: 'buka_pengetahuan_bacaan',
        rute: '/pengetahuan/bacaan',
      ),
      ButirLainnya(
        judul: tr('Penghubung'),
        keterangan: tr('Tautkan pengetahuan'),
        ikon: PhosphorIconsDuotone.link,
        warna: WarnaMenu.pink,
        kunci: 'buka_pengetahuan_tautan',
        rute: '/pengetahuan/tautan',
      ),
    ],
  ),
  KategoriLainnya(
    nama: tr('aplikasi'),
    judul: tr('Aplikasi & Data'),
    kalimat: 'Akun, cadangan, dan pengaturan',
    ikon: PhosphorIconsDuotone.shieldCheck,
    warna: WarnaMenu.nila,
    butir: <ButirLainnya>[
      ButirLainnya(
        judul: tr('Akun & Sinkron'),
        keterangan: tr('Status masuk dan sinkron'),
        ikon: PhosphorIconsDuotone.userCircle,
        warna: WarnaMenu.biru,
        kunci: 'buka_akun',
        rute: '/akun',
      ),
      ButirLainnya(
        judul: tr('Jejak Perubahan'),
        keterangan: tr('Riwayat data di HP ini'),
        ikon: PhosphorIconsDuotone.clockClockwise,
        warna: WarnaMenu.emas,
        kunci: 'buka_audit',
        rute: '/audit',
      ),
      ButirLainnya(
        judul: tr('Cadangan & Pemulihan'),
        keterangan: tr('Amankan data Anda'),
        ikon: PhosphorIconsDuotone.cloudArrowUp,
        warna: WarnaMenu.teal,
        kunci: 'buka_cadangan_lainnya',
        rute: '/cadangan',
      ),
      ButirLainnya(
        judul: tr('Pengaturan'),
        keterangan: tr('Pemasukan, ibadah, versi'),
        ikon: PhosphorIconsDuotone.gearSix,
        warna: WarnaMenu.grafit,
        kunci: 'buka_pengaturan',
        rute: '/pengaturan',
      ),
      ButirLainnya(
        judul: tr('Semua Fitur'),
        keterangan: tr('Daftar lengkap'),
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
