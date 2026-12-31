/// Repositori gula darah, tekanan darah, HbA1c, dan targetnya.
///
/// Semua disimpan di tabel `catatan_kesehatan` yang sudah ada (jenis:
/// `gula_darah` · `tekanan_darah` · `hba1c`). Tidak ada tabel baru.
library;

import 'package:drift/drift.dart';

import '../../core/kesehatan/vital_target.dart';
import '../database/database.dart';
import 'pengaturan_repository.dart';

/// Kunci pengaturan untuk target (teks angka, diisi pengguna).
const String kunciGulaPuasaMin = 'target.gula_puasa_min';
const String kunciGulaPuasaMaks = 'target.gula_puasa_maks';
const String kunciGulaSesudahMaks = 'target.gula_sesudah_maks';
const String kunciSistolikMaks = 'target.sistolik_maks';
const String kunciDiastolikMaks = 'target.diastolik_maks';

const String jenisGula = 'gula_darah';
const String jenisTensi = 'tekanan_darah';
const String jenisHba1c = 'hba1c';

class GalatVital implements Exception {
  GalatVital(this.pesan);

  final String pesan;

  @override
  String toString() => pesan;
}

class VitalRepository {
  VitalRepository(this.db, this.pengaturan);

  final AppDatabase db;
  final PengaturanRepository pengaturan;

  DateTime _jam() => DateTime.now();

  // ── target ──────────────────────────────────────────────────────────────
  Future<TargetVital> bacaTarget() async {
    const bawaan = TargetVital();
    int angka(String? teks, int cadangan) => int.tryParse((teks ?? '').trim()) ?? cadangan;
    return TargetVital(
      gulaPuasaMin: angka(await pengaturan.baca(kunciGulaPuasaMin), bawaan.gulaPuasaMin),
      gulaPuasaMaks: angka(await pengaturan.baca(kunciGulaPuasaMaks), bawaan.gulaPuasaMaks),
      gulaSesudahMaks: angka(await pengaturan.baca(kunciGulaSesudahMaks), bawaan.gulaSesudahMaks),
      sistolikMaks: angka(await pengaturan.baca(kunciSistolikMaks), bawaan.sistolikMaks),
      diastolikMaks: angka(await pengaturan.baca(kunciDiastolikMaks), bawaan.diastolikMaks),
    );
  }

  Future<void> simpanTarget(TargetVital t) async {
    if (t.gulaPuasaMin < 1 || t.gulaPuasaMin > t.gulaPuasaMaks) {
      throw GalatVital('Target puasa bawah harus lebih kecil dari target atas.');
    }
    if (t.gulaSesudahMaks < 1) throw GalatVital('Target sesudah makan tidak boleh nol.');
    if (t.sistolikMaks < 1 || t.diastolikMaks < 1) {
      throw GalatVital('Target tekanan darah tidak boleh nol.');
    }
    await pengaturan.simpan(kunciGulaPuasaMin, '${t.gulaPuasaMin}');
    await pengaturan.simpan(kunciGulaPuasaMaks, '${t.gulaPuasaMaks}');
    await pengaturan.simpan(kunciGulaSesudahMaks, '${t.gulaSesudahMaks}');
    await pengaturan.simpan(kunciSistolikMaks, '${t.sistolikMaks}');
    await pengaturan.simpan(kunciDiastolikMaks, '${t.diastolikMaks}');
  }

  // ── daftar ──────────────────────────────────────────────────────────────
  Future<List<CatatanKesehatanData>> _daftar(String jenis, {int hari = 180}) {
    final batas = _jam().subtract(Duration(days: hari));
    return (db.select(db.catatanKesehatan)
          ..where((t) => t.jenis.equals(jenis) & t.waktu.isBiggerOrEqualValue(batas))
          ..orderBy([(t) => OrderingTerm.desc(t.waktu), (t) => OrderingTerm.desc(t.id)]))
        .get();
  }

  Future<List<CatatanKesehatanData>> daftarGula({int hari = 180}) =>
      _daftar(jenisGula, hari: hari);

  Future<List<CatatanKesehatanData>> daftarTensi({int hari = 180}) =>
      _daftar(jenisTensi, hari: hari);

  Future<List<CatatanKesehatanData>> daftarHba1c({int hari = 730}) =>
      _daftar(jenisHba1c, hari: hari);

  // ── tulis ───────────────────────────────────────────────────────────────
  Future<CatatanKesehatanData> tambahGula({
    required double nilai,
    required DateTime waktu,
    String? konteks,
    String? catatan,
  }) async {
    if (nilai < 20 || nilai > 900) {
      throw GalatVital('Angka gula darah harus 20–900 mg/dL.');
    }
    return db.into(db.catatanKesehatan).insertReturning(CatatanKesehatanCompanion.insert(
          jenis: jenisGula,
          waktu: waktu,
          nilai: nilai,
          satuan: const Value('mg/dL'),
          konteks: Value(_bersih(konteks)),
          catatan: Value(_bersih(catatan)),
        ));
  }

  Future<CatatanKesehatanData> tambahTensi({
    required int sistolik,
    required int diastolik,
    required DateTime waktu,
    String? catatan,
  }) async {
    if (sistolik < 40 || sistolik > 300) {
      throw GalatVital('Angka atas (sistolik) harus 40–300 mmHg.');
    }
    if (diastolik < 20 || diastolik > 200) {
      throw GalatVital('Angka bawah (diastolik) harus 20–200 mmHg.');
    }
    if (diastolik > sistolik) {
      throw GalatVital('Angka bawah tidak boleh lebih besar dari angka atas.');
    }
    return db.into(db.catatanKesehatan).insertReturning(CatatanKesehatanCompanion.insert(
          jenis: jenisTensi,
          waktu: waktu,
          nilai: sistolik.toDouble(),
          nilaiKedua: Value(diastolik.toDouble()),
          satuan: const Value('mmHg'),
          catatan: Value(_bersih(catatan)),
        ));
  }

  Future<CatatanKesehatanData> tambahHba1c({
    required double nilai,
    required DateTime waktu,
  }) async {
    if (nilai < 3 || nilai > 20) {
      throw GalatVital('HbA1c ditulis dalam persen, contoh 6.5.');
    }
    return db.into(db.catatanKesehatan).insertReturning(CatatanKesehatanCompanion.insert(
          jenis: jenisHba1c,
          waktu: waktu,
          nilai: nilai,
          satuan: const Value('%'),
        ));
  }

  Future<int> ubah(
    int id, {
    double? nilai,
    double? nilaiKedua,
    String? konteks,
    String? catatan,
    DateTime? waktu,
  }) =>
      (db.update(db.catatanKesehatan)..where((t) => t.id.equals(id)))
          .write(CatatanKesehatanCompanion(
        nilai: nilai == null ? const Value.absent() : Value(nilai),
        nilaiKedua:
            nilaiKedua == null ? const Value.absent() : Value(nilaiKedua),
        konteks: konteks == null ? const Value.absent() : Value(_bersih(konteks)),
        catatan: catatan == null ? const Value.absent() : Value(_bersih(catatan)),
        waktu: waktu == null ? const Value.absent() : Value(waktu),
      ));

  Future<int> hapus(int id) =>
      (db.delete(db.catatanKesehatan)..where((t) => t.id.equals(id))).go();

  static String? _bersih(String? teks) {
    final t = teks?.trim();
    return (t == null || t.isEmpty) ? null : t;
  }
}
