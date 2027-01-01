/// Layar Impor dari Health Connect (memakai Health Connect tiruan).
library;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:personal_life_os/app_router.dart';
import 'package:personal_life_os/core/kesehatan/health_connect.dart';
import 'package:personal_life_os/core/providers/app_providers.dart';
import 'package:personal_life_os/core/theme/app_tema.dart';
import 'package:personal_life_os/core/utils/waktu.dart';
import 'package:personal_life_os/data/database/database.dart';
import 'package:personal_life_os/features/kesehatan/provider_kesehatan.dart';

late AppDatabase db;
late _HCpalsu _palsu;

/// Health Connect tiruan: menjawab seperti kanal Android, tanpa HP.
class _HCpalsu extends HealthConnect {
  _HCpalsu({this.tersedia = true, this.diberi = 3});

  final bool tersedia;
  int diberi;
  int kaliMinta = 0;
  int kaliBaca = 0;

  @override
  Future<StatusKesehatan> status() async => StatusKesehatan(
        kode: tersedia ? hcTersedia : hcTidakTersedia,
        tersedia: tersedia,
      );

  @override
  Future<List<String>> izinDiberikan() async =>
      List<String>.generate(diberi, (i) => 'izin_$i');

  @override
  Future<List<String>> mintaIzin() async {
    kaliMinta++;
    diberi = 3;
    return List<String>.generate(3, (i) => 'izin_$i');
  }

  @override
  Future<HasilBacaKesehatan> baca({
    required DateTime sejak,
    required DateTime sampai,
  }) async {
    kaliBaca++;
    final kemarin = sampai.subtract(const Duration(days: 1));
    final duaHari = sampai.subtract(const Duration(days: 2));
    final awal = DateTime(kemarin.year, kemarin.month, kemarin.day);
    final awal2 = DateTime(duaHari.year, duaHari.month, duaHari.day);
    final malam = DateTime(awal2.year, awal2.month, awal2.day, 23, 0);
    final pagi = DateTime(awal.year, awal.month, awal.day, 6, 0);
    return HasilBacaKesehatan(
      tersedia: true,
      langkah: <BacaanLangkah>[
        BacaanLangkah(tanggal: awal, jumlah: 5432),
        BacaanLangkah(tanggal: awal2, jumlah: 7001),
      ],
      detak: <BacaanDetak>[BacaanDetak(tanggal: awal, rerata: 72.4)],
      tidur: <SesiTidur>[
        SesiTidur(tanggal: awal, mulai: malam, selesai: pagi),
      ],
    );
  }
}

Future<void> buka(WidgetTester t) async {
  await t.binding.setSurfaceSize(const Size(420, 1400));
  final GoRouter router = buatRouter(awal: '/kesehatan/impor-health');
  addTearDown(router.dispose);
  await t.pumpWidget(ProviderScope(
    overrides: [
      databaseProvider.overrideWithValue(db),
      healthConnectProvider.overrideWithValue(_palsu),
    ],
    child: MaterialApp.router(theme: AppTema.terang(), routerConfig: router),
  ));
  await t.pump();
  await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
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
  setUpAll(() async {
    await initializeDateFormatting('id_ID');
    await initializeDateFormatting('ms_MY');
    await initializeDateFormatting('en_US');
    pakaiSumberWaktu(() => DateTime(2026, 10, 12, 9, 0));
  });

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    _palsu = _HCpalsu();
  });

  tearDown(() async {
    await db.close();
  });

  tearDownAll(pakaiWaktuAsli);

  testWidgets('HP tanpa Health Connect: status jujur, tombol impor mati',
      (t) async {
    _palsu = _HCpalsu(tersedia: false);
    await buka(t);
    expect(find.byKey(const Key('status_hc_teks')), findsOneWidget);
    expect(find.text('Health Connect tidak ada di HP ini.'), findsOneWidget);
    final tombol = t.widget<FilledButton>(find.byKey(const Key('minta_izin')));
    expect(tombol.onPressed, isNull);
    final impor = t.widget<OutlinedButton>(find.byKey(const Key('impor_sekarang')));
    expect(impor.onPressed, isNull);
    expect(t.takeException(), isNull);
    await tutup(t);
  });

  testWidgets('izin 1 dari 3 → tekan Izinkan akses → jadi 3 dari 3', (t) async {
    _palsu = _HCpalsu(diberi: 1);
    await buka(t);
    expect(find.textContaining('1 dari 3'), findsOneWidget);

    await t.tap(find.byKey(const Key('minta_izin')));
    await t.pump();
    await tenang(t);

    expect(_palsu.kaliMinta, 1);
    expect(find.textContaining('3 dari 3'), findsOneWidget);
    expect(t.takeException(), isNull);
    await tutup(t);
  });

  testWidgets('Impor sekarang menyimpan langkah, detak, tidur & tampil ringkas',
      (t) async {
    await buka(t);
    await t.tap(find.byKey(const Key('impor_sekarang')));
    await t.pump();
    await tenang(t);

    expect(_palsu.kaliBaca, 1);
    expect(find.byKey(const Key('ringkas_impor')), findsOneWidget);
    expect(find.textContaining('Langkah kaki: 2 hari baru'), findsOneWidget);
    expect(find.textContaining('Detak jantung: 1 hari baru'), findsOneWidget);
    expect(find.textContaining('Tidur: 1 malam baru'), findsOneWidget);

    final ukuran = await db.select(db.ukuranTubuh).get();
    expect(ukuran.where((e) => e.jenis == 'langkah').length, 2);
    expect(ukuran.where((e) => e.jenis == 'detak_harian').length, 1);
    final tidur = await db.select(db.tidur).get();
    expect(tidur, hasLength(1));
    expect(tidur.first.durasiMenit, 420);
    expect(t.takeException(), isNull);
    await tutup(t);
  });

  testWidgets('Impor dua kali: kedua kalinya tidak ada data baru', (t) async {
    await buka(t);
    await t.tap(find.byKey(const Key('impor_sekarang')));
    await t.pump();
    await tenang(t);
    expect(find.textContaining('2 hari baru'), findsOneWidget);

    await t.tap(find.byKey(const Key('impor_sekarang')));
    await t.pump();
    await tenang(t);

    expect(_palsu.kaliBaca, 2);
    expect(find.text('Tidak ada data baru untuk disimpan'), findsOneWidget);
    expect(await db.select(db.ukuranTubuh).get(), hasLength(3));
    expect(await db.select(db.tidur).get(), hasLength(1));
    expect(t.takeException(), isNull);
    await tutup(t);
  });
}
