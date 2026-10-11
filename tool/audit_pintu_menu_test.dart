/// ALAT AUDIT (dijalankan manual, BUKAN bagian suite harian).
///
/// Kenapa di `tool/` dan bukan `test/`: setiap butir membuka layar yang menahan
/// aliran data basis data; saat uji berakhir, penutupan aliran itu meninggalkan
/// timer 0-detik sehingga muncul kegagalan "Pending timers" yang BERGANTIAN
/// antar putaran (flaky). Hasil pemeriksaannya sendiri selalu bersih (tidak ada
/// pintu yang gagal membuka layar), jadi uji ini dijadikan alat audit manual.
///
/// Cara menjalankan:
///   flutter test tool/audit_pintu_menu_test.dart --reporter compact
///
///
/// Cara kerja: butir menu ditekan lewat router yang sama dengan di HP, lalu
/// DIPERIKSA LAYAR TUJUANNYA BENAR-BENAR TERBUKA (jenis widgetnya muncul).
/// Ini metode yang sahih di sini: model router aplikasi tidak mengubah
/// `currentConfiguration.uri` saat `context.push` (sudah dibuktikan lewat
/// diagnosa 11 Okt 2026), jadi memeriksa nama rute menghasilkan kegagalan
/// palsu — yang benar adalah memeriksa layarnya.
library;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:personal_life_os/app_router.dart';
import 'package:personal_life_os/core/providers/akun_providers.dart';
import 'package:personal_life_os/core/providers/app_providers.dart';
import 'package:personal_life_os/core/theme/app_tema.dart';
import 'package:personal_life_os/data/database/database.dart';
import 'package:personal_life_os/features/akun/akun_screen.dart';
import 'package:personal_life_os/features/cari/pencarian_screen.dart';
import 'package:personal_life_os/features/catatan_harian/catatan_harian_screen.dart';
import 'package:personal_life_os/features/dokumen/dokumen_screen.dart';
import 'package:personal_life_os/features/keluarga/anggota_screen.dart';
import 'package:personal_life_os/features/keluarga/kalender_keluarga_screen.dart';
import 'package:personal_life_os/features/keluarga/sub_akses_screen.dart';
import 'package:personal_life_os/features/keluarga/tanggung_jawab_screen.dart';
import 'package:personal_life_os/features/kesehatan/catatan_medis_screen.dart';
import 'package:personal_life_os/features/kesehatan/kesehatan_hub_screen.dart';
import 'package:personal_life_os/features/kesehatan/kunjungan_screen.dart';
import 'package:personal_life_os/features/kesehatan/peringatan_dini_screen.dart';
import 'package:personal_life_os/features/kesehatan/profil_kesehatan_screen.dart';
import 'package:personal_life_os/features/kotak_masuk/kotak_masuk_screen.dart';
import 'package:personal_life_os/features/laporan/dana_persiapan_screen.dart';
import 'package:personal_life_os/features/orang/orang_screen.dart';
import 'package:personal_life_os/features/pengaturan/backup_screen.dart';
import 'package:personal_life_os/features/pengaturan/pengaturan_screen.dart';
import 'package:personal_life_os/features/pengetahuan/bacaan_screen.dart';
import 'package:personal_life_os/features/pengetahuan/catatan_screen.dart';
import 'package:personal_life_os/features/pengetahuan/keputusan_screen.dart';
import 'package:personal_life_os/features/pengetahuan/pembelajaran_screen.dart';
import 'package:personal_life_os/features/pengetahuan/pengetahuan_hub_screen.dart';
import 'package:personal_life_os/features/pengetahuan/tautan_screen.dart';
import 'package:personal_life_os/features/pengetahuan/ulangan_screen.dart';
import 'package:personal_life_os/features/perjalanan/perjalanan_screen.dart';
import 'package:personal_life_os/features/peta_fitur/peta_fitur_screen.dart';
import 'package:personal_life_os/features/platform/audit_log_screen.dart';
import 'package:personal_life_os/features/platform/pusat_notifikasi_screen.dart';
import 'package:personal_life_os/features/pola/temuan_korelasi_screen.dart';
import 'package:personal_life_os/features/ritme/analitik_screen.dart';
import 'package:personal_life_os/features/ritme/copilot_screen.dart';
import 'package:personal_life_os/features/ritme/laporan_bulanan_screen.dart';
import 'package:personal_life_os/features/ritme/lini_masa_screen.dart';
import 'package:personal_life_os/features/ritme/ramalan_saldo_screen.dart';
import 'package:personal_life_os/features/ritme/temuan_pintar_screen.dart';
import 'package:personal_life_os/features/ritme/tinjauan_pekan_screen.dart';
import 'package:personal_life_os/features/ritme/tinjauan_tahun_screen.dart';
import 'package:personal_life_os/features/rumah/aset_fisik_screen.dart';
import 'package:personal_life_os/features/rumah/patungan_screen.dart';
import 'package:personal_life_os/features/rumah/rumah_tangga_screen.dart';
import 'package:personal_life_os/features/suara/suara_screen.dart';
import 'package:personal_life_os/features/tagihan/delegasi_screen.dart';
import 'package:personal_life_os/features/tagihan/impor_ocr_screen.dart';
/// (kunci tombol, rute tertulis di menu, kelas layar yang harus terbuka)
const List<(String, String, Type)> pintuMenu = <(String, String, Type)>[
  ('buka_cari', '/cari', PencarianScreen),
  ('buka_kotak_masuk', '/kotak-masuk', KotakMasukScreen),
  ('buka_suara', '/suara', SuaraScreen),
  ('buka_catatan_harian', '/catatan-harian', CatatanHarianScreen),
  ('buka_copilot', '/copilot', CopilotScreen),
  ('buka_impor_foto', '/tagihan/impor-foto', ImporOcrScreen),
  ('buka_aset', '/rumah/aset', RumahAsetScreen),
  ('buka_rumah_tangga', '/rumah-tangga', TanggungJawabScreen),
  ('buka_mode_rumah_tangga', '/rumah/mode-rumah-tangga', RumahTanggaScreen),
  ('buka_patungan', '/patungan', PatunganScreen),
  ('buka_dana_persiapan', '/laporan/dana-persiapan', DanaPersiapanScreen),
  ('buka_ramalan_saldo', '/ramalan-saldo', RamalanSaldoScreen),
  ('buka_delegasi', '/tagihan/delegasi', DelegasiScreen),
  ('buka_laporan_hidup', '/laporan-hidup', LaporanHidupScreen),
  ('buka_kalender_keluarga', '/kalender-keluarga', KalenderKeluargaScreen),
  ('buka_pengingat', '/pengingat', HalamanJudul),
  ('buka_notifikasi', '/notifikasi', PusatNotifikasiScreen),
  ('buka_kesehatan', '/kesehatan', KesehatanHubScreen),
  ('buka_profil_kesehatan', '/kesehatan/profil-kesehatan', ProfilKesehatanScreen),
  ('buka_catatan_medis', '/kesehatan/catatan-medis', CatatanMedisScreen),
  ('buka_peringatan_dini', '/kesehatan/peringatan-dini', PeringatanDiniScreen),
  ('buka_kunjungan', '/kesehatan/kunjungan', KunjunganScreen),
  ('buka_analitik', '/analitik', AnalitikScreen),
  ('buka_tinjauan_pekan', '/tinjauan-pekan', TinjauanPekanScreen),
  ('buka_tinjauan_tahun', '/tinjauan-tahun', TinjauanTahunScreen),
  ('buka_lini_masa', '/lini-masa', LiniMasaScreen),
  ('buka_temuan_pintar', '/temuan-pintar', TemuanPintarScreen),
  ('buka_temuan', '/temuan', TemuanKorelasiScreen),
  ('buka_pengetahuan', '/pengetahuan', PengetahuanHubScreen),
  ('buka_pengetahuan_catatan', '/pengetahuan/catatan', CatatanScreen),
  ('buka_pengetahuan_keputusan', '/pengetahuan/keputusan', KeputusanScreen),
  ('buka_pengetahuan_belajar', '/pengetahuan/pembelajaran', PembelajaranScreen),
  ('buka_pengetahuan_ulangan', '/pengetahuan/ulangan', UlanganScreen),
  ('buka_pengetahuan_bacaan', '/pengetahuan/bacaan', BacaanScreen),
  ('buka_pengetahuan_tautan', '/pengetahuan/tautan', TautanScreen),
  ('buka_keluarga', '/keluarga', AnggotaScreen),
  ('buka_orang', '/orang', OrangScreen),
  ('buka_sub_akses_keluarga', '/keluarga/sub-akses', SubAksesScreen),
  ('buka_dokumen', '/dokumen', DokumenScreen),
  ('buka_perjalanan', '/perjalanan', PerjalananScreen),
  ('buka_akun', '/akun', AkunScreen),
  ('buka_audit', '/audit', AuditLogScreen),
  ('buka_cadangan_lainnya', '/cadangan', BackupScreen),
  ('buka_pengaturan', '/pengaturan', PengaturanScreen),
  ('buka_peta_fitur', '/peta-fitur', PetaFiturScreen),
];

