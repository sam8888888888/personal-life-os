/// Layar Gula darah & tekanan darah: catat, ubah, hapus, target, HbA1c.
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
import 'package:personal_life_os/data/repository/pengaturan_repository.dart';
import 'package:personal_life_os/data/repository/vital_repository.dart';

late AppDatabase db;
late VitalRepository repo;

Future<void> buka(WidgetTester t) async {
  await t.binding.setSurfaceSize(const Size(420, 3000));
  final GoRouter router = buatRouter(awal: '/kesehatan/vital');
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
    repo = VitalRepository(db, PengaturanRepository(db));
  });

  tearDown(() async => db.close());

  testWidgets('catat gula darah dengan konteks puasa → masuk riwayat',
      (t) async {
    await buka(t);
    expect(find.byKey(const Key('gula_kosong')), findsOneWidget);

    await t.tap(find.byKey(const Key('tambah_gula')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    await t.enterText(find.byKey(const Key('gula_nilai')), '150');
    await t.pump();
    await t.tap(find.byKey(const Key('gula_konteks_Puasa')));
    await t.pump();
    await t.tap(find.byKey(const Key('simpan_gula')));
    await t.pump();
    await tenang(t);

    final List<CatatanKesehatanData> daftar = await repo.daftarGula();
    expect(daftar, hasLength(1));
    expect(daftar.first.nilai, 150);
    expect(daftar.first.konteks, 'Puasa');
    // 150 di atas batas puasa bawaan 130 → belum masuk rentang.
    expect(find.textContaining('0%'), findsWidgets);
    expect(t.takeException(), isNull);
    await tutup(t);
  });

  testWidgets('ubah target membuat bacaan masuk rentang', (t) async {
    await repo.tambahGula(nilai: 150, waktu: DateTime.now(), konteks: 'Puasa');
    await buka(t);

    await t.tap(find.byKey(const Key('atur_target')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    await t.enterText(find.byKey(const Key('target_puasa_maks')), '160');
    await t.pump();
    await t.tap(find.byKey(const Key('simpan_target')));
    await t.pump();
    await tenang(t);

    expect((await repo.bacaTarget()).gulaPuasaMaks, 160);
    expect(find.textContaining('100%'), findsWidgets);
    expect(t.takeException(), isNull);
    await tutup(t);
  });

  testWidgets('tab tekanan darah: catat 120/80 lalu masuk rentang', (t) async {
    await buka(t);
    await t.tap(find.text('Tekanan darah').first);
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('ringkas_tensi')), findsOneWidget,
        reason: 'tab tekanan darah tidak terbuka');

    // Layar uji 3000px membuat FAB tertutup area gulir; perkecil dulu supaya
    // tombol benar-benar kena ketuk.
    await t.binding.setSurfaceSize(const Size(420, 700));
    await t.pump();
    await t.pump(const Duration(milliseconds: 200));
    expect(find.text('Catat tekanan darah'), findsOneWidget,
        reason: 'tombol FAB tensi tidak berubah label');
    await t.tap(find.text('Catat tekanan darah'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    expect(find.byType(AlertDialog), findsOneWidget,
        reason: 'dialog tensi tidak terbuka (galat: ${t.takeException()})');
    expect(find.byKey(const Key('tensi_sistolik')), findsOneWidget,
        reason: 'kolom sistolik tidak ada di dialog');
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    await t.enterText(find.byKey(const Key('tensi_sistolik')), '120');
    await t.enterText(find.byKey(const Key('tensi_diastolik')), '80');
    await t.pump();
    await t.tap(find.byKey(const Key('simpan_tensi')));
    await t.pump();
    await tenang(t);

    final List<CatatanKesehatanData> tensi = await repo.daftarTensi();
    expect(tensi, hasLength(1));
    expect(tensi.first.nilai, 120);
    expect(tensi.first.nilaiKedua, 80);
    expect(find.textContaining('100%'), findsWidgets);
    expect(t.takeException(), isNull);
    await tutup(t);
  });

  testWidgets('HbA1c tersimpan & tampil sebagai bacaan terakhir', (t) async {
    await buka(t);
    await t.tap(find.byKey(const Key('tambah_hba1c')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    await t.enterText(find.byKey(const Key('hba1c_nilai')), '6.5');
    await t.pump();
    await t.tap(find.byKey(const Key('simpan_hba1c')));
    await t.pump();
    await tenang(t);

    final List<CatatanKesehatanData> h = await repo.daftarHba1c();
    expect(h, hasLength(1));
    expect(h.first.nilai, 6.5);
    expect(find.textContaining('6.5'), findsWidgets);
    expect(t.takeException(), isNull);
    await tutup(t);
  });

  testWidgets('hapus bacaan gula darah', (t) async {
    final CatatanKesehatanData c =
        await repo.tambahGula(nilai: 110, waktu: DateTime.now());
    await buka(t);
    expect(find.byKey(Key('gula_${c.id}')), findsOneWidget);

    await t.tap(find.byKey(Key('hapus_gula_${c.id}')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.byKey(const Key('konfirmasi_hapus_vital')));
    await t.pump();
    await tenang(t);

    expect(await repo.daftarGula(), isEmpty);
    expect(find.byKey(const Key('gula_kosong')), findsOneWidget);
    expect(t.takeException(), isNull);
    await tutup(t);
  });
}
