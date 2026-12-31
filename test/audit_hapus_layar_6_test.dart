/// AUDIT HAPUS — aset kekayaan lewat FORM (Key 'hapus_aset_form').
///
/// Alur: /uang/kekayaan → ketuk baris aset (`aset_<id>`) → form ubah →
/// tekan "Hapus aset ini" → dialog "Hapus aset ini?" (FilledButton tanpa Key)
/// → tabel `aset` harus kosong.
library;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:personal_life_os/app_router.dart';
import 'package:personal_life_os/core/providers/app_providers.dart';
import 'package:personal_life_os/core/theme/app_tema.dart';
import 'package:personal_life_os/data/database/database.dart';
import 'package:personal_life_os/data/repository/aset_repository.dart';

void main() {
  late AppDatabase db;

  setUpAll(() async {
    await initializeDateFormatting('id_ID');
    await initializeDateFormatting('ms_MY');
    await initializeDateFormatting('en_US');
  });

  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() async => db.close());

  testWidgets('hapus aset kekayaan dari form ubah', (t) async {
    await t.binding.setSurfaceSize(const Size(420, 4000));
    final AsetData aset = await AsetRepository(db).tambahAset(
      nama: 'Reksa Dana Uji',
      nilaiAwalSen: 500000,
    );

    final GoRouter router = buatRouter(awal: '/uang/kekayaan');
    addTearDown(router.dispose);

    await t.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: MaterialApp.router(
        theme: AppTema.terang(),
        routerConfig: router,
      ),
    ));
    await t.pump();
    await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 600)));
    await t.pump();
    await t.pump(const Duration(milliseconds: 200));

    // Buka form ubah aset.
    final Finder baris = find.byKey(Key('aset_${aset.id}'));
    expect(baris, findsOneWidget, reason: 'baris aset tidak tampil');
    await t.ensureVisible(baris);
    await t.pump();
    await t.tap(baris);
    await t.pumpAndSettle();

    final Finder tombolHapus = find.byKey(const Key('hapus_aset_form'));
    expect(tombolHapus, findsOneWidget, reason: 'tombol hapus aset tidak ada');
    await t.ensureVisible(tombolHapus);
    await t.pump();
    await t.tap(tombolHapus);
    await t.pumpAndSettle();

    // Dialog konfirmasi punya tombol "Hapus" (FilledButton) tanpa Key.
    final Finder ya = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(FilledButton),
    );
    expect(ya, findsWidgets, reason: 'dialog konfirmasi tidak muncul');
    await t.tap(ya.first);
    await t.pump();
    await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 600)));
    await t.pumpAndSettle();

    expect(await db.select(db.aset).get(), isEmpty,
        reason: 'aset masih ada setelah dihapus dari form');
    expect(t.takeException(), isNull);

    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(milliseconds: 50));
    await t.binding.setSurfaceSize(null);
  });
}
