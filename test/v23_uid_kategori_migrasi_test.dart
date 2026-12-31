/// Migrasi v22 → v23: kolom `uid` untuk kategori tagihan (v1) supaya ikut
/// sinkron. Kategori BAWAAN memakai uid TETAP (`kat_bawaan_...`) — sama di
/// semua HP — supaya tidak berlipat ganda; kategori buatan pengguna memakai
/// uid acak.
library;

import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_life_os/core/sinkron/registri_sinkron.dart';
import 'package:personal_life_os/data/database/database.dart';

class _SkemaLamaV22 extends QueryExecutorUser {
  @override
  int get schemaVersion => 22;

  @override
  Future<void> beforeOpen(
      QueryExecutor executor, OpeningDetails details) async {}
}

const List<String> _ddlV22 = <String>[
  "CREATE TABLE kategori (id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT, "
      "nama TEXT NOT NULL, ikon TEXT NOT NULL DEFAULT 'receipt', "
      "warna TEXT NOT NULL DEFAULT '#4A90D9', "
      "urutan INTEGER NOT NULL DEFAULT 0)",
];

const List<String> _bawaan = <String>[
  'PLN', 'PDAM', 'BPJS', 'Internet & TV', 'Ponsel',
  'Kartu kredit', 'Langganan', 'Kendaraan', 'Sekolah', 'Rumah tangga',
];

void main() {
  late Directory folder;
  late File berkas;

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('plo_migrasi_v23');
    berkas = File('${folder.path}/lifeos.sqlite');
    final lama = NativeDatabase(berkas);
    await lama.ensureOpen(_SkemaLamaV22());
    for (final ddl in _ddlV22) {
      await lama.runCustom(ddl, const []);
    }
    for (final (i, nama) in _bawaan.indexed) {
      await lama.runCustom(
        "INSERT INTO kategori (nama, urutan) VALUES ('$nama', $i)",
        const [],
      );
    }
    // Kategori buatan pengguna (bukan bawaan).
    await lama.runCustom(
      "INSERT INTO kategori (nama, urutan) VALUES ('Parkir', 99)",
      const [],
    );
    await lama.runCustom('PRAGMA user_version = 22', const []);
    await lama.close();
  });

  tearDown(() {
    if (folder.existsSync()) folder.deleteSync(recursive: true);
  });

  test('v22 → v23 mengisi uid: bawaan tetap, buatan pengguna acak', () async {
    final db = AppDatabase.forTesting(NativeDatabase(berkas));
    addTearDown(db.close);

    final semua = await db.select(db.kategori).get();
    expect(semua, hasLength(11), reason: 'tidak ada baris kategori yang hilang');
    expect(semua.every((k) => (k.uid ?? '').isNotEmpty), isTrue,
        reason: 'semua kategori harus punya uid setelah migrasi');
    expect(semua.map((k) => k.uid).toSet(), hasLength(11),
        reason: 'tidak boleh ada uid kembar');

    final pln = semua.firstWhere((k) => k.nama == 'PLN');
    expect(pln.uid, 'kat_bawaan_pln',
        reason: 'kategori bawaan memakai uid tetap supaya tidak berlipat');
    final parkir = semua.firstWhere((k) => k.nama == 'Parkir');
    expect(parkir.uid, isNot(startsWith('kat_bawaan_')),
        reason: 'kategori buatan pengguna memakai uid acak');

    final versi = await db.customSelect('PRAGMA user_version').getSingle();
    expect(versi.data.values.first, 24);
    final indeks = await db.customSelect(
      "SELECT name FROM sqlite_master WHERE type='index'",
    ).get();
    expect(indeks.map((x) => x.data['name']).toSet(),
        contains('idx_kategori_uid'));
  });

  test('kategori terdaftar di jalur sinkron, sebelum tagihan (induk dulu)',
      () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final jalur = daftarJalurSinkron(db);
    final posisi = <String, int>{
      for (final (i, j) in jalur.indexed) j.nama: i,
    };

    for (final n in <String>[
      'kategori',
      'log_puasa',
      'log_quran',
      'log_dzikir',
      'refleksi_muhasabah',
      'riwayat_perawatan_aset',
    ]) {
      expect(posisi.containsKey(n), isTrue, reason: '$n harus terdaftar');
    }
    expect(posisi['kategori']! < posisi['tagihan']!, isTrue,
        reason: 'induk (kategori) harus sebelum anak (tagihan)');
    expect(posisi['riwayat_perawatan_aset']! > posisi['aset']!, isTrue);

    final tagihan = jalur.firstWhere((j) => j.nama == 'tagihan');
    expect(tagihan.kaitan['kategori_id'], 'kategori');
  });
}
