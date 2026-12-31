/// AUDIT HAPUS LEWAT LAYAR — gelombang 2 (12 Jan 2027).
///
/// Setiap uji: isi satu baris lewat repository (bukan SQL mentah) → buka
/// layarnya lewat router sungguhan → tekan tombol hapus baris itu → pastikan
/// tabelnya benar-benar kosong.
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
import 'package:personal_life_os/data/repository/ibadah_lanjutan_repository.dart';
import 'package:personal_life_os/data/repository/kesehatan_repository.dart';
import 'package:personal_life_os/data/repository/kesehatan_ringkas_repository.dart';
import 'package:personal_life_os/data/repository/obat_repository.dart';

Future<void> bukaLayar(WidgetTester t, AppDatabase db, String rute) async {
  final GoRouter router = buatRouter(awal: rute);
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
}

Future<void> tekanHapus(WidgetTester t, Key kunci) async {
  final Finder f = find.byKey(kunci);
  expect(f, findsOneWidget, reason: 'tombol ${kunci.toString()} tidak ada');
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await t.pump();
  await t.pump(const Duration(milliseconds: 300));
  // Sebagian layar minta konfirmasi dulu (dialog 'Hapus?').
  final Finder konfirmasi = find.byKey(const Key('konfirmasi_hapus'));
  if (konfirmasi.evaluate().isNotEmpty) {
    await t.tap(konfirmasi.first);
  }
  await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 600)));
  await t.pump();
  await t.pump(const Duration(milliseconds: 200));
  expect(t.takeException(), isNull, reason: 'galat saat menekan $kunci');
}

Future<void> tutup(WidgetTester t) async {
  await t.pumpWidget(const SizedBox.shrink());
  await t.pump(const Duration(milliseconds: 50));
}

void main() {
  late AppDatabase db;
  final DateTime sekarang = DateTime.now();

  setUpAll(() async {
    await initializeDateFormatting('id_ID');
    await initializeDateFormatting('ms_MY');
    await initializeDateFormatting('en_US');
  });

  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() async => db.close());

  testWidgets('hapus puasa', (t) async {
    await t.binding.setSurfaceSize(const Size(420, 4000));
    final IbadahLanjutanRepository repo = IbadahLanjutanRepository(db);
    await repo.simpanPuasa(tanggal: sekarang, jenis: JenisPuasa.sunnah);
    final int id = (await db.select(db.logPuasa).get()).single.id;

    await bukaLayar(t, db, '/ibadah/puasa');
    await tekanHapus(t, Key('hapus_puasa_$id'));

    expect(await db.select(db.logPuasa).get(), isEmpty);
    await tutup(t);
    await t.binding.setSurfaceSize(null);
  });

  testWidgets('hapus quran', (t) async {
    await t.binding.setSurfaceSize(const Size(420, 4000));
    final IbadahLanjutanRepository repo = IbadahLanjutanRepository(db);
    await repo.tambahQuran(
        tanggal: sekarang, jenis: JenisQuran.baca, jumlah: 1);
    final int id = (await db.select(db.logQuran).get()).single.id;

    await bukaLayar(t, db, '/ibadah/quran');
    await tekanHapus(t, Key('hapus_quran_$id'));

    expect(await db.select(db.logQuran).get(), isEmpty);
    await tutup(t);
    await t.binding.setSurfaceSize(null);
  });

  testWidgets('hapus dzikir', (t) async {
    await t.binding.setSurfaceSize(const Size(420, 4000));
    final IbadahLanjutanRepository repo = IbadahLanjutanRepository(db);
    await repo.catatDzikir(
        tanggal: sekarang, jenis: JenisDzikir.pagi, nama: 'Pagi');
    final int id = (await db.select(db.logDzikir).get()).single.id;

    await bukaLayar(t, db, '/ibadah/dzikir');
    await tekanHapus(t, Key('hapus_dzikir_$id'));

    expect(await db.select(db.logDzikir).get(), isEmpty);
    await tutup(t);
    await t.binding.setSurfaceSize(null);
  });

  testWidgets('hapus suasana hati', (t) async {
    await t.binding.setSurfaceSize(const Size(420, 4000));
    final KesehatanRingkasRepository repo = KesehatanRingkasRepository(db);
    final int id = await repo.simpanSuasana(skor: 4, waktu: sekarang);

    await bukaLayar(t, db, '/kesehatan/suasana');
    await tekanHapus(t, Key('hapus_suasana_$id'));

    expect(await db.select(db.suasanaHati).get(), isEmpty);
    await tutup(t);
    await t.binding.setSurfaceSize(null);
  });

  testWidgets('hapus catatan makan', (t) async {
    await t.binding.setSurfaceSize(const Size(420, 4000));
    final KesehatanRingkasRepository repo = KesehatanRingkasRepository(db);
    final int id = await repo.simpanMakan(
        jenis: 'sarapan', isi: 'Nasi uduk', waktu: sekarang);

    await bukaLayar(t, db, '/kesehatan/makan');
    await tekanHapus(t, Key('hapus_makan_$id'));

    expect(await db.select(db.catatanMakan).get(), isEmpty);
    await tutup(t);
    await t.binding.setSurfaceSize(null);
  });

  testWidgets('hapus ukuran tubuh', (t) async {
    await t.binding.setSurfaceSize(const Size(420, 4000));
    final KesehatanRepository repo = KesehatanRepository(db);
    await repo.catatUkuran(jenis: 'Berat', nilai: 70, tanggal: sekarang);
    final int id = (await db.select(db.ukuranTubuh).get()).single.id;

    await bukaLayar(t, db, '/kesehatan/ukuran-tubuh');
    await tekanHapus(t, Key('hapus_ukuran_$id'));

    expect(await db.select(db.ukuranTubuh).get(), isEmpty);
    await tutup(t);
    await t.binding.setSurfaceSize(null);
  });

  testWidgets('hapus aktivitas', (t) async {
    await t.binding.setSurfaceSize(const Size(420, 4000));
    final KesehatanRepository repo = KesehatanRepository(db);
    await repo.catatAktivitas(jenis: 'Jalan kaki', durasiMenit: 30);
    final int id = (await db.select(db.aktivitas).get()).single.id;

    await bukaLayar(t, db, '/kesehatan/aktivitas');
    await tekanHapus(t, Key('hapus_aktivitas_$id'));

    expect(await db.select(db.aktivitas).get(), isEmpty);
    await tutup(t);
    await t.binding.setSurfaceSize(null);
  });

  testWidgets('hapus obat', (t) async {
    await t.binding.setSurfaceSize(const Size(420, 4000));
    final ObatRepository repo = ObatRepository(db);
    final ObatData obat = await repo.tambahObat(nama: 'Obat Uji');
    await bukaLayar(t, db, '/kesehatan/obat');
    await tekanHapus(t, Key('hapus_obat_${obat.id}'));

    expect(await db.select(db.obat).get(), isEmpty);
    await tutup(t);
    await t.binding.setSurfaceSize(null);
  });
}