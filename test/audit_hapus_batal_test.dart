/// AUDIT HAPUS — tombol "Batal" pada dialog konfirmasi tidak boleh menghapus.
///
/// Melengkapi uji hapus: sesudah dialog konfirmasi terbuka, menekan "Batal"
/// harus membiarkan barisnya tetap ada.
library;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:personal_life_os/core/providers/app_providers.dart';
import 'package:personal_life_os/core/theme/app_tema.dart';
import 'package:personal_life_os/data/database/database.dart';
import 'package:personal_life_os/data/repository/aksi_repository.dart';
import 'package:personal_life_os/features/aksi/tujuan_screen.dart';

void main() {
  late AppDatabase db;

  setUpAll(() async {
    await initializeDateFormatting('id_ID');
    await initializeDateFormatting('ms_MY');
    await initializeDateFormatting('en_US');
  });

  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() async => db.close());

  testWidgets('tekan "Batal" pada dialog hapus tujuan tidak menghapus',
      (t) async {
    await t.binding.setSurfaceSize(const Size(420, 3000));
    final AksiRepository repo = AksiRepository(db);
    final TujuanData tujuan = await repo.simpanTujuan(nama: 'Tujuan Uji');

    await t.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: MaterialApp(
        theme: AppTema.terang(),
        home: const TujuanScreen(),
      ),
    ));
    await t.pump();
    await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 500)));
    await t.pump();
    await t.pump(const Duration(milliseconds: 200));

    final Finder tombol = find.byKey(Key('hapus_tujuan_${tujuan.id}'));
    expect(tombol, findsOneWidget, reason: 'tombol hapus tujuan tidak ada');
    await t.ensureVisible(tombol);
    await t.pump();
    await t.tap(tombol);
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));

    final Finder batal = find.byKey(const Key('batal_hapus_tujuan'));
    expect(batal, findsOneWidget, reason: 'dialog konfirmasi tidak muncul');
    await t.tap(batal);
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));

    expect(await db.select(db.tujuan).get(), hasLength(1),
        reason: 'menekan Batal justru menghapus tujuannya');
    expect(t.takeException(), isNull);

    await t.pump(const Duration(seconds: 5));
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(milliseconds: 50));
    await t.binding.setSurfaceSize(null);
  });

  testWidgets('tekan "Batal" pada dialog hapus proyek tidak menghapus',
      (t) async {
    await t.binding.setSurfaceSize(const Size(420, 3000));
    final AksiRepository repo = AksiRepository(db);
    final TujuanData tujuan = await repo.simpanTujuan(nama: 'Tujuan Uji');
    final ProyekData proyek =
        await repo.simpanProyek(tujuanId: tujuan.id, nama: 'Proyek Uji');

    await t.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: MaterialApp(
        theme: AppTema.terang(),
        home: const TujuanScreen(),
      ),
    ));
    await t.pump();
    await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 500)));
    await t.pump();
    await t.pump(const Duration(milliseconds: 200));

    // Proyek dibuka dari layar Tujuan.
    final Finder buka = find.byKey(Key('buka_proyek_${tujuan.id}'));
    expect(buka, findsOneWidget, reason: 'tombol proyek tujuan tidak ada');
    await t.ensureVisible(buka);
    await t.pump();
    await t.tap(buka);
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));

    final Finder tombol = find.byKey(Key('hapus_proyek_${proyek.id}'));
    expect(tombol, findsOneWidget, reason: 'tombol hapus proyek tidak ada');
    await t.ensureVisible(tombol);
    await t.pump();
    await t.tap(tombol);
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));

    final Finder batal = find.byKey(const Key('batal_hapus_proyek'));
    expect(batal, findsOneWidget, reason: 'dialog konfirmasi tidak muncul');
    await t.tap(batal);
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));

    expect(await db.select(db.proyek).get(), hasLength(1),
        reason: 'menekan Batal justru menghapus proyeknya');
    expect(t.takeException(), isNull);

    await t.pump(const Duration(seconds: 5));
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(milliseconds: 50));
    await t.binding.setSurfaceSize(null);
  });
}
