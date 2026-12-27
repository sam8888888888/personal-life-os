/// D2 — enkripsi basis data POLOS yang sudah berisi data.
///
/// Sebelum diperbaiki: `_migrasiBilaPolos` menjalankan `PRAGMA key=''` lalu
/// `PRAGMA rekey='…'`. Pada basis data yang masih polos, rekey tidak bisa
/// mengenkripsi (rekey hanya untuk basis data yang SUDAH terenkripsi) — jadi
/// berkas pengguna tetap polos selamanya.
///
/// Yang diuji di sini: alur SQL (`ATTACH … KEY` + `sqlcipher_export()`, BUKAN
/// `PRAGMA rekey`) dan penukaran berkas setelah verifikasi. Enkripsi nyata
/// dibuktikan di perangkat (SQLCipher tidak tersedia di mesin uji Linux).
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:personal_life_os/data/database/enkripsi_basisdata.dart';
import 'package:sqlite3/sqlite3.dart' as sq;

/// Pembungkus basis data asli: mencatat SQL, menirukan `sqlcipher_export`.
class _DbPalsu implements sq.Database {
  _DbPalsu(this._asli, this._catatan);

  final sq.Database _asli;
  final List<String> _catatan;
  String? _tujuan;

  String? get tujuan => _tujuan;

  @override
  sq.ResultSet select(String sql, [List<Object?>? parameters]) {
    _catatan.add(sql);
    if (sql.contains('sqlcipher_export')) {
      File(_tujuan!).writeAsStringSync('TERENKRIPSI');
      return _asli.select('SELECT 1');
    }
    return _asli.select(sql, parameters ?? const <Object?>[]);
  }

  @override
  void execute(String sql, [List<Object?>? parameters]) {
    _catatan.add(sql);
    if (sql.startsWith('ATTACH')) {
      final m = RegExp("ATTACH DATABASE '(.+?)' AS ").firstMatch(sql);
      _tujuan = m?.group(1);
      return; // basis data asli tidak mengenal KEY
    }
    if (sql.startsWith('DETACH')) return;
    _asli.execute(sql, parameters ?? const <Object?>[]);
  }

  @override
  void close() => _asli.close();

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  late Directory akar;
  late File berkas;

  setUp(() {
    akar = Directory.systemTemp.createTempSync('plo_d2_');
    berkas = File('${akar.path}/lifeos.sqlite');
    final sq.Database db = sq.sqlite3.open(berkas.path);
    db.execute('CREATE TABLE tagihan (id INTEGER PRIMARY KEY, nama TEXT)');
    db.execute('CREATE TABLE transaksi (id INTEGER PRIMARY KEY, jumlah INTEGER)');
    db.execute("INSERT INTO tagihan (nama) VALUES ('Listrik')");
    db.close();
  });

  tearDown(() {
    if (akar.existsSync()) akar.deleteSync(recursive: true);
  });

  test('berkas polos dienkripsi lewat sqlcipher_export, bukan PRAGMA rekey',
      () async {
    final List<String> catatan = <String>[];
    String? jalurBaru;

    // 1) hitungTabel: sebelum = 2 tabel (polos), berkas terenkripsi belum ada.
    int? hitungTabel(File f, String? kunci) {
      if (f.path == berkas.path && kunci == null) return 2;
      if (f.path == berkas.path && kunci != null) return null; // belum terenkripsi
      if (jalurBaru != null && f.path == jalurBaru && kunci != null) return 2;
      return null;
    }

    sq.Database buka(String jalur) {
      final palsu = _DbPalsu(sq.sqlite3.open(jalur), catatan);
      return _Perekam(palsu, (String t) => jalurBaru = t);
    }

    final String? pesan = await migrasiPolosKeTerenkripsi(
      berkas,
      'kunci-uji-64-heksadesimal',
      buka: buka,
      hitungTabel: hitungTabel,
    );

    expect(pesan, contains('terenkripsi'), reason: 'pesan: $pesan');
    expect(catatan.any((String s) => s.contains('sqlcipher_export')), isTrue,
        reason: 'harus memakai sqlcipher_export; tercatat: $catatan');
    expect(catatan.any((String s) => s.toUpperCase().contains('REKEY')), isFalse,
        reason: 'PRAGMA rekey tidak boleh dipakai pada basis data polos');

    // Berkas sudah ditukar dengan hasil ekspor, berkas sementara & cadangan bersih.
    expect(berkas.readAsStringSync(), 'TERENKRIPSI');
    expect(File('${berkas.path}.enkripsi-baru').existsSync(), isFalse);
    expect(File('${berkas.path}.cadangan-polos').existsSync(), isFalse);
  });
}

/// Meneruskan panggilan ke [_DbPalsu] sambil menangkap jalur ATTACH.
class _Perekam implements sq.Database {
  _Perekam(this._dalam, this._saatAttach);

  final _DbPalsu _dalam;
  final void Function(String tujuan) _saatAttach;

  @override
  sq.ResultSet select(String sql, [List<Object?>? parameters]) {
    final hasil = _dalam.select(sql, parameters);
    final t = _dalam.tujuan;
    if (t != null) _saatAttach(t);
    return hasil;
  }

  @override
  void execute(String sql, [List<Object?>? parameters]) {
    _dalam.execute(sql, parameters);
    final t = _dalam.tujuan;
    if (t != null) _saatAttach(t);
  }

  @override
  void close() => _dalam.close();

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}
