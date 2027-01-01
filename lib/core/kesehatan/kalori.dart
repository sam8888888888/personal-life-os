/// Hitungan kalori: pembakaran aktivitas, BMR, tidur, dan asupan.
///
/// Semua ANGKA PERKIRAAN, bukan pengukuran. Dasar hitungan:
///  • MET (Metabolic Equivalent of Task) dari **2024 Adult Compendium of
///    Physical Activities** (kode dicantumkan di tiap aktivitas);
///    rumus: kkal = MET × berat (kg) × jam.
///  • BMR memakai rumus **Mifflin-St Jeor** (1990):
///    laki-laki 10·bb + 6,25·tb − 5·umur + 5; perempuan −161.
///  • Tidur: laju metabolisme semalam ≈ 0,95 × BMR (PubMed 3378547).
///    Angka tidur SUDAH termasuk di dalam BMR 24 jam — tidak dijumlahkan dua
///    kali; yang ditampilkan hanya bagian BMR yang terpakai saat tidur.
///
/// Tidak ada penilaian, tidak ada target diet otomatis, tidak ada saran medis.
library;

/// Cara pengguna memasukkan jumlah aktivitas.
enum ModeHitung { menit, km, ulangan }

/// Satu aktivitas dalam daftar kalori.
class AktivitasKalori {
  const AktivitasKalori({
    required this.kode,
    required this.label,
    required this.met,
    required this.mode,
    required this.sumber,
    this.kph,
    this.detikPerUlangan,
  });

  /// Kode tetap yang disimpan di kolom `aktivitas.jenis`.
  final String kode;

  /// Kalimat yang juga menjadi kunci kamus.
  final String label;

  /// Nilai MET (2024 Adult Compendium).
  final double met;

  final ModeHitung mode;

  /// Kode aktivitas Compendium (jejak sumber).
  final String sumber;

  /// Kecepatan khas untuk mode jarak (km/jam).
  final double? kph;

  /// Perkiraan detik per ulangan untuk mode ulangan.
  final int? detikPerUlangan;
}

/// Daftar aktivitas yang didukung.
const List<AktivitasKalori> daftarAktivitasKalori = <AktivitasKalori>[
  // ── per menit ─────────────────────────────────────────────────────────
  AktivitasKalori(
      kode: 'jalan_santai',
      label: 'Jalan santai (3 km/j)',
      met: 3.0,
      mode: ModeHitung.menit,
      sumber: '17170'),
  AktivitasKalori(
      kode: 'jalan_cepat',
      label: 'Jalan cepat (5,6 km/j)',
      met: 4.8,
      mode: ModeHitung.menit,
      sumber: '17200'),
  AktivitasKalori(
      kode: 'lari_santai',
      label: 'Lari santai (jogging)',
      met: 7.5,
      mode: ModeHitung.menit,
      sumber: '12020'),
  AktivitasKalori(
      kode: 'bersepeda',
      label: 'Bersepeda (umum)',
      met: 7.0,
      mode: ModeHitung.menit,
      sumber: '01014'),
  AktivitasKalori(
      kode: 'sepeda_statis',
      label: 'Sepeda statis (gym)',
      met: 6.8,
      mode: ModeHitung.menit,
      sumber: '01200'),
  AktivitasKalori(
      kode: 'renang_santai',
      label: 'Berenang santai',
      met: 6.0,
      mode: ModeHitung.menit,
      sumber: '18310'),
  AktivitasKalori(
      kode: 'renang_aktif',
      label: 'Berenang aktif (gaya bebas, cepat)',
      met: 9.8,
      mode: ModeHitung.menit,
      sumber: '18230'),
  AktivitasKalori(
      kode: 'yoga',
      label: 'Yoga (hatha)',
      met: 2.3,
      mode: ModeHitung.menit,
      sumber: '02150'),
  AktivitasKalori(
      kode: 'power_yoga',
      label: 'Power yoga',
      met: 4.0,
      mode: ModeHitung.menit,
      sumber: '02160'),
  AktivitasKalori(
      kode: 'angkat_beban',
      label: 'Latihan beban (gym)',
      met: 6.0,
      mode: ModeHitung.menit,
      sumber: '02050'),
  AktivitasKalori(
      kode: 'aerobik',
      label: 'Senam aerobik',
      met: 7.3,
      mode: ModeHitung.menit,
      sumber: '02000'),
  AktivitasKalori(
      kode: 'elliptical',
      label: 'Elliptical (sedang)',
      met: 5.0,
      mode: ModeHitung.menit,
      sumber: '02048'),
  AktivitasKalori(
      kode: 'lompat_tali',
      label: 'Lompat tali',
      met: 11.0,
      mode: ModeHitung.menit,
      sumber: '02068'),
  AktivitasKalori(
      kode: 'futsal',
      label: 'Futsal',
      met: 7.8,
      mode: ModeHitung.menit,
      sumber: '15195'),
  AktivitasKalori(
      kode: 'sepak_bola',
      label: 'Sepak bola',
      met: 8.0,
      mode: ModeHitung.menit,
      sumber: '15210'),
  AktivitasKalori(
      kode: 'bulu_tangkis',
      label: 'Bulu tangkis (santai)',
      met: 5.5,
      mode: ModeHitung.menit,
      sumber: '15030'),
  AktivitasKalori(
      kode: 'basket',
      label: 'Basket',
      met: 7.5,
      mode: ModeHitung.menit,
      sumber: '15055'),

  // ── per jarak ─────────────────────────────────────────────────────────
  AktivitasKalori(
      kode: 'lari_5k',
      label: 'Lari 5 km (9,5 km/j)',
      met: 9.3,
      mode: ModeHitung.km,
      kph: 9.5,
      sumber: '12050'),
  AktivitasKalori(
      kode: 'jalan_5k',
      label: 'Jalan cepat 5 km (5,6 km/j)',
      met: 4.8,
      mode: ModeHitung.km,
      kph: 5.6,
      sumber: '17200'),
  AktivitasKalori(
      kode: 'sepeda_15k',
      label: 'Sepeda 15 km (16 km/j)',
      met: 6.8,
      mode: ModeHitung.km,
      kph: 16.0,
      sumber: '01020'),

  // ── per ulangan ───────────────────────────────────────────────────────
  AktivitasKalori(
      kode: 'push_up',
      label: 'Push up',
      met: 3.8,
      mode: ModeHitung.ulangan,
      detikPerUlangan: 3,
      sumber: '02022'),
  AktivitasKalori(
      kode: 'push_up_kuat',
      label: 'Push up cepat / burpee',
      met: 7.5,
      mode: ModeHitung.ulangan,
      detikPerUlangan: 3,
      sumber: '02020'),
  AktivitasKalori(
      kode: 'sit_up',
      label: 'Sit up / crunch',
      met: 3.8,
      mode: ModeHitung.ulangan,
      detikPerUlangan: 3,
      sumber: '02022'),
  AktivitasKalori(
      kode: 'squat',
      label: 'Squat tanpa beban',
      met: 6.5,
      mode: ModeHitung.ulangan,
      detikPerUlangan: 3,
      sumber: '02057'),
];

