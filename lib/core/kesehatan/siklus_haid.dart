/// Perhitungan siklus haid — murni (tanpa basis data, tanpa jam sistem).
///
/// Batas aman: ini HANYA aritmetika dari catatan pengguna (selisih hari antar
/// hari pertama haid). Tidak ada diagnosis, tidak ada saran obat, dan hasilnya
/// BUKAN alat kontrasepsi — itu ditulis apa adanya di layar.
library;

/// Satu baris riwayat haid yang sudah ada di catatan.
class RiwayatSiklus {
  const RiwayatSiklus({required this.mulai, this.selesai});

  final DateTime mulai;
  final DateTime? selesai;

  /// Jumlah hari haid (1 = hari pertama saja). Null bila belum dicatat selesai.
  int? get lamaHaid => selesai == null
      ? null
      : hariSaja(selesai!).difference(hariSaja(mulai)).inDays + 1;
}

/// Tanggal tanpa jam.
DateTime hariSaja(DateTime w) => DateTime(w.year, w.month, w.day);

/// Rentang lazim siklus yang dipakai menghitung rata-rata (di luar ini
/// dianggap catatan yang belum lengkap, bukan penilaian klinis).
const int batasSiklusPendek = 15;
const int batasSiklusPanjang = 60;

/// Siklus bawaan bila belum ada dua catatan untuk dibandingkan.
const int siklusBawaan = 28;

/// Lama haid bawaan bila belum ada catatan yang selesai.
const int lamaHaidBawaan = 5;

/// Hasil hitungan siklus.
class RingkasSiklus {
  const RingkasSiklus({
    required this.rataSiklus,
    required this.rataLamaHaid,
    required this.jumlahSiklus,
    this.berikutnya,
    this.suburMulai,
    this.suburSelesai,
    this.sedangHaid = false,
    this.hariKe,
    this.pakaiBawaan = false,
  });

  /// Rata-rata panjang siklus (hari).
  final int rataSiklus;

  /// Rata-rata lama haid (hari).
  final int rataLamaHaid;

  /// Berapa siklus yang benar-benar dipakai menghitung rata-rata.
  final int jumlahSiklus;

  /// Perkiraan hari pertama haid berikutnya.
  final DateTime? berikutnya;

  /// Jendela perkiraan subur: [suburMulai] s.d. [suburSelesai].
  final DateTime? suburMulai;
  final DateTime? suburSelesai;

  /// Hari ini masih dalam rentang haid yang tercatat.
  final bool sedangHaid;

  /// Hari ke-N haid yang sedang berlangsung.
  final int? hariKe;

  /// true = belum cukup data, hitungan memakai nilai bawaan (28 & 5).
  final bool pakaiBawaan;

  /// Sisa hari menuju perkiraan haid berikutnya (boleh negatif = terlewat).
  int? sisaHari(DateTime sekarang) => berikutnya == null
      ? null
      : hariSaja(berikutnya!).difference(hariSaja(sekarang)).inDays;
}

/// Hitung ringkasan siklus dari [riwayat] pada tanggal [sekarang].
RingkasSiklus hitungRingkasSiklus(
  List<RiwayatSiklus> riwayat, {
  required DateTime sekarang,
}) {
  final hariIni = hariSaja(sekarang);

  // Hari pertama unik, urut lama → baru.
  final mulai = <DateTime>[];
  for (final r in riwayat) {
    final m = hariSaja(r.mulai);
    if (!mulai.contains(m)) mulai.add(m);
  }
  mulai.sort();

  // Panjang siklus: selisih antar hari pertama yang berurutan.
  final siklus = <int>[];
  for (int i = 1; i < mulai.length; i++) {
    final beda = mulai[i].difference(mulai[i - 1]).inDays;
    if (beda >= batasSiklusPendek && beda <= batasSiklusPanjang) {
      siklus.add(beda);
    }
  }
  final dipakai = siklus.length > 6 ? siklus.sublist(siklus.length - 6) : siklus;
  final rataSiklus = dipakai.isEmpty
      ? siklusBawaan
      : (dipakai.reduce((a, b) => a + b) / dipakai.length).round();

  // Lama haid.
  final lama = <int>[
    for (final r in riwayat)
      if (r.lamaHaid != null && r.lamaHaid! >= 1 && r.lamaHaid! <= 15)
        r.lamaHaid!,
  ];
  final rataLama = lama.isEmpty
      ? lamaHaidBawaan
      : (lama.reduce((a, b) => a + b) / lama.length).round();

  if (mulai.isEmpty) {
    return RingkasSiklus(
      rataSiklus: rataSiklus,
      rataLamaHaid: rataLama,
      jumlahSiklus: 0,
      pakaiBawaan: true,
    );
  }

  final terakhir = mulai.last;

  // Sedang haid? Hari ini jatuh di rentang haid yang tercatat & belum ditutup.
  RiwayatSiklus? barisTerakhir;
  for (final r in riwayat) {
    if (hariSaja(r.mulai) == terakhir) barisTerakhir = r;
  }
  final selesaiTerakhir = barisTerakhir?.selesai;
  final batasAkhir = selesaiTerakhir != null
      ? hariSaja(selesaiTerakhir)
      : terakhir.add(Duration(days: rataLama - 1));
  final sedangHaid =
      !hariIni.isBefore(terakhir) && !hariIni.isAfter(batasAkhir);
  final hariKe = sedangHaid ? hariIni.difference(terakhir).inDays + 1 : null;

  // Perkiraan haid berikutnya: maju terus sampai melewati hari ini.
  DateTime berikutnya = terakhir.add(Duration(days: rataSiklus));
  int putaran = 0;
  while (!berikutnya.isAfter(hariIni) && putaran < 24) {
    berikutnya = berikutnya.add(Duration(days: rataSiklus));
    putaran++;
  }

  // Jendela subur: perkiraan ovulasi (H-14 dari haid berikutnya) ± 2 hari.
  final ovulasi = berikutnya.subtract(const Duration(days: 14));
  final suburMulai = ovulasi.subtract(const Duration(days: 2));
  final suburSelesai = ovulasi.add(const Duration(days: 2));

  return RingkasSiklus(
    rataSiklus: rataSiklus,
    rataLamaHaid: rataLama,
    jumlahSiklus: dipakai.length,
    berikutnya: berikutnya,
    suburMulai: suburMulai,
    suburSelesai: suburSelesai,
    sedangHaid: sedangHaid,
    hariKe: hariKe,
    pakaiBawaan: dipakai.isEmpty,
  );
}

/// Semua hari yang tercatat sebagai hari haid (dari mulai s.d. selesai, atau
/// memakai [lamaHaidBawaan] bila belum ditutup) — dipakai kalender.
Set<DateTime> hariHaid(List<RiwayatSiklus> riwayat, {int? lamaBawaan}) {
  final keluar = <DateTime>{};
  final bawaan = lamaBawaan ?? lamaHaidBawaan;
  for (final r in riwayat) {
    final awal = hariSaja(r.mulai);
    final akhir = r.selesai == null
        ? awal.add(Duration(days: bawaan - 1))
        : hariSaja(r.selesai!);
    var d = awal;
    var n = 0;
    while (!d.isAfter(akhir) && n < 20) {
      keluar.add(d);
      d = d.add(const Duration(days: 1));
      n++;
    }
  }
  return keluar;
}
