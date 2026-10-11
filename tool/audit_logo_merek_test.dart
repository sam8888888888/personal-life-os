/// ALAT AUDIT (manual, BUKAN suite harian) — logo merek tampil di layar.
///
/// Kenapa di `tool/`: uji widget ini menahan aliran data pengaturan dan
/// meninggalkan Timer 0-detik saat uji berakhir → gagal "Pending timers" walau
/// semua asersi lulus. Uji ASET (berkasnya benar-benar dibundel) tetap ada di
/// suite harian: `test/v3_logo_merek_test.dart`.
///
/// Cara menjalankan:
///   flutter test tool/audit_logo_merek_test.dart --reporter expanded
library;

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:personal_life_os/core/providers/app_providers.dart';
import 'package:personal_life_os/data/database/database.dart';
import 'package:personal_life_os/features/pengaturan/pengaturan_screen.dart';

void main() {
  late AppDatabase db;

  setUpAll(() async => initializeDateFormatting('id_ID'));
  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() async => db.close());

  testWidgets('layar Pengaturan menampilkan logo merek', (t) async {
    // Pola penyiapan mengikuti uji mata uang yang sudah terbukti: ukuran 420x900
    // dan hanya databaseProvider yang di-override (menambah override lain membuat
    // layar gagal dibangun — pernah kejadian 11 Okt 2026).
    // Tinggi 3000: kartu "Tentang" (tempat logo) ada di BAWAH daftar, dan daftar
    // ini dibangun malas — dengan tinggi lebih, seluruh isi terbangun sekaligus.
    await t.binding.setSurfaceSize(const Size(420, 3000));
    addTearDown(() => t.binding.setSurfaceSize(null));

    await t.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: const MaterialApp(home: Scaffold(body: PengaturanScreen())),
    ));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }

    final logo = find.byWidgetPredicate((w) =>
        w is Image &&
        w.image is AssetImage &&
        (w.image as AssetImage).assetName == 'assets/logo/logo_lifeos.png');

    for (var i = 0; i < 30 && logo.evaluate().isEmpty; i++) {
      await t.drag(find.byType(Scrollable).last, const Offset(0, -240));
      await t.pump(const Duration(milliseconds: 80));
    }
    expect(logo, findsOneWidget,
        reason: 'logo merek wajib tampil di kartu Tentang');
    expect(t.takeException(), isNull);

    // Aliran data pengaturan meninggalkan Timer 0-detik yang HANYA berjalan di
    // waktu nyata; tanpa penguras ini uji gagal dengan "Pending timers" padahal
    // semua asersi di atas lulus (kebersihan uji, bukan kerusakan aplikasi).
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await t.pump(const Duration(milliseconds: 100));
  });
}
