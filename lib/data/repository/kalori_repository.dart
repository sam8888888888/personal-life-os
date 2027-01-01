/// Penyimpanan menu Kalori: profil (berat/tinggi/umur), catatan pembakaran,
/// asupan makanan berkalori, dan ringkasan harian.
///
/// Prinsip: semua angka PERKIRAAN. Tidak ada target diet otomatis dan tidak
/// ada kalimat yang menghakimi makanan atau olahraga pengguna.
library;

import 'package:drift/drift.dart';

import '../../core/kesehatan/kalori.dart';
import '../../core/utils/waktu.dart';
import '../database/database.dart';
import 'pengaturan_repository.dart';

const String kunciKaloriBerat = 'kalori.berat_kg';
const String kunciKaloriTinggi = 'kalori.tinggi_cm';
const String kunciKaloriUmur = 'kalori.umur';
const String kunciKaloriLaki = 'kalori.laki_laki';
const String kunciKaloriFaktor = 'kalori.faktor_aktivitas';

/// Data diri untuk hitungan BMR. Semua boleh kosong.
class ProfilKalori {
  const ProfilKalori({
    this.beratKg,
    this.tinggiCm,
    this.umur,
    this.lakiLaki = true,
    this.faktor = 1.375,
  });

  final double? beratKg;
  final double? tinggiCm;
  final int? umur;
  final bool lakiLaki;
  final double faktor;

  bool get lengkap =>
      beratKg != null &&
      beratKg! > 0 &&
      tinggiCm != null &&
      tinggiCm! > 0 &&
      umur != null &&
      umur! >= 5;

  ProfilKalori salin({
    double? beratKg,
    double? tinggiCm,
    int? umur,
    bool? lakiLaki,
    double? faktor,
  }) =>
      ProfilKalori(
        beratKg: beratKg ?? this.beratKg,
        tinggiCm: tinggiCm ?? this.tinggiCm,
        umur: umur ?? this.umur,
        lakiLaki: lakiLaki ?? this.lakiLaki,
        faktor: faktor ?? this.faktor,
      );
}

/// Satu baris pembakaran yang sudah tercatat.
class BarisBakar {
  const BarisBakar({required this.data, this.aktivitas});

  final Aktivita data;
  final AktivitasKalori? aktivitas;

  String get label => aktivitas?.label ?? data.jenis;
  double get kalori => data.kalori ?? 0;
}

/// Ringkasan kalori satu hari.
class RingkasanKalori {
  const RingkasanKalori({
    required this.tanggal,
    this.bmr,
    this.aktivitas = 0,
    this.tidurMenit = 0,
    this.masuk = 0,
    this.jumlahBakar = 0,
    this.jumlahMakanBerKalori = 0,
    this.faktor = 1.375,
  });

  final DateTime tanggal;

  /// BMR 24 jam (kkal); null bila profil belum lengkap.
  final double? bmr;

  /// Total kalori dari aktivitas yang dicatat hari itu.
  final double aktivitas;

  /// Lama tidur hari itu (menit) menurut tabel `tidur`.
  final int tidurMenit;

  /// Total kalori masuk dari `catatan_makan` hari itu.
  final double masuk;

  final int jumlahBakar;
  final int jumlahMakanBerKalori;

  /// Tingkat aktivitas harian yang dipilih pengguna (pengali BMR).
  final double faktor;

  bool get adaData =>
      bmr != null || aktivitas > 0 || masuk > 0 || tidurMenit > 0;

  /// Kalori yang terpakai saat tidur (bagian dari BMR — tidak dijumlahkan dua
  /// kali ke total keluar).
  double? get tidurKalori {
    final b = bmr;
    if (b == null || tidurMenit <= 0) return null;
    return kaloriTidur(bmr: b, jamTidur: tidurMenit / 60);
  }

  /// Perkiraan kebutuhan harian = BMR × tingkat aktivitas. Angka PEMBANDING
  /// (sudah mencakup seluruh kegiatan sehari-hari), bukan target diet.
  double? get kebutuhanHarian {
    final b = bmr;
    if (b == null) return null;
    return b * faktor;
  }

  /// Total perkiraan keluar: BMR 24 jam + aktivitas.
  double? get keluar {
    final b = bmr;
    if (b == null) return null;
    return b + aktivitas;
  }

