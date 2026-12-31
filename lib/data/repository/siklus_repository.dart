/// Repositori siklus haid — tambah / ubah / hapus + daftar.
///
/// Aturan yang dijaga:
/// * `mulai` wajib; `selesai` bila diisi tidak boleh sebelum `mulai`.
/// * Satu hari hanya boleh punya satu catatan haid (menghindari dobel catat).
/// * Semua baris diberi `uid` supaya ikut sinkron antar perangkat.
library;

import 'dart:math';

import 'package:drift/drift.dart';

import '../database/database.dart';

class GalatSiklus implements Exception {
  GalatSiklus(this.pesan);

  final String pesan;

  @override
  String toString() => pesan;
}

/// Aliran yang boleh dipilih di layar (persepsi pengguna, bukan penilaian).
const List<String> aliranSiklus = <String>['Ringan', 'Sedang', 'Berat'];

/// Gejala umum saat haid yang bisa dicentang (boleh tidak ada yang dipilih).
const List<String> gejalaSiklusUmum = <String>[
  'Kram',
  'Sakit kepala',
  'Lelah',
  'Suasana hati',
  'Kembung',
  'Nyeri payudara',
  'Jerawat',
];

class SiklusRepository {
  SiklusRepository(this.db);

  final AppDatabase db;

  final Random _acak = Random();

  DateTime _jam() => DateTime.now();

  String _uid() => 'skl_${_jam().microsecondsSinceEpoch.toRadixString(36)}'
      '${_acak.nextInt(1 << 20).toRadixString(36)}';

  /// Semua catatan, terbaru lebih dulu.
  Future<List<CatatanSiklusData>> daftar() {
    return (db.select(db.catatanSiklus)
          ..orderBy([(t) => OrderingTerm.desc(t.mulai)]))
        .get();
  }

  Future<CatatanSiklusData?> satu(int id) => (db.select(db.catatanSiklus)
        ..where((t) => t.id.equals(id)))
      .getSingleOrNull();

  Future<CatatanSiklusData> tambah({
    required DateTime mulai,
    DateTime? selesai,
    String? aliran,
    List<String> gejala = const <String>[],
    String? catatan,
  }) async {
    final m = DateTime(mulai.year, mulai.month, mulai.day);
    final s = selesai == null
        ? null
        : DateTime(selesai.year, selesai.month, selesai.day);
    if (s != null && s.isBefore(m)) {
      throw GalatSiklus('Tanggal selesai tidak boleh sebelum tanggal mulai.');
    }
    final sudah = await (db.select(db.catatanSiklus)
          ..where((t) => t.mulai.equals(m)))
        .get();
    if (sudah.isNotEmpty) {
      throw GalatSiklus('Sudah ada catatan haid untuk tanggal itu.');
    }
    return db.into(db.catatanSiklus).insertReturning(CatatanSiklusCompanion.insert(
          uid: Value(_uid()),
          mulai: m,
          selesai: Value(s),
          aliran: Value(_bersih(aliran)),
          gejala: Value(_gabung(gejala)),
          catatan: Value(_bersih(catatan)),
        ));
  }

  Future<int> ubah(
    int id, {
    DateTime? mulai,
    DateTime? selesai,
    bool hapusSelesai = false,
    String? aliran,
    List<String>? gejala,
    String? catatan,
  }) async {
    final baris = await satu(id);
    if (baris == null) throw GalatSiklus('Catatan haid tidak ditemukan.');
    final m = mulai == null
        ? baris.mulai
        : DateTime(mulai.year, mulai.month, mulai.day);
    final DateTime? s = hapusSelesai
        ? null
        : selesai == null
            ? baris.selesai
            : DateTime(selesai.year, selesai.month, selesai.day);
    if (s != null && s.isBefore(m)) {
      throw GalatSiklus('Tanggal selesai tidak boleh sebelum tanggal mulai.');
    }
    return (db.update(db.catatanSiklus)..where((t) => t.id.equals(id)))
        .write(CatatanSiklusCompanion(
      mulai: Value(m),
      selesai: Value(s),
      aliran: aliran == null ? const Value.absent() : Value(_bersih(aliran)),
      gejala: gejala == null ? const Value.absent() : Value(_gabung(gejala)),
      catatan: catatan == null ? const Value.absent() : Value(_bersih(catatan)),
      diubahPada: Value(_jam()),
    ));
  }

  Future<int> hapus(int id) =>
      (db.delete(db.catatanSiklus)..where((t) => t.id.equals(id))).go();

  static String? _bersih(String? teks) {
    final t = teks?.trim();
    return (t == null || t.isEmpty) ? null : t;
  }

  static String? _gabung(List<String> gejala) {
    final bersih = gejala.map((g) => g.trim()).where((g) => g.isNotEmpty).toList();
    return bersih.isEmpty ? null : bersih.join(',');
  }

  /// Pecah kolom `gejala` kembali menjadi daftar.
  static List<String> pecahGejala(String? teks) {
    if (teks == null || teks.trim().isEmpty) return const <String>[];
    return teks
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
  }
}
