/// Rute aplikasi (go_router) + kerangka navigasi bawah 5 tab (V1.5).
///
/// Susunan tab mengikuti rancangan TODAY_V1_5.md §2: Hari Ini · Uang · Kerja ·
/// Ibadah · Lainnya. Layar lama tetap hidup sebagai sub-layar di tab Uang /
/// Lainnya, jadi tidak ada fitur yang hilang.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_glyphs/phosphor_glyphs.dart';

import 'core/theme/app_tema.dart';
import 'core/theme/editorial.dart';

import 'features/hari_ini/baca_catatan_sholat.dart';
import 'features/hari_ini/briefing_pagi_screen.dart';
import 'features/hari_ini/hari_ini_screen.dart';
import 'core/providers/app_providers.dart';
import 'features/hari_ini/ibadah_hub_screen.dart';
import 'features/hari_ini/kerja_screen.dart';
import 'features/hari_ini/lainnya_data.dart';
import 'features/hari_ini/lainnya_screen.dart';
import 'features/catatan_harian/catatan_harian_screen.dart';
import 'features/kotak_masuk/kotak_masuk_screen.dart';
import 'features/ibadah/jadwal_sholat_screen.dart';
import 'features/ibadah/hifz_screen.dart';
import 'features/ibadah/kalender_hijriah_screen.dart';
import 'features/ibadah/dzikir_screen.dart';
import 'features/ibadah/muhasabah_screen.dart';
import 'features/ibadah/pelacakan_sholat_screen.dart';
import 'features/ibadah/puasa_screen.dart';
import 'features/ibadah/quran_screen.dart';
import 'features/ibadah/zakat_screen.dart';
import 'features/ibadah/ramadan_screen.dart';
import 'features/ibadah/pengingat_ibadah_screen.dart';
import 'features/ibadah/pengaturan_ibadah.dart';
import 'features/ibadah/rekap_sholat_screen.dart';
import 'features/aksi/aksi_hub_screen.dart';
import 'features/aksi/kebiasaan_screen.dart';
import 'features/aksi/perawatan_screen.dart';
import 'features/aksi/tugas_screen.dart';
import 'features/aksi/tujuan_screen.dart';
import 'features/aksi/visi_screen.dart';
import 'features/akun/akun_screen.dart';
import 'features/peta_fitur/peta_fitur_screen.dart';
import 'features/akun/masuk_screen.dart';
import 'features/cari/pencarian_screen.dart';
import 'features/rumah/aset_detail_screen.dart';
import 'features/rumah/aset_fisik_screen.dart';
import 'features/rumah/form_aset_fisik_screen.dart';
import 'features/dokumen/dokumen_form_screen.dart';
import 'features/dokumen/dokumen_screen.dart';
import 'features/kalender/kalender_keuangan_screen.dart';
import 'features/kalender/kalender_screen.dart';
import 'features/kesehatan/aktivitas_screen.dart';
import 'features/keluarga/anggota_screen.dart';
import 'features/keluarga/kalender_keluarga_screen.dart';
import 'features/kesehatan/catatan_medis_screen.dart';
import 'features/kesehatan/kartu_darurat_screen.dart';
import 'features/kesehatan/kunjungan_screen.dart';
import 'features/ritme/analitik_screen.dart';
import 'features/ritme/temuan_pintar_screen.dart';
import 'features/ritme/ramalan_saldo_screen.dart';
import 'features/ritme/tinjauan_tahun_screen.dart';
import 'features/kesehatan/energi_tidur_screen.dart';
import 'features/kesehatan/gejala_screen.dart';
import 'features/kesehatan/siklus_screen.dart';
import 'features/kesehatan/vital_screen.dart';
import 'features/kesehatan/impor_kesehatan_screen.dart';
import 'features/kesehatan/rekap_obat_screen.dart';
import 'features/kesehatan/kalori_screen.dart';
import 'features/kesehatan/imunisasi_tumbuh_screen.dart';
import 'features/kesehatan/lab_screen.dart';
import 'features/orang/orang_screen.dart';
import 'features/pola/temuan_korelasi_screen.dart';
import 'features/ibadah/rencana_ibadah_screen.dart';
import 'features/ibadah/kiblat_screen.dart';
import 'features/laporan/dana_persiapan_screen.dart';
import 'features/kesehatan/jadwal_obat_screen.dart';
import 'features/rumah/patungan_screen.dart';
import 'features/tagihan/delegasi_screen.dart';
import 'features/ritme/copilot_screen.dart';
import 'features/rumah/rumah_tangga_screen.dart';
import 'features/keluarga/sub_akses_screen.dart';
import 'features/suara/suara_screen.dart';
import 'features/tagihan/impor_ocr_screen.dart';
import 'features/perjalanan/perjalanan_screen.dart';
import 'features/keluarga/tanggung_jawab_screen.dart';
import 'core/utils/bahasa.dart';
import 'features/ritme/laporan_bulanan_screen.dart';
import 'features/ritme/lini_masa_screen.dart';
import 'features/ritme/tinjauan_pekan_screen.dart';
import 'features/kesehatan/peringatan_dini_screen.dart';
import 'features/kesehatan/profil_kesehatan_screen.dart';
import 'features/kesehatan/air_screen.dart';
import 'features/kesehatan/kesehatan_hub_screen.dart';
import 'features/kesehatan/jurnal_angka_screen.dart';
import 'features/kesehatan/janji_screen.dart';
import 'features/kesehatan/obat_screen.dart';
import 'features/kesehatan/ukuran_tubuh_screen.dart';
import 'features/kesehatan/tidur_screen.dart';
import 'features/kesehatan/makan_screen.dart' show MakanRingkasScreen;
import 'features/kesehatan/suasana_screen.dart' show SuasanaHatiScreen;
import 'features/kesehatan/temuan_screen.dart' show TemuanKesehatanScreen;
import 'features/kesehatan/laporan_kesehatan_bulanan_screen.dart'
    show LaporanKesehatanBulananScreen;
