/// Layar Siklus haid: catat, ubah, hapus, kalender.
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
import 'package:personal_life_os/data/repository/siklus_repository.dart';

late AppDatabase db;
late SiklusRepository repo;

Future<void> buka(WidgetTester t) async {
  await t.binding.setSurfaceSize(const Size(420, 3000));
  final GoRouter router = buatRouter(awal: '/kesehatan/siklus');
  addTearDown(router.dispose);
  await t.pumpWidget(ProviderScope(
    overrides: [databaseProvider.overrideWithValue(db)],
    child: MaterialApp.router(theme: AppTema.terang(), routerConfig: router),
  ));
  await t.pump();
  await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 600)));
  await t.pump();
  await t.pump(const Duration(milliseconds: 300));
}

Future<void> tenang(WidgetTester t) async {
  await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
  await t.pump();
  await t.pump(const Duration(milliseconds: 300));
}

Future<void> tutup(WidgetTester t) async {
  await t.pump(const Duration(seconds: 5));
  await t.pumpWidget(const SizedBox.shrink());
  await t.pump(const Duration(milliseconds: 50));
  await t.binding.setSurfaceSize(null);
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID');
    await initializeDateFormatting('ms_MY');
    await initializeDateFormatting('en_US');
  });

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    repo = SiklusRepository(db);
  });

  tearDown(() async => db.close());

  testWidgets('catat haid lewat dialog: tersimpan & status jadi sedang haid',
      (t) async {
    await buka(t);
    expect(find.byKey(const Key('siklus_kosong')), findsOneWidget);

    await t.tap(find.byKey(const Key('tambah_siklus')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.byKey(const Key('simpan_siklus')));
    await t.pump();
    await tenang(t);

    final List<CatatanSiklusData> daftar = await repo.daftar();
    expect(daftar, hasLength(1));
    final DateTime k = DateTime.now();
    expect(daftar.first.mulai.year, k.year);
    expect(daftar.first.mulai.month, k.month);
    expect(daftar.first.mulai.day, k.day);
    expect(find.textContaining('hari ke-1'), findsOneWidget);
    expect(t.takeException(), isNull);
    await tutup(t);
  });

  testWidgets('ubah catatan: aliran & gejala ikut tersimpan', (t) async {
    final CatatanSiklusData c =
        await repo.tambah(mulai: DateTime.now());
    await buka(t);

    await t.tap(find.byKey(Key('ubah_siklus_${c.id}')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.byKey(const Key('siklus_aliran_Ringan')));
    await t.pump();
    await t.tap(find.byKey(const Key('siklus_gejala_Kram')));
    await t.pump();
    await t.tap(find.byKey(const Key('simpan_siklus')));
    await t.pump();
    await tenang(t);

    final CatatanSiklusData sesudah = (await repo.satu(c.id))!;
    expect(sesudah.aliran, 'Ringan');
    expect(sesudah.gejala, contains('Kram'));
    expect(t.takeException(), isNull);
    await tutup(t);
  });

  testWidgets('hapus catatan haid: hilang dari daftar & kalender', (t) async {
    final CatatanSiklusData c =
        await repo.tambah(mulai: DateTime.now());
    await buka(t);
    expect(find.byKey(Key('siklus_${c.id}')), findsOneWidget);

    await t.tap(find.byKey(Key('hapus_siklus_${c.id}')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.byKey(const Key('konfirmasi_hapus_siklus')));
    await t.pump();
    await tenang(t);

    expect(await repo.daftar(), isEmpty);
    expect(find.byKey(const Key('siklus_kosong')), findsOneWidget);
    expect(t.takeException(), isNull);
    await tutup(t);
  });

  testWidgets('kalender menandai hari haid & bulan bisa digeser', (t) async {
    final DateTime hariIni = DateTime.now();
    await repo.tambah(mulai: hariIni, selesai: hariIni.add(const Duration(days: 2)));
    await buka(t);

    final String kunci = 'kal_${hariIni.year}-'
        '${hariIni.month.toString().padLeft(2, '0')}-'
        '${hariIni.day.toString().padLeft(2, '0')}';
    expect(find.byKey(Key(kunci)), findsOneWidget);

    final Finder judul = find.byKey(const Key('judul_bulan'));
    final String sebelum = (t.widget(judul) as Text).data!;
    await t.tap(find.byKey(const Key('bulan_sesudah')));
    await t.pump();
    expect((t.widget(judul) as Text).data, isNot(sebelum));
    await tutup(t);
  });
}
