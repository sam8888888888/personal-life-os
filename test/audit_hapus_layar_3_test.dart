/// AUDIT HAPUS LEWAT LAYAR — gelombang 3: modul Pengetahuan (FR-118…FR-123).
///
/// Setiap uji: isi satu baris lewat repository (bukan SQL mentah) → buka
/// layarnya lewat router sungguhan → tekan tombol hapus baris itu → pastikan
/// tabel Drift-nya benar-benar kosong.
///
/// Catatan pola: dua layar (catatan & keputusan) tidak punya tombol hapus
/// langsung — hapusnya lewat menu titik-tiga (`menu_catatan_<id>` /
/// `menu_keputusan_<id>`) lalu butir menu bernilai `hapus`. Layar tautan tidak
/// meminta konfirmasi; layar lain memakai dialog `konfirmasi_hapus`.
library;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:personal_life_os/app_router.dart';
import 'package:personal_life_os/core/laporan/pengetahuan_ringkas.dart';
import 'package:personal_life_os/core/providers/app_providers.dart';
import 'package:personal_life_os/core/theme/app_tema.dart';
import 'package:personal_life_os/data/database/database.dart';
import 'package:personal_life_os/data/repository/pengetahuan_repository.dart';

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

/// Layar yang tombol hapusnya ada di dalam menu titik-tiga: buka menunya dulu,
/// lalu tekan butir menu bernilai `hapus` (dicari lewat nilai, bukan teks,
/// supaya tidak bergantung pada bahasa terjemahan).
Future<void> tekanHapusLewatMenu(WidgetTester t, Key kunciMenu) async {
  final Finder menu = find.byKey(kunciMenu);
  expect(menu, findsOneWidget,
      reason: 'menu ${kunciMenu.toString()} tidak ada');
  await t.ensureVisible(menu);
  await t.pump();
  await t.tap(menu);
  await t.pump();
  await t.pump(const Duration(milliseconds: 300));

  final Finder butir = find.byWidgetPredicate(
    (Widget w) => w is PopupMenuItem && w.value == 'hapus',
  );
  expect(butir, findsOneWidget, reason: 'butir menu "hapus" tidak ada');
  await t.tap(butir);
  await t.pump();
  await t.pump(const Duration(milliseconds: 300));

  final Finder konfirmasi = find.byKey(const Key('konfirmasi_hapus'));
  if (konfirmasi.evaluate().isNotEmpty) {
    await t.tap(konfirmasi.first);
  }
  await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 600)));
  await t.pump();
  await t.pump(const Duration(milliseconds: 200));
  expect(t.takeException(), isNull, reason: 'galat saat menekan $kunciMenu');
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

  testWidgets('hapus catatan pengetahuan', (t) async {
    await t.binding.setSurfaceSize(const Size(420, 4000));
    final PengetahuanRepository repo = PengetahuanRepository(db);
    final int id = await repo.simpanCatatan(
        judul: 'Catatan uji', isi: 'Isi catatan uji', sekarang: sekarang);

    await bukaLayar(t, db, '/pengetahuan/catatan');
    // Hapus catatan ada di menu titik-tiga kartu catatan.
    await tekanHapusLewatMenu(t, Key('menu_catatan_$id'));

    expect(await db.select(db.catatanPengetahuan).get(), isEmpty);
    await tutup(t);
    await t.binding.setSurfaceSize(null);
  });

  testWidgets('hapus keputusan', (t) async {
    await t.binding.setSurfaceSize(const Size(420, 4000));
    final PengetahuanRepository repo = PengetahuanRepository(db);
    final int id = await repo.simpanKeputusan(
        judul: 'Keputusan uji', diputuskanPada: sekarang, sekarang: sekarang);

    await bukaLayar(t, db, '/pengetahuan/keputusan');
    // Hapus keputusan ada di menu titik-tiga kartu keputusan.
    await tekanHapusLewatMenu(t, Key('menu_keputusan_$id'));

    expect(await db.select(db.keputusan).get(), isEmpty);
    await tutup(t);
    await t.binding.setSurfaceSize(null);
  });

  testWidgets('hapus pembelajaran', (t) async {
    await t.binding.setSurfaceSize(const Size(420, 4000));
    final PengetahuanRepository repo = PengetahuanRepository(db);
    final int id = await repo.simpanPembelajaran(
        topik: 'Topik uji', menit: 30, tanggal: sekarang, sekarang: sekarang);

    await bukaLayar(t, db, '/pengetahuan/pembelajaran');
    await tekanHapus(t, Key('hapus_pembelajaran_$id'));

    expect(await db.select(db.pembelajaran).get(), isEmpty);
    await tutup(t);
    await t.binding.setSurfaceSize(null);
  });

  testWidgets('hapus kartu ulangan', (t) async {
    await t.binding.setSurfaceSize(const Size(420, 4000));
    final PengetahuanRepository repo = PengetahuanRepository(db);
    final int id = await repo.simpanKartu(
        pertanyaan: 'Apa itu nisab?', jawaban: '85 gram emas', sekarang: sekarang);

    await bukaLayar(t, db, '/pengetahuan/ulangan');
    await tekanHapus(t, Key('hapus_kartu_$id'));

    expect(await db.select(db.kartuUlangan).get(), isEmpty);
    await tutup(t);
    await t.binding.setSurfaceSize(null);
  });

  testWidgets('hapus bacaan', (t) async {
    await t.binding.setSurfaceSize(const Size(420, 4000));
    final PengetahuanRepository repo = PengetahuanRepository(db);
    final int id = await repo.simpanBacaan(
        judul: 'Buku uji', penulis: 'Penulis uji', sekarang: sekarang);

    await bukaLayar(t, db, '/pengetahuan/bacaan');
    await tekanHapus(t, Key('hapus_bacaan_$id'));

    expect(await db.select(db.bacaan).get(), isEmpty);
    await tutup(t);
    await t.binding.setSurfaceSize(null);
  });

  testWidgets('hapus tautan butir', (t) async {
    await t.binding.setSurfaceSize(const Size(420, 4000));
    final PengetahuanRepository repo = PengetahuanRepository(db);
    final int idCatatan = await repo.simpanCatatan(
        judul: 'Catatan tautan', isi: 'Isi tautan', sekarang: sekarang);
    final int idBacaan = await repo.simpanBacaan(
        judul: 'Bacaan tautan', sekarang: sekarang);
    final bool tersimpan = await repo.simpanTautan(
      BarisTautan(
        jenisA: 'catatan',
        idA: idCatatan,
        judulA: 'Catatan tautan',
        jenisB: 'bacaan',
        idB: idBacaan,
        judulB: 'Bacaan tautan',
      ),
      sekarang: sekarang,
    );
    expect(tersimpan, isTrue, reason: 'tautan uji harus tersimpan dulu');

    await bukaLayar(t, db, '/pengetahuan/tautan');
    // Kunci hapus memakai id kedua butir (tanpa konfirmasi dialog).
    await tekanHapus(t, Key('hapus_tautan_${idCatatan}_$idBacaan'));

    expect(await db.select(db.tautanPengetahuan).get(), isEmpty,
        reason: 'tautan harus terhapus dari tabel');
    // Butir yang ditautkan tidak ikut terhapus.
    expect(await db.select(db.catatanPengetahuan).get(), hasLength(1));
    expect(await db.select(db.bacaan).get(), hasLength(1));
    await tutup(t);
    await t.binding.setSurfaceSize(null);
  });
}