import 'features/pengetahuan/bacaan_screen.dart';
import 'features/pengetahuan/catatan_screen.dart';
import 'features/pengetahuan/keputusan_screen.dart';
import 'features/pengetahuan/pembelajaran_screen.dart';
import 'features/pengetahuan/pengetahuan_hub_screen.dart';
import 'features/pengetahuan/tautan_screen.dart';
import 'features/pengetahuan/ulangan_screen.dart';
import 'features/laporan/beban_tagihan_screen.dart';
import 'features/laporan/denda_terhindarkan_screen.dart';
import 'features/laporan/kenaikan_tagihan_screen.dart';
import 'features/laporan/skor_disiplin_screen.dart';
import 'features/laporan/statistik_pembayaran_screen.dart';
import 'features/laporan/proyeksi_arus_kas_screen.dart';
import 'features/laporan/laporan_bulanan_screen.dart';
import 'features/laporan/rekap_tahunan_screen.dart';
import 'features/pengingat/pengingat_screen.dart';
import 'features/platform/audit_log_screen.dart';
import 'features/platform/pusat_notifikasi_screen.dart';
import 'features/pengaturan/backup_screen.dart';
import 'features/pengaturan/pengaturan_screen.dart';
import 'features/pengaturan/kunci_screen.dart';
import 'features/pengaturan/profil_screen.dart';
import 'features/pengaturan/ikon_layar_utama_screen.dart';
import 'features/ringkasan/ringkasan_screen.dart';
import 'features/sambutan/sambutan_screen.dart';
import 'features/tagihan/daftar_tagihan_screen.dart';
import 'features/tagihan/kelola_kategori_tagihan_screen.dart';
import 'features/tagihan/form_tagihan_screen.dart';
import 'features/tagihan/ekspor_csv_screen.dart';
import 'features/tagihan/ekspor_kalender_screen.dart';
import 'features/tagihan/pengingat_kanal_screen.dart';
import 'features/tagihan/pola_bayar_screen.dart';
import 'features/tagihan/pusat_bayar_screen.dart';
import 'features/uang/anggaran/anggaran_screen.dart';
import 'features/uang/kekayaan/kekayaan_screen.dart';
import 'features/uang/langganan/langganan_screen.dart';
import 'features/uang/kewajiban/detail_kewajiban_screen.dart';
import 'features/uang/kewajiban/kewajiban_screen.dart';
import 'features/uang/pengeluaran_terencana/pengeluaran_terencana_screen.dart';
import 'features/uang/strategi_pelunasan/strategi_pelunasan_screen.dart';
import 'features/uang/transaksi/daftar_transaksi_screen.dart';
import 'features/uang/uang_hub_screen.dart';
import 'features/uang/aman_sampai_gajian_screen.dart';
import 'features/uang/kas_informal_screen.dart';
import 'features/uang/mata_uang_screen.dart';