/// Nama yang ditampilkan untuk satu baris aktivitas: kode menu Kalori
/// (`push_up`, `lari_5k`) diterjemahkan jadi kalimat; jenis tulisan pengguna
/// sendiri dikembalikan apa adanya.
String labelJenisAktivitas(String jenis) =>
    cariAktivitasKalori(jenis)?.label ?? jenis;

AktivitasKalori? cariAktivitasKalori(String kode) {
  for (final a in daftarAktivitasKalori) {
    if (a.kode == kode) return a;
  }
  return null;
}

/// kkal = MET × berat (kg) × jam.
double kaloriDariMet({
  required double met,
  required double beratKg,
  required double jam,
}) =>
    met * beratKg * jam;

/// Lama aktivitas dalam jam menurut cara hitungnya; null bila angka belum sah.
double? jamAktivitas(
  AktivitasKalori a, {
  double? menit,
  double? km,
  int? ulangan,
}) {
  switch (a.mode) {
    case ModeHitung.menit:
      if (menit == null || menit <= 0) return null;
      return menit / 60;
    case ModeHitung.km:
      final cepat = a.kph;
      if (km == null || km <= 0 || cepat == null || cepat <= 0) return null;
      return km / cepat;
    case ModeHitung.ulangan:
      final detik = a.detikPerUlangan;
      if (ulangan == null || ulangan <= 0 || detik == null || detik <= 0) {
        return null;
      }
      return ulangan * detik / 3600;
  }
}

/// Perkiraan kalori satu aktivitas; null bila angka belum lengkap.
double? kaloriAktivitas(
  AktivitasKalori a, {
  required double? beratKg,
  double? menit,
  double? km,
  int? ulangan,
}) {
  if (beratKg == null || beratKg <= 0) return null;
  final jam = jamAktivitas(a, menit: menit, km: km, ulangan: ulangan);
  if (jam == null) return null;
  return kaloriDariMet(met: a.met, beratKg: beratKg, jam: jam);
}

/// BMR Mifflin-St Jeor (kkal/hari); null bila data belum lengkap.
double? bmrMifflin({
  double? beratKg,
  double? tinggiCm,
  int? umur,
  required bool lakiLaki,
}) {
  if (beratKg == null || beratKg <= 0) return null;
  if (tinggiCm == null || tinggiCm <= 0) return null;
  if (umur == null || umur < 5 || umur > 120) return null;
  final dasar = 10 * beratKg + 6.25 * tinggiCm - 5 * umur;
  return dasar + (lakiLaki ? 5 : -161);
}

/// Kalori yang terpakai saat tidur (bagian dari BMR 24 jam).
/// Laju metabolisme semalam ≈ 0,95 × BMR.
double kaloriTidur({required double bmr, required double jamTidur}) {
  if (bmr <= 0 || jamTidur <= 0) return 0;
  return bmr / 24 * jamTidur * 0.95;
}

/// Tingkat aktivitas harian untuk TDEE (faktor pengali BMR).
class FaktorAktivitas {
  const FaktorAktivitas(this.nilai, this.kunci);

  final double nilai;

  /// Kunci kamus sekaligus label.
  final String kunci;
}

const List<FaktorAktivitas> daftarFaktorAktivitas = <FaktorAktivitas>[
  FaktorAktivitas(1.2, 'Hampir tidak bergerak (banyak duduk)'),
  FaktorAktivitas(1.375, 'Olahraga ringan 1–3 hari seminggu'),
  FaktorAktivitas(1.55, 'Olahraga sedang 3–5 hari seminggu'),
  FaktorAktivitas(1.725, 'Olahraga berat 6–7 hari seminggu'),
  FaktorAktivitas(1.9, 'Pekerjaan fisik berat / latihan dua kali sehari'),
];

FaktorAktivitas faktorAktivitasBawaan() => daftarFaktorAktivitas[1];