  /// Selisih masuk − keluar; null bila keluar belum bisa dihitung.
  double? get selisih {
    final k = keluar;
    if (k == null) return null;
    return masuk - k;
  }

}

class KaloriRepository {
  KaloriRepository(this.db, this.pengaturan, {DateTime Function()? jamSekarang})
      : _jam = jamSekarang ?? waktuSekarang;

  final AppDatabase db;
  final PengaturanRepository pengaturan;
  final DateTime Function() _jam;

  DateTime _awalHari(DateTime t) => DateTime(t.year, t.month, t.day);
  DateTime _akhirHari(DateTime t) => DateTime(t.year, t.month, t.day + 1);

  // ── profil ──────────────────────────────────────────────────────────────
  Future<ProfilKalori> bacaProfil() async {
    double? angka(String? t) => double.tryParse((t ?? '').trim());
    final berat = angka(await pengaturan.baca(kunciKaloriBerat));
    final tinggi = angka(await pengaturan.baca(kunciKaloriTinggi));
    final umur = int.tryParse((await pengaturan.baca(kunciKaloriUmur) ?? '').trim());
    final laki = (await pengaturan.baca(kunciKaloriLaki)) ?? 'ya';
    final faktor = angka(await pengaturan.baca(kunciKaloriFaktor));
    return ProfilKalori(
      beratKg: berat,
      tinggiCm: tinggi,
      umur: umur,
      lakiLaki: laki != 'tidak',
      faktor: faktor ?? faktorAktivitasBawaan().nilai,
    );
  }

  Future<void> simpanProfil(ProfilKalori p) async {
    if (p.beratKg != null && (p.beratKg! < 20 || p.beratKg! > 400)) {
      throw GalatKalori('Berat badan harus 20–400 kg.');
    }
    if (p.tinggiCm != null && (p.tinggiCm! < 80 || p.tinggiCm! > 250)) {
      throw GalatKalori('Tinggi badan harus 80–250 cm.');
    }
    if (p.umur != null && (p.umur! < 5 || p.umur! > 120)) {
      throw GalatKalori('Umur harus 5–120 tahun.');
    }
    Future<void> tulis(String kunci, String? nilai) async {
      if (nilai == null || nilai.isEmpty) {
        await pengaturan.hapusPengaturan(kunci);
      } else {
        await pengaturan.simpan(kunci, nilai);
      }
    }

    await tulis(kunciKaloriBerat, p.beratKg?.toString());
    await tulis(kunciKaloriTinggi, p.tinggiCm?.toString());
    await tulis(kunciKaloriUmur, p.umur?.toString());
    await tulis(kunciKaloriLaki, p.lakiLaki ? 'ya' : 'tidak');
    await tulis(kunciKaloriFaktor, p.faktor.toString());
  }

  // ── pembakaran ──────────────────────────────────────────────────────────
  /// Hitung (tanpa menyimpan) — dipakai layar untuk menampilkan angka dulu.
  double? hitung({
    required AktivitasKalori aktivitas,
    required ProfilKalori profil,
    double? menit,
    double? km,
    int? ulangan,
  }) =>
      kaloriAktivitas(
        aktivitas,
        beratKg: profil.beratKg,
        menit: menit,
        km: km,
        ulangan: ulangan,
      );

