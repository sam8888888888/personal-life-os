/// AUDIT HAPUS LEWAT LAYAR — gelombang 4 (modul Aksi, Perjalanan, Rumah/Aset).
///
/// Setiap uji: isi satu baris lewat repository (bukan SQL mentah) → buka
/// layarnya lewat router sungguhan → tekan tombol hapus baris itu → pastikan
/// tabelnya benar-benar kosong.
///
/// Catatan rute (dibaca dari lib/app_router.dart):
/// * Proyek tidak punya rute sendiri — dibuka dari layar Tujuan lewat tombol
///   `buka_proyek_<id>`, jadi uji proyek menapaki '/aksi/tujuan' lebih dulu.
/// * Rincian perjalanan (`detail_prj_hapus`) dan Jurnal perjalanan
///   (`jurnal_hapus_<id>`) juga tanpa rute — dibuka dari '/perjalanan'
///   (kartu `perjalanan_<id>`) lalu `detail_prj_jurnal`.
/// * Dialog konfirmasi rincian perjalanan & jurnal TIDAK punya kunci, jadi
///   tombol FilledButton di dalam AlertDialog ditekan lewat pencarian widget.
library;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:personal_life_os/app_router.dart';
import 'package:personal_life_os/core/perjalanan/perjalanan.dart';
import 'package:personal_life_os/core/providers/app_providers.dart';
import 'package:personal_life_os/core/rumah/aset_fisik.dart';
import 'package:personal_life_os/core/theme/app_tema.dart';
import 'package:personal_life_os/data/database/database.dart';
import 'package:personal_life_os/data/repository/aksi_repository.dart';
import 'package:personal_life_os/data/repository/jurnal_perjalanan_repository.dart';
import 'package:personal_life_os/data/repository/perjalanan_repository.dart';
import 'package:personal_life_os/data/repository/rumah_repository.dart';
import 'package:personal_life_os/data/repository/visi_repository.dart';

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

/// Tekan satu tombol navigasi/dorong layar turunan lalu tunggu tenang.
Future<void> tekanTombol(WidgetTester t, Key kunci) async {
  final Finder f = find.byKey(kunci);
  expect(f, findsOneWidget, reason: 'tombol ${kunci.toString()} tidak ada');
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await t.pump();
  await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 600)));
  await t.pump();
  await t.pump(const Duration(milliseconds: 200));
  expect(t.takeException(), isNull, reason: 'galat saat membuka $kunci');
}