void main() {
  late AppDatabase db;

  // Layar seperti Pengaturan memakai nama bulan/hari bahasa Indonesia; tanpa ini
  // uji gagal dengan LocaleDataException (sebab di lingkungan uji, bukan di HP).
  setUpAll(() async => initializeDateFormatting('id_ID'));

  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() async => db.close());

  for (final (kunci, rute, layar) in pintuMenu) {
    testWidgets('$kunci membuka $rute', (t) async {
      final router = buatRouter(awal: '/lainnya');
      addTearDown(router.dispose);
      await t.pumpWidget(ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          sesiAkunProvider.overrideWith((ref) async => null),
        ],
        child: MaterialApp.router(
          theme: AppTema.terang(),
          routerConfig: router,
        ),
      ));
      // Pump tetap (bukan pumpAndSettle): layar menu ini menahan aliran data
      // basis data yang tidak pernah "tenang", dan pumpAndSettle membuat satu
      // uji butuh ~50 detik. Pump tetap jauh lebih cepat dan cukup.
      for (var i = 0; i < 4; i++) {
        await t.pump(const Duration(milliseconds: 120));
      }

      final target = find.byKey(Key(kunci));
      for (var i = 0; i < 25 && target.evaluate().isEmpty; i++) {
        await t.drag(find.byType(Scrollable).first, const Offset(0, -240));
        await t.pump(const Duration(milliseconds: 60));
      }
      expect(target, findsOneWidget, reason: 'butir $kunci tidak ada di menu •••');
      await t.ensureVisible(target);
      await t.pump(const Duration(milliseconds: 60));

      await t.tap(target);
      // Jangan pumpAndSettle di sini: sebagian layar punya animasi/penantian
      // yang tidak pernah tenang, sehingga uji menggantung. Cukup beri waktu
      // tetap supaya kerangka layar tujuan terbangun.
      for (var i = 0; i < 8; i++) {
        await t.pump(const Duration(milliseconds: 120));
      }

      expect(t.takeException(), isNull, reason: 'layar $rute melempar galat');
      expect(find.byType(layar), findsWidgets,
          reason: 'butir $kunci seharusnya membuka $layar ($rute)');

    });
  }
}