/// Membuat router baru (dipakai aplikasi & uji UI).
GoRouter buatRouter({String awal = '/'}) => GoRouter(
  initialLocation: awal,
  routes: [
    // Alamat lama "/" diarahkan ke tab pertama (rancangan §2.3).
    // Panduan awal 3 layar (FR-153) hanya pada pembukaan pertama.
    GoRoute(path: '/sambutan', builder: (c, s) => const SambutanScreen()),
    GoRoute(
      path: '/',
      redirect: (c, s) async {
        try {
          final perlu = await ProviderScope.containerOf(c, listen: false)
              .read(sambutanPerluProvider.future);
          if (perlu) return '/sambutan';
        } catch (_) {
          // Gagal membaca penanda → langsung ke Hari Ini.
        }
        return '/today';
      },
    ),
    ShellRoute(
      builder: (context, state, child) => KerangkaNavigasi(child: child),
      routes: [
        // Kartu pilar Ibadah membaca catatan FR-88 saat layar dibuka.
        GoRoute(
          path: '/today',
          builder: (c, s) =>
              HariIniScreen(ambilJumlahSholatTercatat: bacaJumlahSholatHariIni),
        ),
        GoRoute(path: '/uang', builder: (c, s) => const UangHubScreen()),
        GoRoute(path: '/kerja', builder: (c, s) => const KerjaScreen()),
        GoRoute(path: '/ibadah', builder: (c, s) => const IbadahHubScreen()),
        GoRoute(path: '/lainnya', builder: (c, s) => const LainnyaScreen()),
        // 8 layar kategori Lainnya (panduan §7) — satu widget, data bersama.
        for (final k in kategoriLainnya)
          GoRoute(
            path: '/lainnya/${k.nama}',
            builder: (c, s) => LainnyaKategoriScreen(nama: k.nama),
          ),
        // Layar lama, sekarang menjadi sub-layar di dalam tab.
        GoRoute(path: '/ringkasan', builder: (c, s) => const RingkasanScreen()),
        GoRoute(path: '/tagihan', builder: (c, s) => const DaftarTagihanScreen()),
        GoRoute(path: '/kalender', builder: (c, s) => const KalenderScreen()),
        GoRoute(path: '/pengaturan', builder: (c, s) => const PengaturanScreen()),
      // FR-26 / FR-44 / FR-22+FR-31+FR-151
      GoRoute(
        path: '/pengaturan/kunci',
        builder: (c, s) => const KunciScreen(),
      ),
      GoRoute(
        path: '/pengaturan/profil',
        builder: (c, s) => const ProfilScreen(),
      ),
      GoRoute(
        path: '/pengaturan/ikon-widget',
        builder: (c, s) => const IkonLayarUtamaScreen(),
      ),
      ],
    ),
    GoRoute(
      path: '/tagihan/ekspor-csv',
      builder: (c, s) => const EksporCsvScreen(),
    ),
    GoRoute(
      path: '/tagihan/pengingat-multi-kanal',
      builder: (c, s) => const PengingatKanalScreen(),
    ),
    GoRoute(
      path: '/uang/mata-uang',
      builder: (c, s) => const MataUangScreen(),
    ),
    GoRoute(
      path: '/tagihan/pusat-bayar',
      builder: (c, s) => const PusatBayarScreen(),
    ),
    GoRoute(
      path: '/tagihan/ekspor-kalender',
      builder: (c, s) => const EksporKalenderScreen(),
    ),
    GoRoute(
      path: '/tagihan/pola-bayar',
      builder: (c, s) => const PolaBayarScreen(),
    ),
    GoRoute(
      path: '/tagihan/kategori',
      builder: (c, s) => const KelolaKategoriTagihanScreen(),
    ),
    GoRoute(
      path: '/tambah',
      builder: (c, s) => HalamanJudul(
          judul: tr('Tambah Tagihan'), isi: FormTagihanScreen()),
    ),
    GoRoute(
      path: '/pengingat',
      builder: (c, s) => HalamanJudul(
          judul: tr('Pengingat & Izin'), isi: PengingatScreen()),
    ),
    GoRoute(
      path: '/cadangan',
      builder: (c, s) => const BackupScreen(),
    ),
    // Platform V2: catatan aktivitas (FR-138) & pusat notifikasi (FR-147/148).
    GoRoute(
      path: '/audit',
      builder: (c, s) => const AuditLogScreen(),
    ),
    GoRoute(
      path: '/notifikasi',
      builder: (c, s) => const PusatNotifikasiScreen(),
    ),
    // Batch 2 V2: dokumen (FR-128/129) dan uang lanjutan (FR-74/75).
    // Home & Asset OS (FR-124…FR-127).
    GoRoute(
      path: '/rumah/aset',
      builder: (c, s) => const RumahAsetScreen(),
      routes: [
        GoRoute(
          path: 'form',
          builder: (c, s) => FormAsetFisikScreen(
            id: int.tryParse(s.uri.queryParameters['id'] ?? ''),
          ),
        ),
        GoRoute(
          path: ':id',
          builder: (c, s) =>
              AsetDetailScreen(id: int.parse(s.pathParameters['id']!)),
        ),
      ],
    ),
    GoRoute(
      path: '/dokumen',
      builder: (c, s) => const DokumenScreen(),
      routes: [
        GoRoute(
          path: 'tambah',
          builder: (c, s) => const DokumenFormScreen(),
        ),
      ],
    ),
    GoRoute(
      path: '/uang/kewajiban',
      builder: (c, s) => const KewajibanScreen(),
    ),
    GoRoute(
      path: '/uang/kewajiban/:id',
      builder: (c, s) => DetailKewajibanScreen(
          kewajibanId: int.parse(s.pathParameters['id']!)),
    ),
    GoRoute(
      path: '/uang/pengeluaran-terencana',
      builder: (c, s) => const PengeluaranTerencanaScreen(),
    ),
    GoRoute(
      path: '/uang/strategi-pelunasan',
      builder: (c, s) => const StrategiPelunasanScreen(),
    ),
    GoRoute(
      path: '/briefing',
      builder: (c, s) => const BriefingPagiScreen(),
    ),
    // Satu pintu setelan hitungan sholat: kota, metode, madzhab, dan ihtiyati
    // dibaca/disimpan dari sumber yang sama oleh ketiga layar di bawah.
    GoRoute(
      path: '/ibadah/jadwal-sholat',
      builder: (c, s) => Consumer(builder: (c, ref, _) {
        return JadwalSholatScreen(
            setelan: PengaturanIbadah.dariRepository(
                ref.read(pengaturanRepoProvider)));
      }),
    ),
    GoRoute(
      path: '/ibadah/kalender-hijriah',
      builder: (c, s) => const KalenderHijriahScreen(),
    ),
    GoRoute(
      path: '/ibadah/pelacakan',
      builder: (c, s) => Consumer(builder: (c, ref, _) {
        return PelacakanSholatScreen(
            setelan: PengaturanIbadah.dariRepository(
                ref.read(pengaturanRepoProvider)));
      }),
    ),
    GoRoute(
      path: '/ibadah/rekap',
      builder: (c, s) => const RekapSholatScreen(),
    ),
    // Modul ibadah lanjutan V2 (FR-91/92/93/95/100).
    GoRoute(
      path: '/ibadah/ramadan',
      builder: (c, s) => const RamadanScreen(),
    ),
    GoRoute(
      path: '/ibadah/puasa',
      builder: (c, s) => const PuasaScreen(),
    ),
    GoRoute(
      path: '/ibadah/quran',
      builder: (c, s) => const QuranScreen(),
    ),
    // FR-94 & FR-96: pelacakan hafalan & zakat/sedekah.
    GoRoute(
      path: '/ibadah/hifz',
      builder: (c, s) => const HifzScreen(),
    ),
    GoRoute(
      path: '/ibadah/zakat',
      builder: (c, s) => const ZakatScreen(),
    ),
    GoRoute(
      path: '/ibadah/dzikir',
      builder: (c, s) => const DzikirScreen(),
    ),
    GoRoute(
      path: '/ibadah/muhasabah',
      builder: (c, s) => const MuhasabahScreen(),
    ),
    GoRoute(
      path: '/ibadah/pengingat',
      builder: (c, s) => Consumer(builder: (c, ref, _) {
        return PengingatIbadahScreen(
            setelan: PengaturanIbadah.dariRepository(
                ref.read(pengaturanRepoProvider)));
      }),
    ),
    // Modul uang V1.5 (FR-68/71/72/76) — layar penuh di atas kerangka tab.
    GoRoute(
      path: '/uang/transaksi',
      builder: (c, s) => const DaftarTransaksiScreen(),
    ),
    GoRoute(
      path: '/uang/anggaran',
      builder: (c, s) => const AnggaranScreen(),
    ),
    GoRoute(
      path: '/uang/langganan',
      builder: (c, s) => const LanggananScreen(),
    ),
    GoRoute(
      path: '/uang/aman-sampai-gajian',
      builder: (c, s) => const AmanSampaiGajianScreen(),
    ),
    GoRoute(
      path: '/uang/kekayaan',
      builder: (c, s) => const KekayaanScreen(),
    ),
    // Laporan: beban tagihan per bulan (FR-28).
    GoRoute(
      path: '/laporan/beban-tagihan',
      builder: (c, s) => const BebanTagihanScreen(),
    ),
    // Laporan bulanan + unduhan PDF/CSV (FR-77).
    GoRoute(
      path: '/laporan/statistik-pembayaran',
      builder: (c, s) => const StatistikPembayaranScreen(),
    ),
    GoRoute(
      path: '/laporan/proyeksi-arus-kas',
      builder: (c, s) => const ProyeksiArusKasScreen(),
    ),
    GoRoute(
      path: '/laporan/denda-terhindarkan',
      builder: (c, s) => const DendaTerhindarkanScreen(),
    ),
    GoRoute(
      path: '/laporan/kenaikan-tagihan',
      builder: (c, s) => const KenaikanTagihanScreen(),
    ),
    GoRoute(
      path: '/laporan/skor-disiplin',
      builder: (c, s) => const SkorDisiplinScreen(),
    ),
    GoRoute(
      path: '/uang/rekap-tahunan',
      builder: (c, s) => const RekapTahunanScreen(),
    ),
    GoRoute(
      path: '/uang/kas-informal',
      builder: (c, s) => const KasInformalScreen(),
    ),
    GoRoute(
      path: '/laporan/bulanan',
      builder: (c, s) => const LaporanBulananScreen(),
    ),
    // Kalender keuangan: semua kewajiban uang per tanggal (FR-73).
    GoRoute(
      path: '/kalender-keuangan',
      builder: (c, s) => const KalenderKeuanganScreen(),
    ),
    // Modul aksi & tujuan V2 (FR-78/79/80/83).
    GoRoute(
      path: '/aksi',
      builder: (c, s) => const AksiHubScreen(),
      routes: [
        GoRoute(path: 'tujuan', builder: (c, s) => const TujuanScreen()),
        GoRoute(path: 'tugas', builder: (c, s) => const TugasScreen()),
        GoRoute(
            path: 'kebiasaan', builder: (c, s) => const KebiasaanScreen()),
        GoRoute(
            path: 'perawatan', builder: (c, s) => const PerawatanScreen()),
        // FR-82 — puncak rantai rencana.
        GoRoute(path: 'visi', builder: (c, s) => const VisiScreen()),
      ],
    ),
    GoRoute(path: '/akun', builder: (c, s) => const AkunScreen()),
    GoRoute(path: '/peta-fitur', builder: (c, s) => const PetaFiturScreen()),
    GoRoute(
      path: '/akun/masuk',
      builder: (c, s) =>
          MasukScreen(mulaiDaftar: s.uri.queryParameters['daftar'] == '1'),
    ),
    // ── Batch 7: ritme hidup (FR-132/140/141/144/145) ───────────────────────
    // FR-132 — kalender keluarga (agenda semua anggota, warna per anggota).
    GoRoute(
      path: '/kalender-keluarga',
      builder: (c, s) => const KalenderKeluargaScreen(),
    ),
    // FR-140 — lini masa hidup (signature).
    GoRoute(
      path: '/lini-masa',
      builder: (c, s) => const LiniMasaScreen(),
    ),
    // FR-141 — analitik pribadi lintas modul.
    GoRoute(
      path: '/analitik',
      builder: (c, s) => const AnalitikScreen(),
    ),
    // FR-144 — tinjauan pekan.
    GoRoute(
      path: '/tinjauan-pekan',
      builder: (c, s) => const TinjauanPekanScreen(),
    ),
    // FR-142 — temuan pintar lintas modul.
    GoRoute(
      path: '/temuan-pintar',
      builder: (c, s) => const TemuanPintarScreen(),
    ),
    // FR-143 — ramalan saldo beberapa bulan (dengan rentang & asumsi).
    GoRoute(
      path: '/ramalan-saldo',
      builder: (c, s) => const RamalanSaldoScreen(),
    ),
    // FR-146 — tinjauan tahunan (butuh data ≥6 bulan).
    GoRoute(
      path: '/tinjauan-tahun',
      builder: (c, s) => const TinjauanTahunScreen(),
    ),
    // FR-84 — energi & jam produktif.
    GoRoute(
      path: '/kesehatan/energi',
      builder: (c, s) => const EnergiTidurScreen(),
    ),
    // FR-97 — rencana haji & umrah.
    GoRoute(
      path: '/ibadah/rencana',
      builder: (c, s) => const RencanaIbadahScreen(),
    ),
    // FR-134/135 — Travel OS: perjalanan + jurnal perjalanan.
    GoRoute(
      path: '/perjalanan',
      builder: (c, s) => const PerjalananScreen(),
    ),
    // FR-133 — kas & tanggung jawab rumah tangga.
    GoRoute(
      path: '/rumah-tangga',
      builder: (c, s) => const TanggungJawabScreen(),
    ),
    // FR-98 — arah kiblat & masjid terdekat.
    GoRoute(
      path: '/ibadah/kiblat',
      builder: (c, s) => const KiblatScreen(),
    ),
    // Batch 11 — FR-48 dana persiapan, FR-54 jadwal obat, FR-47 patungan,
    // FR-55 delegasi pengingat, FR-149 AI Copilot.
    GoRoute(
      path: '/laporan/dana-persiapan',
      builder: (c, s) => const DanaPersiapanScreen(),
    ),
    GoRoute(
      path: '/kesehatan/obat/jadwal',
      builder: (c, s) => const JadwalObatScreen(),
    ),
    GoRoute(
      path: '/patungan',
      builder: (c, s) => const PatunganScreen(),
    ),
    GoRoute(
      path: '/tagihan/delegasi',
      builder: (c, s) => const DelegasiScreen(),
    ),
    GoRoute(
      path: '/copilot',
      builder: (c, s) => const CopilotScreen(),
    ),
    // Batch 12 — FR-43 mode rumah tangga, FR-56 sub-akses keluarga,
    // FR-58 ucapkan/tulis (pemindai SMS bank sudah DIBUANG).
    GoRoute(
      path: '/rumah/mode-rumah-tangga',
      builder: (c, s) => const RumahTanggaScreen(),
    ),
    GoRoute(
      path: '/keluarga/sub-akses',
      builder: (c, s) => const SubAksesScreen(),
    ),
    GoRoute(
      path: '/suara',
      builder: (c, s) => const SuaraScreen(),
    ),
    // Batch 13 — FR-38 impor tagihan dari foto, FR-50 perluasan ke struk/nota.
    GoRoute(
      path: '/tagihan/impor-foto',
      builder: (c, s) => const ImporOcrScreen(),
    ),
    // FR-145 — laporan bulanan lintas pilar (signature).
    GoRoute(
      path: '/laporan-hidup',
      builder: (c, s) => const LaporanHidupScreen(),
    ),
    // FR-139 — pencarian satu pintu lintas modul.
    GoRoute(
      path: '/cari',
      builder: (c, s) => const PencarianScreen(),
    ),
    // FR-131 — anggota keluarga & tanggung jawab.
    GoRoute(
      path: '/keluarga',
      builder: (c, s) => const AnggotaScreen(),
    ),
    // SDD v19 Gelombang 3 — orang (CRM pribadi) & temuan pola.
    GoRoute(
      path: '/orang',
      builder: (c, s) => const OrangScreen(),
      routes: [
        GoRoute(
          path: ':id',
          builder: (c, s) => OrangDetailScreen(
            id: int.tryParse(s.pathParameters['id'] ?? '') ?? 0,
          ),
        ),
      ],
    ),
    GoRoute(
      path: '/temuan',
      builder: (c, s) => const TemuanKorelasiScreen(),
    ),
    // Modul kesehatan V2 (FR-101/102/103/106/111).
    GoRoute(
      path: '/kesehatan',
      builder: (c, s) => const KesehatanHubScreen(),
      routes: [
        // SDD v19 Gelombang 2 — empat pintu kesehatan baru.
        GoRoute(
          path: 'lab',
          builder: (c, s) => const LabScreen(),
          routes: [
            GoRoute(
              path: ':id/tren/:nama',
              builder: (c, s) => TrenAnalitScreen(
                id: int.tryParse(s.pathParameters['id'] ?? '') ?? 0,
                nama: Uri.decodeComponent(s.pathParameters['nama'] ?? ''),
              ),
            ),
            GoRoute(
              path: ':id',
              builder: (c, s) => LabDetailScreen(
                id: int.tryParse(s.pathParameters['id'] ?? '') ?? 0,
              ),
            ),
          ],
        ),
        GoRoute(
          path: 'gejala',
          builder: (c, s) => const GejalaScreen(),
        ),
        GoRoute(
          path: 'siklus',
          builder: (c, s) => const SiklusScreen(),
        ),
        GoRoute(
          path: 'vital',
          builder: (c, s) => const VitalScreen(),
        ),
        GoRoute(
          path: 'impor-health',
          builder: (c, s) => const ImporKesehatanScreen(),
        ),
        GoRoute(
          path: 'rekap-obat',
          builder: (c, s) => const RekapObatScreen(),
        ),
        GoRoute(
          path: 'kalori',
          builder: (c, s) => const KaloriScreen(),
        ),
        GoRoute(
          path: 'imunisasi',
          builder: (c, s) => const ImunisasiScreen(),
        ),
        GoRoute(
          path: 'tumbuh-kembang',
          builder: (c, s) => const TumbuhKembangScreen(),
        ),
        GoRoute(
          path: 'aktivitas',
          builder: (c, s) => const AktivitasScreen(),
        ),
        GoRoute(
          path: 'tidur',
          builder: (c, s) => const TidurScreen(),
        ),
        GoRoute(
          path: 'ukuran-tubuh',
          builder: (c, s) => const UkuranTubuhScreen(),
        ),
        GoRoute(
          path: 'jurnal-angka',
          builder: (c, s) => const JurnalAngkaScreen(),
        ),
        GoRoute(
          path: 'janji',
          builder: (c, s) => const JanjiScreen(),
        ),
        GoRoute(
          path: 'obat',
          builder: (c, s) => const ObatScreen(),
        ),
        GoRoute(
          path: 'air',
          builder: (c, s) => const AirScreen(),
        ),
        GoRoute(
          path: 'makan',
          builder: (c, s) => const MakanRingkasScreen(),
        ),
        GoRoute(
          path: 'suasana',
          builder: (c, s) => const SuasanaHatiScreen(),
        ),
        GoRoute(
          path: 'temuan',
          builder: (c, s) => const TemuanKesehatanScreen(),
        ),
        GoRoute(
          path: 'laporan-bulanan',
          builder: (c, s) => const LaporanKesehatanBulananScreen(),
        ),
        GoRoute(
          path: 'peringatan-dini',
          builder: (c, s) => const PeringatanDiniScreen(),
        ),
        GoRoute(
          path: 'kunjungan',
          builder: (c, s) => const KunjunganScreen(),
        ),
        GoRoute(
          path: 'profil-kesehatan',
          builder: (c, s) => const ProfilKesehatanScreen(),
        ),
        GoRoute(
          path: 'kartu-darurat',
          builder: (c, s) => const KartuDaruratScreen(),
        ),
        GoRoute(
          path: 'catatan-medis',
          builder: (c, s) => const CatatanMedisScreen(),
        ),
      ],
    ),
    GoRoute(
      path: '/kotak-masuk',
      builder: (c, s) => const KotakMasukScreen(),
    ),
    GoRoute(
      path: '/catatan-harian',
      builder: (c, s) => const CatatanHarianScreen(),
    ),
    GoRoute(
      path: '/pengetahuan',
      builder: (c, s) => const PengetahuanHubScreen(),
      routes: [
        GoRoute(
          path: 'catatan',
          builder: (c, s) => const CatatanScreen(),
        ),
        GoRoute(
          path: 'keputusan',
          builder: (c, s) => const KeputusanScreen(),
        ),
        GoRoute(
          path: 'ulangan',
          builder: (c, s) => const UlanganScreen(),
        ),
        GoRoute(
          path: 'bacaan',
          builder: (c, s) => const BacaanScreen(),
        ),
        GoRoute(
          path: 'pembelajaran',
          builder: (c, s) => const PembelajaranScreen(),
        ),
        GoRoute(
          path: 'tautan',
          builder: (c, s) => const TautanScreen(),
        ),
      ],
    ),
    GoRoute(
      path: '/ubah/:id',
      builder: (c, s) => HalamanJudul(
        judul: tr('Ubah Tagihan'),
        isi: FormTagihanScreen(id: int.parse(s.pathParameters['id']!)),
      ),
    ),
  ],
);

