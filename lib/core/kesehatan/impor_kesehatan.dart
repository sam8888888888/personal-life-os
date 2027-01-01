/// Menyimpan hasil bacaan Health Connect ke basis data lokal.
///
/// Aman diulang: setiap baris langkah/detak punya penanda `uid` tetap
/// (`hc_langkah_20261012`), jadi impor kedua hanya memperbarui angka yang
/// berubah. Tidur memakai kunci tanggal (hari bangun) — catatan tidur yang
/// ditulis pengguna sendiri TIDAK ditimpa.
library;

import 'package:drift/drift.dart';

import '../../data/database/database.dart';
import '../../data/repository/kesehatan_repository.dart';
import 'health_connect.dart';

const String catatanImpor = 'Health Connect';

/// Jenis `ukuran_tubuh` yang dipakai hasil impor.
const String jenisLangkah = 'langkah';
const String jenisDetakHarian = 'detak_harian';

class RingkasImpor {
  const RingkasImpor({
    this.langkahBaru = 0,
    this.langkahDiperbarui = 0,
    this.detakBaru = 0,
    this.detakDiperbarui = 0,
    this.tidurBaru = 0,
    this.tidurDiperbarui = 0,
    this.tidurDilewati = 0,
  });

  final int langkahBaru;
  final int langkahDiperbarui;
  final int detakBaru;
  final int detakDiperbarui;
  final int tidurBaru;
  final int tidurDiperbarui;

  /// Malam yang sudah punya catatan tidur buatan pengguna → tidak ditimpa.
  final int tidurDilewati;

  int get totalBaru =>
      langkahBaru + detakBaru + tidurBaru;
  int get totalDiperbarui =>
      langkahDiperbarui + detakDiperbarui + tidurDiperbarui;
  bool get adaPerubahan => totalBaru + totalDiperbarui > 0;
}

class ImporKesehatan {
  ImporKesehatan({required this.db, required this.kesehatan});

  final AppDatabase db;
  final KesehatanRepository kesehatan;

  Future<RingkasImpor> simpan(HasilBacaKesehatan hasil) async {
    var langkahBaru = 0, langkahUbah = 0;
    var detakBaru = 0, detakUbah = 0;
    var tidurBaru = 0, tidurUbah = 0, tidurLewat = 0;

    for (final b in hasil.langkah) {
      final r = await _simpanUkuran(
        jenis: jenisLangkah,
        nilai: b.jumlah.toDouble(),
        satuan: 'langkah',
        tanggal: b.tanggal,
        uid: uidImpor(jenisLangkah, b.tanggal),
      );
      if (r == _Hasil.baru) langkahBaru++;
      if (r == _Hasil.diubah) langkahUbah++;
    }

    for (final b in hasil.detak) {
      final r = await _simpanUkuran(
        jenis: jenisDetakHarian,
        nilai: (b.rerata * 10).roundToDouble() / 10,
        satuan: 'bpm',
        tanggal: b.tanggal,
        uid: uidImpor(jenisDetakHarian, b.tanggal),
      );
      if (r == _Hasil.baru) detakBaru++;
      if (r == _Hasil.diubah) detakUbah++;
    }

    for (final s in hasil.tidur) {
      if (s.durasiMenit < 1) continue;
      final ada = await kesehatan.tidurMalam(s.tanggal);
      if (ada != null && (ada.catatan ?? '') != catatanImpor) {
        // Catatan buatan pengguna sendiri: jangan ditimpa.
        tidurLewat++;
        continue;
      }
      if (ada != null && _tidurSama(ada, s)) {
        // Sudah persis sama dengan hasil impor sebelumnya — tidak dihitung.
        continue;
      }
      await kesehatan.simpanTidur(
        tanggal: s.tanggal,
        jamTidur: s.mulai,
        jamBangun: s.selesai,
        durasiMenit: s.durasiMenit,
        catatan: catatanImpor,
      );
      if (ada == null) {
        tidurBaru++;
      } else {
        tidurUbah++;
      }
    }

    return RingkasImpor(
      langkahBaru: langkahBaru,
      langkahDiperbarui: langkahUbah,
      detakBaru: detakBaru,
      detakDiperbarui: detakUbah,
      tidurBaru: tidurBaru,
      tidurDiperbarui: tidurUbah,
      tidurDilewati: tidurLewat,
    );
  }

  /// Apakah baris tidur yang ada sudah sama dengan sesi dari Health Connect.
  /// Jam disimpan tanpa detik oleh `simpanTidur`, jadi dibandingkan per menit.
  bool _tidurSama(TidurData ada, SesiTidur s) =>
      ada.durasiMenit == s.durasiMenit &&
      ada.jamTidur.hour == s.mulai.hour &&
      ada.jamTidur.minute == s.mulai.minute &&
      ada.jamBangun.hour == s.selesai.hour &&
      ada.jamBangun.minute == s.selesai.minute;

  /// Tulis satu baris `ukuran_tubuh` dengan penanda `uid` tetap.
  Future<_Hasil> _simpanUkuran({
    required String jenis,
    required double nilai,
    required String satuan,
    required DateTime tanggal,
    required String uid,
  }) async {
    final ada = await (db.select(db.ukuranTubuh)
          ..where((t) => t.uid.equals(uid)))
        .getSingleOrNull();
    final hari = awalHari(tanggal);
    if (ada != null) {
      if ((ada.nilai - nilai).abs() < 0.05) return _Hasil.sama;
      await (db.update(db.ukuranTubuh)..where((t) => t.id.equals(ada.id)))
          .write(UkuranTubuhCompanion(nilai: Value(nilai)));
      return _Hasil.diubah;
    }
    await db.into(db.ukuranTubuh).insert(UkuranTubuhCompanion.insert(
          jenis: jenis,
          nilai: nilai,
          satuan: Value(satuan),
          tanggal: hari,
          uid: Value(uid),
          catatan: const Value(catatanImpor),
        ));
    return _Hasil.baru;
  }
}

enum _Hasil { baru, diubah, sama }
