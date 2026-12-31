/// AUDIT HAPUS LEWAT LAYAR — gelombang 5 (31 Des 2026).
///
/// Sembilan tombol hapus yang tersisa. Setiap uji: isi satu baris lewat
/// repository (bukan SQL mentah) → buka layarnya lewat router sungguhan →
/// tekan tombol hapus baris itu → pastikan barisnya benar-benar hilang dari
/// basis data.
///
/// Dua layar menyimpan datanya di tabel `pengaturan` (bukan tabel sendiri):
///   * kurs mata uang → satu JSON di kunci `kurs_manual` (lihat [TabelKurs]);
///   * kunci API Copilot → kunci `copilot.kunci` selama brankas Keystore tidak
///     tersedia (lihat `PenyimpanRahasia`).
/// Keduanya dibuktikan lewat repository yang sama dengan yang dipakai layar.
library;

import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:personal_life_os/app_router.dart';
import 'package:personal_life_os/core/ibadah/rencana_ibadah.dart';
import 'package:personal_life_os/core/laporan/kurs.dart';
import 'package:personal_life_os/core/platform/brankas_rahasia.dart';
import 'package:personal_life_os/core/providers/app_providers.dart';
import 'package:personal_life_os/core/theme/app_tema.dart';
import 'package:personal_life_os/data/database/database.dart';
import 'package:personal_life_os/data/model/enums.dart';
import 'package:personal_life_os/data/repository/copilot_repository.dart';
import 'package:personal_life_os/data/repository/dana_persiapan_repository.dart';
import 'package:personal_life_os/data/repository/dokumen_repository.dart';
import 'package:personal_life_os/data/repository/gejala_repository.dart';
import 'package:personal_life_os/data/repository/kategori_transaksi_repository.dart';
import 'package:personal_life_os/data/repository/lampiran_repository.dart';
import 'package:personal_life_os/data/repository/pengaturan_repository.dart';
import 'package:personal_life_os/data/repository/pengetahuan_repository.dart';
import 'package:personal_life_os/data/repository/rencana_ibadah_repository.dart';
import 'package:personal_life_os/data/repository/tanggung_jawab_repository.dart';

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

/// Beri waktu kerja async sungguhan (drift / tulis berkas) lalu gambar ulang.
Future<void> tenang(WidgetTester t) async {
  await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 600)));
  await t.pump();
  await t.pump(const Duration(milliseconds: 200));
}

/// Tekan satu tombol ber-Key. [tunggu] dipakai untuk tombol yang membuka
/// halaman/lembar baru (dorongan rute, menu, atau bottom sheet).
Future<void> tekanTombol(WidgetTester t, Key kunci, {bool tunggu = false}) async {
  final Finder f = find.byKey(kunci);
  expect(f, findsWidgets, reason: 'tombol ${kunci.toString()} tidak ada');
  await t.ensureVisible(f.first);
  await t.pump();
  await t.tap(f.first);
  await t.pump();
  await t.pump(const Duration(milliseconds: 400));
  if (tunggu) await tenang(t);
  expect(t.takeException(), isNull, reason: 'galat saat menekan $kunci');
}

/// Tekan tombol "ya" pada dialog konfirmasi bila layar memang bertanya.
///
/// Urutan: Key khusus layar → Key bawaan `konfirmasi_hapus` → tombol utama
/// (`FilledButton`) di dalam AlertDialog. Bila tidak ada dialog sama sekali,
/// berarti layar menghapus langsung tanpa bertanya.
Future<void> tekanKonfirmasi(WidgetTester t, List<String> kunciKhusus) async {
  for (final String k in kunciKhusus) {
    final Finder f = find.byKey(Key(k));
    if (f.evaluate().isNotEmpty) {
      await t.tap(f.first);
      await t.pump();
      await tenang(t);
      return;
    }
  }
  final Finder bawaan = find.byKey(const Key('konfirmasi_hapus'));
  if (bawaan.evaluate().isNotEmpty) {
    await t.tap(bawaan.first);
    await t.pump();
    await tenang(t);
    return;
  }
  final Finder dialog = find.byType(AlertDialog);
  if (dialog.evaluate().isEmpty) return;
  final Finder ya = find.descendant(
      of: dialog, matching: find.byType(FilledButton));
  expect(ya, findsWidgets, reason: 'dialog hapus tanpa tombol utama');
  await t.tap(ya.first);
  await t.pump();
  await tenang(t);
}