final appRouter = buatRouter();

/// Halaman dengan AppBar (untuk form & layar penuh).
class HalamanJudul extends StatelessWidget {
  const HalamanJudul({super.key, required this.judul, required this.isi});
  final String judul;
  final Widget isi;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(judul)),
        body: isi,
      );
}

/// Kerangka dengan navigasi bawah 5 tab (V1.5).
class KerangkaNavigasi extends StatelessWidget {
  const KerangkaNavigasi({super.key, required this.child});
  final Widget child;

  // Desain baru (§5): ikon Phosphor duotone, warnanya tetap per tab.
  static final _tab = [
    (path: '/today', label: tr('Hari Ini'), ikon: PhosphorIconsDuotone.sunHorizon, warna: Color(0xFFC2510C)),
    (path: '/uang', label: tr('Uang'), ikon: PhosphorIconsDuotone.wallet, warna: Color(0xFF047857)),
    (path: '/kerja', label: tr('Kerja'), ikon: PhosphorIconsDuotone.briefcase, warna: Color(0xFF1D4ED8)),
    (path: '/ibadah', label: tr('Ibadah'), ikon: PhosphorIconsDuotone.mosque, warna: Color(0xFF6D28D9)),
    (path: '/lainnya', label: tr('Lainnya'), ikon: PhosphorIconsDuotone.squaresFour, warna: Color(0xFFBE185D)),
  ];

