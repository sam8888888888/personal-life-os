/// AUDIT CRUD OBAT — ubah obat + kelola jam minum (tambah / matikan / hapus).
///
/// Celah yang ditutup: dulu jam minum hanya bisa diisi saat obat dibuat dan
/// tidak bisa diubah atau dihapus; obat pun tidak bisa diedit.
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

Future<void> bukaObat(WidgetTester t) async {
  await t.binding.setSurfaceSize(const Size(420, 3000));
  final GoRouter router = buatRouter(awal: '/kesehatan/obat');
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
    repo = ObatRepository(db);
  });

  tearDown(() async => db.close());

  testWidgets('ubah obat: nama, dosis, jumlah, satuan tersimpan', (t) async {
    final ObatData obat = await repo.tambahObat(
      nama: 'Vitamin D',
      dosisTeks: '1000 IU',
      satuan: 'kapsul',
      jamMinum: const ['08:00'],
    );
    await bukaObat(t);

    final Finder tombol = find.byKey(Key('ubah_obat_${obat.id}'));
    expect(tombol, findsOneWidget, reason: 'tombol ubah obat tidak ada');
    await t.ensureVisible(tombol);
    await t.pump();
    await t.tap(tombol);
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));

    await t.enterText(find.byKey(const Key('ubah_nama_obat')), 'Vitamin D3');
    await t.enterText(find.byKey(const Key('ubah_jumlah_obat')), '2');
    await t.enterText(find.byKey(const Key('ubah_satuan_obat')), 'tablet');
    await t.pump();
    await t.tap(find.byKey(const Key('simpan_ubah_obat')));
    await t.pump();
    await tenang(t);

    final ObatData sesudah = (await repo.obatSatu(obat.id))!;
    expect(sesudah.nama, 'Vitamin D3');
    expect(sesudah.jumlahPerMinum, 2);
    expect(sesudah.satuan, 'tablet');
    expect(sesudah.dosisTeks, '1000 IU', reason: 'dosis tidak boleh hilang');
    expect(t.takeException(), isNull);

    await tutup(t);
  });

  testWidgets('atur jam minum: tambah lalu hapus satu jam', (t) async {
    final ObatData obat = await repo.tambahObat(
      nama: 'Amlodipine',
      jamMinum: const ['08:00'],
    );
    await bukaObat(t);

    final Finder atur = find.byKey(Key('atur_jam_${obat.id}'));
    expect(atur, findsOneWidget, reason: 'tombol atur jam minum tidak ada');
    await t.ensureVisible(atur);
    await t.pump();
    await t.tap(atur);
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));

    // Tambah jam 20:00.
    await t.enterText(find.byKey(const Key('jam_baru_obat')), '20:00');
    await t.pump();
    await t.tap(find.byKey(const Key('tambah_jam_obat')));
    await t.pump();
    await tenang(t);

    List<JadwalObatData> jadwal = await repo.jadwalObat(obat.id, aktifSaja: false);
    expect(jadwal.map((j) => j.jam), contains('20:00'),
        reason: 'jam 20:00 tidak tersimpan');
    expect(jadwal.length, 2);

    // Hapus jam 08:00 lewat tombol sampah di barisnya.
    final JadwalObatData pagi = jadwal.firstWhere((j) => j.jam == '08:00');
    final Finder hapus = find.byKey(Key('hapus_jam_${pagi.id}'));
    expect(hapus, findsOneWidget, reason: 'tombol hapus jam tidak ada');
    await t.ensureVisible(hapus);
    await t.pump();
    await t.tap(hapus);
    await t.pump();
    await tenang(t);

    jadwal = await repo.jadwalObat(obat.id, aktifSaja: false);
    expect(jadwal.map((j) => j.jam), isNot(contains('08:00')),
        reason: 'jam 08:00 masih ada setelah dihapus');
    expect(jadwal.length, 1);
    expect(t.takeException(), isNull);

    await t.tap(find.byKey(const Key('tutup_atur_jam')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    await tutup(t);
  });

  testWidgets('saklar jam minum menonaktifkan satu jam saja', (t) async {
    final ObatData obat = await repo.tambahObat(
      nama: 'Metformin',
      jamMinum: const ['07:00', '19:00'],
    );
    await bukaObat(t);

    final Finder atur = find.byKey(Key('atur_jam_${obat.id}'));
    await t.ensureVisible(atur);
    await t.pump();
    await t.tap(atur);
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));

    final List<JadwalObatData> jadwal =
        await repo.jadwalObat(obat.id, aktifSaja: false);
    final JadwalObatData malam = jadwal.firstWhere((j) => j.jam == '19:00');
    final Finder saklar = find.byKey(Key('jam_aktif_${malam.id}'));
    expect(saklar, findsOneWidget);
    await t.tap(saklar);
    await t.pump();
    await tenang(t);

    final List<JadwalObatData> sesudah =
        await repo.jadwalObat(obat.id, aktifSaja: false);
    expect(sesudah.firstWhere((j) => j.jam == '19:00').aktif, isFalse);
    expect(sesudah.firstWhere((j) => j.jam == '07:00').aktif, isTrue);
    expect(t.takeException(), isNull);

    await t.tap(find.byKey(const Key('tutup_atur_jam')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    await tutup(t);
  });
}
