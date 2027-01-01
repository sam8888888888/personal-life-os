/// Rekap jadwal minum obat: hitungan apa adanya + layarnya.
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
import 'package:personal_life_os/data/repository/obat_repository.dart';

late AppDatabase db;
late ObatRepository repo;

/// 3 hari ke belakang dari [hariIni]: 2 jadwal/hari → 6 jadwal.
Future<void> _isi({required DateTime hariIni}) async {
  final obat = await repo.tambahObat(
    nama: 'Vitamin D',
    jamMinum: const <String>['08:00', '20:00'],
    mulai: hariIni.subtract(const Duration(days: 10)),
  );
  // Hari -2: dua-duanya diminum. Hari -1: satu diminum, satu ditunda.
  // Hari ini: satu dilewati, satu belum tercatat.
  await repo.catatMinum(
      obatId: obat.id, waktuRencana: DateTime(hariIni.year, hariIni.month, hariIni.day - 2, 8));
  await repo.catatMinum(
      obatId: obat.id, waktuRencana: DateTime(hariIni.year, hariIni.month, hariIni.day - 2, 20));
  await repo.catatMinum(
      obatId: obat.id, waktuRencana: DateTime(hariIni.year, hariIni.month, hariIni.day - 1, 8));
  await repo.catatMinum(
    obatId: obat.id,
    waktuRencana: DateTime(hariIni.year, hariIni.month, hariIni.day - 1, 20),
    status: StatusMinum.ditunda,
  );
  await repo.catatMinum(
    obatId: obat.id,
    waktuRencana: DateTime(hariIni.year, hariIni.month, hariIni.day, 8),
    status: StatusMinum.dilewati,
  );
}

Future<void> buka(WidgetTester t) async {
  await t.binding.setSurfaceSize(const Size(420, 1200));
  final GoRouter router = buatRouter(awal: '/kesehatan/rekap-obat');
  addTearDown(router.dispose);
  await t.pumpWidget(ProviderScope(
    overrides: [databaseProvider.overrideWithValue(db)],
    child: MaterialApp.router(theme: AppTema.terang(), routerConfig: router),
  ));
  await t.pump();
  await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
  await t.pump();
  await t.pump(const Duration(milliseconds: 200));
}

Future<void> tenang(WidgetTester t) async {
  await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
  await t.pump();
  await t.pump(const Duration(milliseconds: 200));
}

Future<void> tutup(WidgetTester t) async {
  await t.pump(const Duration(seconds: 5));
  await t.pumpWidget(const SizedBox.shrink());
  await t.pump(const Duration(milliseconds: 50));
  await t.binding.setSurfaceSize(null);
}

void main() {
  final hariIni = DateTime(2026, 10, 12);

  setUpAll(() async {
    await initializeDateFormatting('id_ID');
    await initializeDateFormatting('ms_MY');
    await initializeDateFormatting('en_US');
  });

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    repo = ObatRepository(db, jamSekarang: () => DateTime(2026, 10, 12, 9));
  });

  tearDown(() async => db.close());

  test('rekapMinum menghitung diminum/ditunda/dilewati/belum apa adanya',
      () async {
    await _isi(hariIni: hariIni);

    final r = await repo.rekapMinum(hari: 3, sampai: hariIni);
    expect(r.hari, 3);
    expect(r.jadwal, 6);
    expect(r.diminum, 3);
    expect(r.ditunda, 1);
    expect(r.dilewati, 1);
    expect(r.belum, 1);
    expect(r.persenDiminum!.round(), 50);
    expect(r.adaJadwal, isTrue);

    expect(r.perObat, hasLength(1));
    final o = r.perObat.first;
    expect(o.nama, 'Vitamin D');
    expect(o.jadwal, 6);
    expect(o.diminum, 3);
    expect(o.ditunda, 1);
    expect(o.dilewati, 1);
    expect(o.belum, 1);
    expect(o.persenDiminum!.round(), 50);
  });

  test('rekapMinum satu hari saja tidak menghitung hari lain', () async {
    await _isi(hariIni: hariIni);
    final r = await repo.rekapMinum(hari: 1, sampai: hariIni);
    expect(r.jadwal, 2);
    expect(r.diminum, 0);
    expect(r.dilewati, 1);
    expect(r.belum, 1);
  });

  test('rekapMinum tanpa obat → kosong, persen null', () async {
    final r = await repo.rekapMinum(hari: 7, sampai: hariIni);
    expect(r.jadwal, 0);
    expect(r.adaJadwal, isFalse);
    expect(r.persenDiminum, isNull);
    expect(r.perObat, isEmpty);
  });

  testWidgets('layar rekap menampilkan angka & rinciannya', (t) async {
    await t.runAsync(() async {
      await _isi(hariIni: DateTime.now());
    });
    await buka(t);
    expect(find.byKey(const Key('rekap_total_teks')), findsOneWidget);
    expect(find.byKey(const Key('rekap_rinci')), findsOneWidget);
    // 14 jadwal dalam 7 hari × 2 jadwal/hari.
    expect(find.textContaining('dari 14 jadwal tercatat diminum'), findsOneWidget);
    expect(find.textContaining('Ditunda 1 · Dilewati 1 · Belum tercatat'), findsOneWidget);
    expect(find.byKey(const Key('rekap_rinci')), findsOneWidget);
    expect(find.text('Vitamin D'), findsOneWidget);
    expect(t.takeException(), isNull);
    await tutup(t);
  });

  testWidgets('ganti ke 30 hari mengganti hitungan', (t) async {
    await t.runAsync(() async {
      await _isi(hariIni: DateTime.now());
    });
    await buka(t);
    expect(find.textContaining('dari 14 jadwal'), findsOneWidget);

    await t.tap(find.byKey(const Key('rekap_30')));
    await t.pump();
    await tenang(t);

    // 30 hari × 2 jadwal/hari, obat mulai 10 hari lalu → 11 hari × 2 = 22.
    expect(find.textContaining('dari 22 jadwal'), findsOneWidget);
    expect(t.takeException(), isNull);
    await tutup(t);
  });

  testWidgets('tanpa jadwal obat: tampil pesan kosong', (t) async {
    await buka(t);
    expect(find.byKey(const Key('rekap_kosong')), findsOneWidget);
    expect(find.text('Belum ada jadwal obat pada rentang ini.'), findsOneWidget);
    expect(t.takeException(), isNull);
    await tutup(t);
  });
}
