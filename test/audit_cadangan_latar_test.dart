/// FR-137 — jalur pekerja latar cadangan otomatis (yang dipanggil WorkManager
/// saat aplikasi tertutup). Yang diuji di sini BADAN yang sama dengan yang
/// dipakai di HP: `jalankanCadanganLatar`, dengan basis data & folder uji.
///
/// Yang tidak bisa dibuktikan di sini (harus di HP nyata): apakah Android
/// benar-benar menjalankan pekerjaan berkala setelah aplikasi ditutup dan
/// setelah HP di-reboot — itu urusan sistem, bukan kode kita.
library;

import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_life_os/core/backup/cadangan_otomatis.dart';
import 'package:personal_life_os/core/backup/ekspor_impor.dart';
import 'package:personal_life_os/core/notifikasi/kerja_latar.dart';
import 'package:personal_life_os/data/database/database.dart';
import 'package:personal_life_os/data/repository/pengaturan_repository.dart';
import 'package:personal_life_os/features/ibadah/pengaturan_ibadah.dart'
    show SetelanBasisData;
import 'package:personal_life_os/features/pengaturan/cadangan_otomatis_layanan.dart';

void main() {
  late AppDatabase db;
  late Directory dir;
  late DateTime jam;
  late LayananCadanganOtomatis layanan;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    dir = Directory.systemTemp.createTempSync('uji_cadangan_latar_');
    jam = DateTime(2026, 9, 17, 9);
    layanan = LayananCadanganOtomatis(
      setelan: SetelanBasisData(PengaturanRepository(db)),
      cadangan: LayananCadangan(
          db: db, penentuFolder: () async => dir, jam: () => jam),
      jam: () => jam,
    );
  });

  tearDown(() async {
    await db.close();
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  test('pekerja latar: mati → tidak menulis apa pun, tapi bukan galat retry',
      () async {
    final ok = await jalankanCadanganLatar(db: db, layanan: layanan);
    expect(ok, isTrue,
        reason: 'cadangan dimatikan = hasil sah, WorkManager tidak perlu retry');
    expect(dir.listSync().whereType<File>(), isEmpty);
  });

  test('pekerja latar: menyala → berkas cadangan nyata dibuat & utuh',
      () async {
    await layanan.setAktif(true);
    final ok = await jalankanCadanganLatar(db: db, layanan: layanan);
    expect(ok, isTrue);

    final berkas = dir.listSync().whereType<File>().toList();
    expect(berkas, hasLength(1));
    // Nama berkas mengikuti pola cadangan biasa supaya tetap terbaca pemulihan
    // (temuan audit 2 Jan 2027: dulu helper-nya menjanjikan 'plo_auto_').
    expect(berkas.single.uri.pathSegments.last, startsWith('plo_backup_'));
    final isi = jsonDecode(berkas.single.readAsStringSync()) as Map;
    expect(isi['format'], 'plo-backup');
    expect(isi['versiSkema'], db.schemaVersion);

    final periksa = await layanan.periksaTersimpan();
    expect(periksa, isNotNull);
    expect(periksa!.utuh, isTrue);

    // Jalan kedua di hari yang sama: tidak menulis berkas baru.
    final ok2 = await jalankanCadanganLatar(db: db, layanan: layanan);
    expect(ok2, isTrue);
    expect(dir.listSync().whereType<File>(), hasLength(1));
  });

  test('pekerja latar: satu minggu berjalan → rotasi menyisakan 3 berkas',
      () async {
    await layanan.setAktif(true);
    for (var i = 0; i < 5; i++) {
      jam = DateTime(2026, 9, 17 + i * 7, 9);
      final ok = await jalankanCadanganLatar(db: db, layanan: layanan);
      expect(ok, isTrue, reason: 'penjalanan ke-${i + 1}');
    }
    final tersisa = dir.listSync().whereType<File>().toList();
    expect(tersisa, hasLength(simpanCadanganOtomatisBawaan));
    expect(await layanan.daftar(), hasLength(simpanCadanganOtomatisBawaan));
  });

  test('pekerja latar: berkas rusak dilaporkan apa adanya (bukan dianggap utuh)',
      () async {
    await layanan.setAktif(true);
    await jalankanCadanganLatar(db: db, layanan: layanan);
    final berkas = dir.listSync().whereType<File>().single;
    berkas.writeAsStringSync('{rusak');

    final periksa = await layanan.periksaKeutuhan();
    expect(periksa.utuh, isFalse);
    expect(periksa.pesan, isNotEmpty);
  });

  test('pekerja latar: folder gagal dipakai → false (WorkManager mengulang)',
      () async {
    await layanan.setAktif(true);
    final rusak = LayananCadanganOtomatis(
      setelan: SetelanBasisData(PengaturanRepository(db)),
      cadangan: LayananCadangan(
        db: db,
        penentuFolder: () async => throw const FileSystemException('ditolak'),
        jam: () => jam,
      ),
      jam: () => jam,
    );
    final ok = await jalankanCadanganLatar(db: db, layanan: rusak);
    expect(ok, isFalse, reason: 'gagal harus minta WorkManager mengulang');
  });
}
