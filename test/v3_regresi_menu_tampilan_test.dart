import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_life_os/app_router.dart';
import 'package:personal_life_os/core/providers/akun_providers.dart';
import 'package:personal_life_os/core/providers/app_providers.dart';
import 'package:personal_life_os/data/database/database.dart';
import 'package:personal_life_os/core/theme/app_tema.dart';
import 'package:personal_life_os/features/hari_ini/lainnya_data.dart';

import 'bantuan_lainnya.dart';

void main() {
  /// Daftar ••• kini 8 kelompok / 45 butir dan dibangun malas (lazy), jadi butir
  /// yang diperiksa harus digulirkan dulu. Urutan pemeriksaan sengaja menuruni
  /// daftar (atas → bawah) karena pembantu ini hanya menggulir satu arah.
  Future<void> gulirKe(WidgetTester t, Key key) async {
    final target = find.byKey(key);
    for (var i = 0; i < 40 && target.evaluate().isEmpty; i++) {
      await t.drag(find.byType(Scrollable).first, const Offset(0, -240));
      await t.pump(const Duration(milliseconds: 100));
    }
    await t.ensureVisible(target);
    await t.pump(const Duration(milliseconds: 100));
  }
  testWidgets('Semua Fitur terbuka dari menu Lainnya', (tester) async {
    final router = buatRouter(awal: '/lainnya');
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sesiAkunProvider.overrideWith((ref) async => null)],
        child: MaterialApp.router(
          theme: AppTema.terang(),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await bukaMenuLainnya(tester, 'buka_peta_fitur');

    expect(find.byKey(const Key('peta_ringkas')), findsOneWidget);
    expect(find.text('Semua Fitur'), findsOneWidget);
    router.dispose();
  });

  testWidgets('Akun & Sinkron terbuka dari menu Lainnya', (tester) async {
    final router = buatRouter(awal: '/lainnya');
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sesiAkunProvider.overrideWith((ref) async => null)],
        child: MaterialApp.router(
          theme: AppTema.terang(),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await bukaMenuLainnya(tester, 'buka_akun');

    expect(find.text('Akun & Sinkron'), findsOneWidget);
    expect(find.text('Belum masuk'), findsOneWidget);
    router.dispose();
  });

  testWidgets('menu Lainnya merapikan subjudul dan memberi petunjuk gulir', (
    tester,
  ) async {
    final router = buatRouter(awal: '/lainnya');
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sesiAkunProvider.overrideWith((ref) async => null)],
        child: MaterialApp.router(
          theme: AppTema.terang(),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(Scrollbar), findsWidgets);

    // Desain baru (§7): setiap baris menu tinggal di layar kategorinya sendiri.
    // Yang dijaga tetap sama: keterangan 1 baris dan tinggi semua baris sama
    // di dalam satu layar.
    for (final KategoriLainnya k in kategoriLainnya) {
      await bukaKategoriLainnya(tester, k.nama);
      double? tinggiReferensi;
      for (final ButirLainnya b in k.butir) {
        await gulirKeMenuLainnya(tester, b.kunci);
        expect(find.byKey(Key(b.kunci)), findsOneWidget, reason: b.kunci);
        final List<Text> teks = tester
            .widgetList<Text>(find.descendant(
                of: find.byKey(Key(b.kunci)), matching: find.byType(Text)))
            .toList();
        expect(teks.last.maxLines, 1, reason: b.kunci);
        final double tinggi = tester.getSize(find.byKey(Key(b.kunci))).height;
        tinggiReferensi ??= tinggi;
        expect(tinggi, tinggiReferensi, reason: 'tinggi menu ${b.kunci}');
      }
      router.go('/lainnya');
      await tester.pumpAndSettle();
    }
    router.dispose();
  });

  testWidgets('Ringkasan pagi bisa digulir pada layar pendek tanpa overflow', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 600));
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final router = buatRouter(awal: '/briefing');

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: MaterialApp.router(
          theme: AppTema.terang(),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Ringkasan pagi'), findsOneWidget);
    expect(find.byType(Scrollbar), findsWidgets);
    final Finder adhkar = find.byKey(const ValueKey('adhkar_ayat_kursi'));
    await tester.ensureVisible(adhkar);
    await tester.pumpAndSettle();
    expect(adhkar, findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    await db.close();
    router.dispose();
    await tester.binding.setSurfaceSize(null);
  });
}