  Future<Aktivita> catatBakar({
    required AktivitasKalori aktivitas,
    required ProfilKalori profil,
    DateTime? waktu,
    double? menit,
    double? km,
    int? ulangan,
    String? catatan,
  }) async {
    final kalori = hitung(
      aktivitas: aktivitas,
      profil: profil,
      menit: menit,
      km: km,
      ulangan: ulangan,
    );
    if (kalori == null || kalori <= 0) {
      throw GalatKalori(
        'Angka belum lengkap. Isi berat badan di Profil dan jumlah aktivitasnya.',
      );
    }
    // Batas masuk akal — menolak salah ketik (mis. 100000 menit) yang membuat
    // ringkasan harian tidak masuk akal.
    if (menit != null && menit > 1440) {
      throw GalatKalori('Satu aktivitas paling lama 1.440 menit (24 jam).');
    }
    if (km != null && km > 500) {
      throw GalatKalori('Jarak satu aktivitas paling jauh 500 km.');
    }
    if (ulangan != null && ulangan > 20000) {
      throw GalatKalori('Jumlah ulangan paling banyak 20.000.');
    }
    if (kalori > 20000) {
      throw GalatKalori('Hasil kalori tidak masuk akal — periksa lagi angkanya.');
    }
    final jam = jamAktivitas(aktivitas, menit: menit, km: km, ulangan: ulangan) ?? 0;
    final durasiMenit = (jam * 60).round();
    final intensitas = aktivitas.met < 3
        ? 'ringan'
        : (aktivitas.met < 6 ? 'sedang' : 'berat');
    return db.into(db.aktivitas).insertReturning(AktivitasCompanion.insert(
          jenis: aktivitas.kode,
          durasiMenit: durasiMenit < 1 ? 1 : durasiMenit,
          jarakKm: Value(km),
          intensitas: Value(intensitas),
          tanggal: _awalHari(waktu ?? _jam()),
          catatan: Value(catatan?.trim().isEmpty ?? true ? null : catatan!.trim()),
          kalori: Value(kalori),
          met: Value(aktivitas.met),
          ulangan: Value(ulangan),
          satuanHitung: Value(aktivitas.mode.name),
        ));
  }

  /// Pembakaran yang tercatat pada satu hari (hanya baris berkalori).
  Future<List<BarisBakar>> daftarBakar(DateTime hari) async {
    final awal = _awalHari(hari);
    final baris = await (db.select(db.aktivitas)
          ..where((a) =>
              a.tanggal.isBiggerOrEqualValue(awal) &
              a.tanggal.isSmallerThanValue(_akhirHari(hari)) &
              a.kalori.isNotNull())
          ..orderBy([(a) => OrderingTerm.desc(a.tanggal)]))
        .get();
    return <BarisBakar>[
      for (final b in baris)
        BarisBakar(data: b, aktivitas: cariAktivitasKalori(b.jenis)),
    ];
  }

  Future<int> hapusBakar(int id) =>
      (db.delete(db.aktivitas)..where((a) => a.id.equals(id))).go();

  // ── makanan ─────────────────────────────────────────────────────────────
  Future<List<CatatanMakanData>> daftarMakan(DateTime hari) {
    final awal = _awalHari(hari);
    return (db.select(db.catatanMakan)
          ..where((m) =>
              m.waktu.isBiggerOrEqualValue(awal) &
              m.waktu.isSmallerThanValue(_akhirHari(hari)))
          ..orderBy([(m) => OrderingTerm.desc(m.waktu)]))
        .get();
  }

  /// Simpan/ubah kalori satu catatan makan.
  Future<int> aturKaloriMakan(int id, double? kalori) async {
    if (kalori != null && (kalori < 0 || kalori > 20000)) {
      throw GalatKalori('Kalori makanan harus 0–20.000 kkal.');
    }
    return (db.update(db.catatanMakan)..where((m) => m.id.equals(id)))
        .write(CatatanMakanCompanion(kalori: Value(kalori)));
  }

  // ── ringkasan ───────────────────────────────────────────────────────────
  Future<RingkasanKalori> ringkasanHari(DateTime hari, {ProfilKalori? profil}) async {
    final p = profil ?? await bacaProfil();
    final bmr = bmrMifflin(
      beratKg: p.beratKg,
      tinggiCm: p.tinggiCm,
      umur: p.umur,
      lakiLaki: p.lakiLaki,
    );
    final bakar = await daftarBakar(hari);
    final makan = await daftarMakan(hari);
    final masuk = makan.fold<double>(0, (s, m) => s + (m.kalori ?? 0));
    final berKalori = makan.where((m) => (m.kalori ?? 0) > 0).length;

    final awal = _awalHari(hari);
    final tidur = await (db.select(db.tidur)
          ..where((t) => t.tanggal.equals(awal)))
        .getSingleOrNull();

    return RingkasanKalori(
      tanggal: awal,
      bmr: bmr,
      aktivitas: bakar.fold<double>(0, (s, b) => s + b.kalori),
      tidurMenit: tidur?.durasiMenit ?? 0,
      masuk: masuk,
      jumlahBakar: bakar.length,
      jumlahMakanBerKalori: berKalori,
      faktor: p.faktor,
    );
  }
}

class GalatKalori implements Exception {
  GalatKalori(this.pesan);

  final String pesan;

  @override
  String toString() => pesan;
}
