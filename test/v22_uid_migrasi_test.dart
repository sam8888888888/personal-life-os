/// Migrasi v21 → v22: uid stabil untuk sinkron data obat lintas perangkat.
library;

import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_life_os/core/sinkron/registri_sinkron.dart';
import 'package:personal_life_os/data/database/database.dart';

class _SkemaLamaV21 extends QueryExecutorUser {
  @override
  int get schemaVersion => 21;

  @override
  Future<void> beforeOpen(
      QueryExecutor executor, OpeningDetails details) async {}
}

const List<String> _ddlV21 = <String>[
  "CREATE TABLE obat (id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT, "
      "nama TEXT NOT NULL, dosis_teks TEXT, jumlah_per_minum INTEGER NOT NULL DEFAULT 1, "
      "satuan TEXT NOT NULL DEFAULT 'tablet', mulai INTEGER, selesai INTEGER, "
      "aktif INTEGER NOT NULL DEFAULT 1, catatan TEXT, dibuat_pada INTEGER NOT NULL, "
      "diubah_pada INTEGER NOT NULL, sisa INTEGER, sisa_diperbarui_pada INTEGER)",
  "CREATE TABLE jadwal_obat (id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT, "
      "obat_id INTEGER NOT NULL REFERENCES obat(id), jam TEXT NOT NULL, "
      "aktif INTEGER NOT NULL DEFAULT 1, urutan INTEGER NOT NULL DEFAULT 0)",
  "CREATE TABLE minum_obat (id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT, "
      "obat_id INTEGER NOT NULL REFERENCES obat(id), jadwal_id INTEGER REFERENCES jadwal_obat(id), "
      "waktu_rencana INTEGER NOT NULL, waktu_minum INTEGER, "
      "status TEXT NOT NULL DEFAULT 'diminum', catatan TEXT)",
];

void main() {
  late Directory folder;
  late File berkas;

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('plo_migrasi_v22');
    berkas = File('${folder.path}/lifeos.sqlite');
    final lama = NativeDatabase(berkas);
    await lama.ensureOpen(_SkemaLamaV21());
    for (final ddl in _ddlV21) {
      await lama.runCustom(ddl, const []);
    }
    await lama.runCustom(
      "INSERT INTO obat (nama, dosis_teks, dibuat_pada, diubah_pada) "
      "VALUES ('Vitamin uji', '1 tablet', 1000, 1000)",
      const [],
    );
    await lama.runCustom(
      "INSERT INTO jadwal_obat (obat_id, jam) VALUES (1, '08:00')",
      const [],
    );
    await lama.runCustom(
      "INSERT INTO minum_obat (obat_id, jadwal_id, waktu_rencana) "
      "VALUES (1, 1, 2000)",
      const [],
    );
    await lama.runCustom('PRAGMA user_version = 21', const []);
    await lama.close();
  });

  tearDown(() {
    if (folder.existsSync()) folder.deleteSync(recursive: true);
  });

  test('v21 → v22 menambah uid tanpa menghilangkan obat/jadwal/catatan',
      () async {
    final db = AppDatabase.forTesting(NativeDatabase(berkas));
    addTearDown(db.close);

    final obat = await db.select(db.obat).get();
    final jadwal = await db.select(db.jadwalObat).get();
    final minum = await db.select(db.minumObat).get();
    expect(obat, hasLength(1));
    expect(jadwal, hasLength(1));
    expect(minum, hasLength(1));
    expect(obat.single.nama, 'Vitamin uji');
    expect(jadwal.single.obatId, obat.single.id);
    expect(minum.single.obatId, obat.single.id);
    expect(minum.single.jadwalId, jadwal.single.id);

    final uid = <String?>[
      obat.single.uid,
      jadwal.single.uid,
      minum.single.uid,
    ];
    expect(uid.every((x) => x != null && x.isNotEmpty), isTrue);
    expect(uid.toSet(), hasLength(3));

    final versi = await db.customSelect('PRAGMA user_version').getSingle();
    // Basis data ini dibuka oleh versi skema TERKINI (v23 sejak 27 Des 2026);
    // yang diuji di sini: kolom uid obat tetap ada setelah migrasi.
    expect(versi.data.values.first, greaterThanOrEqualTo(22));
    final indeks = await db.customSelect(
      "SELECT name FROM sqlite_master WHERE type='index'",
    ).get();
    final namaIndeks = indeks.map((x) => x.data['name']).toSet();
    expect(namaIndeks, containsAll(<String>[
      'idx_obat_uid',
      'idx_jadwal_obat_uid',
      'idx_minum_obat_uid',
    ]));
  });

  test('obat, jadwal, dan catatan minum terdaftar dengan kaitan induk',
      () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final jalur = daftarJalurSinkron(db);
    final nama = jalur.map((x) => x.nama).toList();
    expect(nama, containsAll(<String>['obat', 'jadwal_obat', 'minum_obat']));
    expect(nama.indexOf('obat'), lessThan(nama.indexOf('jadwal_obat')));
    expect(nama.indexOf('jadwal_obat'), lessThan(nama.indexOf('minum_obat')));
    expect(jalur.singleWhere((x) => x.nama == 'jadwal_obat').kaitan,
        <String, String>{'obat_id': 'obat'});
    expect(jalur.singleWhere((x) => x.nama == 'minum_obat').kaitan,
        <String, String>{'obat_id': 'obat', 'jadwal_id': 'jadwal_obat'});
  });
}