Future<void> tekanHapus(WidgetTester t, Key kunci,
    {List<String> konfirmasi = const <String>[]}) async {
  await tekanTombol(t, kunci, tunggu: true);
  await tekanKonfirmasi(t, konfirmasi);
  await tenang(t);
  expect(t.takeException(), isNull, reason: 'galat saat menekan $kunci');
}

/// Tunggu sampai sebuah widget muncul (dipakai layar yang memeriksa jaringan
/// lebih dulu sehingga waktunya tidak tetap).
Future<void> tungguSampaiAda(WidgetTester t, Finder f,
    {int maksDetik = 8}) async {
  for (int i = 0; i < maksDetik * 4; i++) {
    if (f.evaluate().isNotEmpty) return;
    await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 250)));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> tutup(WidgetTester t) async {
  await t.pumpWidget(const SizedBox.shrink());
  await t.pump(const Duration(milliseconds: 50));
}

void main() {
  late AppDatabase db;
  Directory? folderUji;
  final DateTime sekarang = DateTime.now();

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await initializeDateFormatting('id_ID');
    await initializeDateFormatting('ms_MY');
    await initializeDateFormatting('en_US');
  });

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    // Layar lampiran memakai `LampiranRepository` tanpa folder suntikan →
    // memanggil plugin path_provider. Di lingkungan uji kanal itu tidak
    // pernah menjawab (uji menggantung), jadi dijawab dengan folder sementara.
    folderUji = Directory.systemTemp.createTempSync('audit_hapus_5_path');
    TestWidgetsFlutterBinding.ensureInitialized()
        .defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (call) async => folderUji!.path);
    // Lingkungan uji tidak punya brankas Keystore. Jawaban kanal dibuat tetap
    // supaya tidak menunggu kanal platform yang tidak pernah menjawab: rahasia
    // (kunci API Copilot) tersimpan di tabel `pengaturan`, jadi penghapusannya
    // bisa dibuktikan langsung di basis data.
    TestWidgetsFlutterBinding.ensureInitialized()
        .defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel(kanalBrankasRahasia), (call) async {
      if (call.method == 'didukung') return false;
      if (call.method == 'hapus') return true;
      if (call.method == 'simpan') return false;
      return null;
    });
  });

  tearDown(() async {
    await db.close();
    final Directory? f = folderUji;
    if (f != null && f.existsSync()) f.deleteSync(recursive: true);
  });

  testWidgets('hapus gejala', (t) async {
    await t.binding.setSurfaceSize(const Size(420, 4000));
    final GejalaRepository repo = GejalaRepository(db);
    await repo.tambah(nama: 'Sakit kepala', mulai: sekarang);
    final int id = (await db.select(db.gejala).get()).single.id;

    await bukaLayar(t, db, '/kesehatan/gejala');
    await tekanHapus(t, Key('gejala_hapus_$id'));

    expect(await db.select(db.gejala).get(), isEmpty);
    await tutup(t);
    await t.binding.setSurfaceSize(null);
  });

  testWidgets('hapus kategori transaksi', (t) async {
    await t.binding.setSurfaceSize(const Size(420, 4000));
    final KategoriTransaksiRepository repo = KategoriTransaksiRepository(db);
    final KategoriTransaksiData k = await repo.tambah(
      nama: 'Kopi Uji',
      jenis: JenisArus.pengeluaran,
    );

    // Layar kelola kategori dibuka dari tombol "Kategori" di layar Arus Kas.
    await bukaLayar(t, db, '/uang/transaksi');
    await tekanTombol(t, const Key('pilih_kategori'), tunggu: false);
    await tenang(t);
    await tekanHapus(t, Key('hapus_kategori_${k.id}'));

    // Tabel kategori sudah berisi kategori bawaan aplikasi — yang diperiksa
    // hanya kategori buatan pengguna ini.
    final List<KategoriTransaksiData> sisa = await (db.select(db.kategoriTransaksi)
          ..where((x) => x.id.equals(k.id)))
        .get();
    expect(sisa, isEmpty);
    await tutup(t);
    await t.binding.setSurfaceSize(null);
  });

  testWidgets('hapus kurs mata uang', (t) async {
    await t.binding.setSurfaceSize(const Size(420, 4000));
    final TabelKurs tabel = TabelKurs(PengaturanRepository(db));
    await tabel.simpan(Kurs(
      kode: 'MYR',
      rupiahPerUnit: 3550,
      sumber: 'Bank Indonesia',
      diperbarui: sekarang,
    ));

    await bukaLayar(t, db, '/uang/mata-uang');
    await tungguSampaiAda(t, find.byKey(const Key('hapus_kurs_MYR')));
    await tekanHapus(t, const Key('hapus_kurs_MYR'));

    final Map<String, Kurs> sisa = await tabel.semua();
    expect(sisa.containsKey('MYR'), isFalse,
        reason: 'kurs MYR masih tersimpan setelah ditekan hapus');
    expect(sisa, isEmpty);
    await tutup(t);
    await t.binding.setSurfaceSize(null);
  });

  testWidgets('hapus lampiran dokumen', (t) async {
    await t.binding.setSurfaceSize(const Size(420, 4000));
    final Directory folder = Directory.systemTemp.createTempSync('audit_hapus_5');
    final File sumber = File('${folder.path}${Platform.pathSeparator}berkas_uji.txt')
      ..writeAsStringSync('isi berkas uji');

    final DokumenData dok = await DokumenRepository(db).simpan(nama: 'KTP Uji');
    // Menyalin berkas = I/O sungguhan; di dalam uji widget harus dibungkus
    // runAsync supaya Future dart:io benar-benar selesai.
    late LampiranData lamp;
    await t.runAsync(() async {
      lamp = await LampiranRepository(db, folderInduk: () async => folder)
          .simpan(
        indukTabel: 'dokumen',
        indukUid: dok.idDokumen,
        jenis: 'dokumen',
        jalurSumber: sumber.path,
        keterangan: 'Berkas uji',
      );
    });
    // Berkas salinannya sudah tidak ada di HP (mis. dibersihkan sistem), jadi
    // yang diuji di sini jalur hapus barisnya — tanpa bergantung plugin
    // path_provider yang tidak terpasang di lingkungan uji.
    final File salinan = File(lamp.berkas);
    if (salinan.existsSync()) salinan.deleteSync();

    await bukaLayar(t, db, '/dokumen');
    await tekanTombol(t, Key('lampiran_dokumen_${dok.id}'), tunggu: true);
    await tekanHapus(t, Key('hapus_lampiran_dokumen_${lamp.id}'));

    expect(await db.select(db.lampiran).get(), isEmpty);
    folder.deleteSync(recursive: true);
    await tutup(t);
    await t.binding.setSurfaceSize(null);
  });

  testWidgets('hapus lampiran catatan pengetahuan', (t) async {
    await t.binding.setSurfaceSize(const Size(420, 4000));
    final Directory folder = Directory.systemTemp.createTempSync('audit_hapus_5');
    final File sumber = File('${folder.path}${Platform.pathSeparator}rekaman_uji.txt')
      ..writeAsStringSync('isi rekaman uji');

    final PengetahuanRepository repo = PengetahuanRepository(db);
    final int catatanId = await repo.simpanCatatan(
      judul: 'Catatan Uji',
      isi: 'Isi catatan untuk uji lampiran.',
    );
    final String uid = await repo.pastikanUidCatatan(catatanId);
    late LampiranData lamp;
    await t.runAsync(() async {
      lamp = await LampiranRepository(db, folderInduk: () async => folder)
          .simpan(
        indukTabel: 'catatan_pengetahuan',
        indukUid: uid,
        jenis: 'suara',
        jalurSumber: sumber.path,
        keterangan: 'Rekaman uji',
      );
    });

    await bukaLayar(t, db, '/pengetahuan/catatan');
    // Lampiran dibuka dari menu baris catatan → lembar bawah KartuLampiran.
    await tekanTombol(t, Key('menu_catatan_$catatanId'));
    await tekanTombol(t, const Key('menu_lampiran'));
    await tenang(t);
    await tekanHapus(t, Key('hapus_lampiran_${lamp.id}'),
        konfirmasi: const <String>['konfirmasi_hapus_lampiran']);

    expect(await db.select(db.lampiran).get(), isEmpty);
    folder.deleteSync(recursive: true);
    await tutup(t);
    await t.binding.setSurfaceSize(null);
  });

  testWidgets('hapus dana persiapan', (t) async {
    await t.binding.setSurfaceSize(const Size(420, 4000));
    final DanaPersiapanRepository repo = DanaPersiapanRepository(db);
    final int id = await repo.tambah(nama: 'Dana Uji', targetSen: 1500000);

    await bukaLayar(t, db, '/laporan/dana-persiapan');
    await tekanHapus(t, Key('dana_hapus_$id'));

    expect(await db.select(db.danaPersiapan).get(), isEmpty);
    await tutup(t);
    await t.binding.setSurfaceSize(null);
  });

  testWidgets('hapus tanggung jawab rumah tangga', (t) async {
    await t.binding.setSurfaceSize(const Size(420, 4000));
    final TanggungJawabRepository repo = TanggungJawabRepository(db);
    final int id = await repo.tambah(
      nama: 'Listrik Rumah',
      jumlahSen: 150000,
      jatuhTempo: sekarang.add(const Duration(days: 10)),
    );

    await bukaLayar(t, db, '/rumah-tangga');
    await tekanHapus(t, Key('rumah_hapus_$id'));

    expect(await db.select(db.tanggungJawabRumah).get(), isEmpty);
    await tutup(t);
    await t.binding.setSurfaceSize(null);
  });

  testWidgets('hapus rencana ibadah', (t) async {
    await t.binding.setSurfaceSize(const Size(420, 4000));
    final RencanaIbadahRepository repo = RencanaIbadahRepository(db);
    final int id = await repo.tambahRencana(
      jenis: JenisRencanaIbadah.umrah,
      nama: 'Umrah Uji',
      targetSen: 25000000,
      targetTanggal: sekarang.add(const Duration(days: 300)),
    );

    await bukaLayar(t, db, '/ibadah/rencana');
    await tekanHapus(t, Key('ibadah_hapus_$id'),
        konfirmasi: const <String>['ibadah_hapus_ya']);

    expect(await db.select(db.rencanaIbadah).get(), isEmpty);
    expect(await db.select(db.persiapanIbadah).get(), isEmpty,
        reason: 'butir persiapan ikut terhapus bersama rencananya');
    await tutup(t);
    await t.binding.setSurfaceSize(null);
  });

  testWidgets('hapus kunci API copilot', (t) async {
    await t.binding.setSurfaceSize(const Size(420, 4000));
    final PengaturanRepository pengaturan = PengaturanRepository(db);
    await t.runAsync(() async {
      // Nilai contoh (bukan kunci sungguhan) — hanya perlu ada di basis data.
      await CopilotRepository(db).simpanKonfig(kunci: 'kunci-uji-copilot-12345');
    });
    expect(await pengaturan.baca(kunciCopilotKunci), isNotNull,
        reason: 'persiapan uji: kunci API belum tersimpan');

    await bukaLayar(t, db, '/copilot');
    // Layar memeriksa sambungan jaringan dulu (batas 3 detik), jadi tombolnya
    // ditunggu alih-alih ditebak dengan satu waktu tetap.
    await tungguSampaiAda(t, find.byKey(const Key('copilot_hapus_kunci')));
    await tekanHapus(t, const Key('copilot_hapus_kunci'));

    expect(await pengaturan.baca(kunciCopilotKunci), isNull,
        reason: 'kunci API masih tersimpan setelah ditekan hapus');
    await tutup(t);
    await t.binding.setSurfaceSize(null);
  });
}