/// Tekan tombol hapus [kunci], lalu (bila muncul) setujui dialognya.
///
/// [konfirmasi] = kunci tombol setuju yang khas layar itu. Bila tidak ada,
/// dicari `konfirmasi_hapus` umum; bila dialognya tidak memakai kunci sama
/// sekali (rincian & jurnal perjalanan), tombol FilledButton di dalam
/// AlertDialog yang ditekan.
Future<void> tekanHapus(
  WidgetTester t,
  Key kunci, {
  List<Key> konfirmasi = const <Key>[],
}) async {
  final Finder f = find.byKey(kunci);
  expect(f, findsOneWidget, reason: 'tombol ${kunci.toString()} tidak ada');
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await t.pump();
  await t.pump(const Duration(milliseconds: 300));

  bool sudahDitekan = false;
  for (final Key k in <Key>[...konfirmasi, const Key('konfirmasi_hapus')]) {
    final Finder kf = find.byKey(k);
    if (kf.evaluate().isNotEmpty) {
      await t.tap(kf.first);
      sudahDitekan = true;
      break;
    }
  }
  if (!sudahDitekan) {
    final Finder dialog = find.byType(AlertDialog);
    if (dialog.evaluate().isNotEmpty) {
      final Finder setuju = find.descendant(
        of: dialog.first,
        matching: find.byWidgetPredicate((Widget w) => w is FilledButton),
      );
      if (setuju.evaluate().isNotEmpty) {
        await t.tap(setuju.first);
      }
    }
  }

  await t.pump();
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

  // ── modul Aksi ───────────────────────────────────────────────────────────

  testWidgets('hapus proyek', (t) async {
    await t.binding.setSurfaceSize(const Size(420, 4000));
    final AksiRepository repo = AksiRepository(db);
    final TujuanData tj = await repo.simpanTujuan(nama: 'Tujuan Uji');
    final ProyekData pr = await repo.simpanProyek(
      nama: 'Proyek Uji',
      tujuanId: tj.id,
    );

    // Proyek tidak punya rute sendiri: dibuka dari layar Tujuan.
    await bukaLayar(t, db, '/aksi/tujuan');
    await tekanTombol(t, Key('buka_proyek_${tj.id}'));
    await tekanHapus(t, Key('hapus_proyek_${pr.id}'),
        konfirmasi: const <Key>[Key('konfirmasi_hapus_proyek')]);

    expect(await db.select(db.proyek).get(), isEmpty);
    await t.binding.setSurfaceSize(null);
    await tutup(t);
  });

  testWidgets('hapus tujuan', (t) async {
    await t.binding.setSurfaceSize(const Size(420, 4000));
    final AksiRepository repo = AksiRepository(db);
    final TujuanData tj = await repo.simpanTujuan(nama: 'Tujuan Uji');

    await bukaLayar(t, db, '/aksi/tujuan');
    await tekanHapus(t, Key('hapus_tujuan_${tj.id}'),
        konfirmasi: const <Key>[Key('konfirmasi_hapus_tujuan')]);

    expect(await db.select(db.tujuan).get(), isEmpty);
    await t.binding.setSurfaceSize(null);
    await tutup(t);
  });

  testWidgets('hapus visi', (t) async {
    await t.binding.setSurfaceSize(const Size(420, 4000));
    final VisiRepository repo = VisiRepository(db);
    final VisiData v = await repo.simpanVisi(nama: 'Visi Uji');

    await bukaLayar(t, db, '/aksi/visi');
    await tekanHapus(t, Key('hapus_visi_${v.id}'),
        konfirmasi: const <Key>[Key('konfirmasi_hapus_visi')]);

    expect(await db.select(db.visi).get(), isEmpty);
    await t.binding.setSurfaceSize(null);
    await tutup(t);
  });

  testWidgets('hapus area visi', (t) async {
    await t.binding.setSurfaceSize(const Size(420, 4000));
    final VisiRepository repo = VisiRepository(db);
    final VisiData v = await repo.simpanVisi(nama: 'Visi Uji');
    final AreaHidupData a = await repo.simpanArea(nama: 'Area Uji', visiId: v.id);

    await bukaLayar(t, db, '/aksi/visi');
    await tekanHapus(t, Key('hapus_area_${a.id}'),
        konfirmasi: const <Key>[Key('konfirmasi_hapus_area')]);

    expect(await db.select(db.areaHidup).get(), isEmpty);
    await t.binding.setSurfaceSize(null);
    await tutup(t);
  });

  // ── modul Perjalanan ─────────────────────────────────────────────────────

  testWidgets('hapus perjalanan dari layar rincian', (t) async {
    await t.binding.setSurfaceSize(const Size(420, 4000));
    final PerjalananRepository repo = PerjalananRepository(db);
    final int id = await repo.tambah(
      nama: 'Ke Bandung',
      tujuan: 'Bandung',
      mulai: sekarang,
      sampai: sekarang.add(const Duration(days: 2)),
    );

    // Rincian perjalanan bukan rute: dibuka dari kartu di '/perjalanan'.
    await bukaLayar(t, db, '/perjalanan');
    await tekanTombol(t, Key('perjalanan_$id'));
    await tekanHapus(t, const Key('detail_prj_hapus'));

    expect(await db.select(db.perjalanan).get(), isEmpty);
    await t.binding.setSurfaceSize(null);
    await tutup(t);
  });

  testWidgets('hapus barang bawaan perjalanan', (t) async {
    await t.binding.setSurfaceSize(const Size(420, 4000));
    final PerjalananRepository repo = PerjalananRepository(db);
    final int id = await repo.tambah(
      nama: 'Ke Bandung',
      tujuan: 'Bandung',
      mulai: sekarang,
      sampai: sekarang.add(const Duration(days: 2)),
    );
    final PerjalananData prj = (await db.select(db.perjalanan).get()).single;
    await repo.tambahItem(
      perjalananUid: prj.uid!,
      jenis: JenisItemPerjalanan.bawaan,
      judul: 'Sikat gigi',
    );
    final int itemId = (await db.select(db.itemPerjalanan).get()).single.id;

    await bukaLayar(t, db, '/perjalanan');
    await tekanTombol(t, Key('perjalanan_$id'));
    await tekanHapus(t, Key('item_hapus_$itemId'));

    expect(await db.select(db.itemPerjalanan).get(), isEmpty);
    await t.binding.setSurfaceSize(null);
    await tutup(t);
  });

  testWidgets('hapus catatan jurnal perjalanan', (t) async {
    await t.binding.setSurfaceSize(const Size(420, 4000));
    final PerjalananRepository repo = PerjalananRepository(db);
    final int id = await repo.tambah(
      nama: 'Ke Bandung',
      tujuan: 'Bandung',
      mulai: sekarang,
      sampai: sekarang.add(const Duration(days: 2)),
    );
    final PerjalananData prj = (await db.select(db.perjalanan).get()).single;
    final JurnalPerjalananRepository jurnal = JurnalPerjalananRepository(db);
    final int catatanId = await jurnal.tambah(
      perjalananUid: prj.uid!,
      idPerjalanan: prj.idPerjalanan,
      tanggal: sekarang,
      judul: 'Hari pertama',
    );

    await bukaLayar(t, db, '/perjalanan');
    await tekanTombol(t, Key('perjalanan_$id'));
    await tekanTombol(t, const Key('detail_prj_jurnal'));
    await tekanHapus(t, Key('jurnal_hapus_$catatanId'));

    expect(await db.select(db.catatanPerjalanan).get(), isEmpty);
    await t.binding.setSurfaceSize(null);
    await tutup(t);
  });

  // ── modul Rumah / aset fisik ─────────────────────────────────────────────

  testWidgets('hapus jadwal perawatan aset', (t) async {
    await t.binding.setSurfaceSize(const Size(420, 4000));
    final RumahRepository repo = RumahRepository(db);
    final AsetData aset = await repo.simpanAsetFisik(
      nama: 'Laptop Uji',
      jenis: JenisAsetFisik.perangkat,
    );
    final PerawatanData jadwal = await repo.tambahJadwalAset(
      asetId: aset.id,
      nama: 'Ganti pasta termal',
    );

    await bukaLayar(t, db, '/rumah/aset/${aset.id}');
    await tekanHapus(t, Key('jadwal_hapus_${jadwal.id}'));

    // Tabel perawatan sudah berisi jadwal bawaan aplikasi — yang diperiksa
    // hanya baris milik aset ini.
    final List<PerawatanData> sisa = await (db.select(db.perawatan)
          ..where((x) => x.id.equals(jadwal.id)))
        .get();
    expect(sisa, isEmpty);
    await t.binding.setSurfaceSize(null);
    await tutup(t);
  });

  testWidgets('hapus riwayat perbaikan aset', (t) async {
    await t.binding.setSurfaceSize(const Size(420, 4000));
    final RumahRepository repo = RumahRepository(db);
    final AsetData aset = await repo.simpanAsetFisik(
      nama: 'Laptop Uji',
      jenis: JenisAsetFisik.perangkat,
    );
    final RiwayatPerawatanAsetData riwayat = await repo.tambahRiwayat(
      asetId: aset.id,
      uraian: 'Servis kipas',
      tanggal: sekarang,
      biayaSen: 150000,
    );

    await bukaLayar(t, db, '/rumah/aset/${aset.id}');
    await tekanHapus(t, Key('riwayat_hapus_${riwayat.id}'));

    expect(await db.select(db.riwayatPerawatanAset).get(), isEmpty);
    await t.binding.setSurfaceSize(null);
    await tutup(t);
  });
}