  /// FR-152 — label tab mengikuti bahasa yang dipilih di Pengaturan.
  static String _labelTab(String indonesia) => switch (indonesia) {
        'Hari Ini' => tr('tab.hariIni'),
        'Uang' => tr('tab.uang'),
        'Kerja' => tr('tab.kerja'),
        'Ibadah' => tr('tab.ibadah'),
        'Lainnya' => tr('tab.lainnya'),
        _ => indonesia,
      };

  /// Layar lama tetap menyalakan tab induknya.
  static const _grup = <int, List<String>>{
    1: ['/uang', '/ringkasan', '/tagihan', '/kalender', '/ubah'],
    2: ['/kerja'],
    3: ['/ibadah'],
    4: [
      '/lainnya',
      '/pengaturan',
      '/pengingat',
      '/cadangan',
      '/audit',
      '/notifikasi',
      '/cari',
      '/aksi',
      '/kesehatan',
      '/dokumen',
      '/pengetahuan',
    ],
  };

  int _indeks(BuildContext context) {
    final lokasi = GoRouterState.of(context).uri.path;
    if (lokasi == '/' || lokasi.startsWith('/today') || lokasi.startsWith('/briefing')) {
      return 0;
    }
    for (final e in _grup.entries) {
      for (final p in e.value) {
        if (lokasi == p || lokasi.startsWith('$p/')) return e.key;
      }
    }
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final i = _indeks(context);
    return Scaffold(
      body: child,
      floatingActionButton: i == 1
          ? FloatingActionButton.extended(
              onPressed: () => context.push('/tambah'),
              backgroundColor: AppTema.zamrud,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: const BorderSide(color: AppTema.emasDiZamrud, width: 1.5),
              ),
              icon: const IkonDuo(PhosphorIconsDuotone.plus, ukuran: 20),
              label: Text(tr('Tagihan')),
            )
          : null,
      // Menu bawah (panduan §5): latar putih, garis atas, garis emas 3 dp di tab aktif.
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: AppTema.garis)),
        ),
        child: LayoutBuilder(
          builder: (context, batas) {
            final lebarTab = batas.maxWidth / _tab.length;
            return Stack(
              children: <Widget>[
                NavigationBar(
                  selectedIndex: i,
                  onDestinationSelected: (n) => context.go(_tab[n].path),
                  destinations: _tab
                      .map((t) => NavigationDestination(
                            icon: IkonDuo(t.ikon,
                                ukuran: 25, warna: t.warna, opasitasKedua: 0.2),
                            selectedIcon: IkonDuo(t.ikon,
                                ukuran: 25, warna: t.warna, opasitasKedua: 0.35),
                            label: _labelTab(t.label),
                          ))
                      .toList(),
                ),
                Positioned(
                  top: 0,
                  left: lebarTab * i,
                  width: lebarTab,
                  child: Container(
                    height: 3,
                    color: AppTema.emasGarisMenu,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
