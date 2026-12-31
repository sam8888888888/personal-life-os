/// Rentang target gula darah & tekanan darah — murni (tanpa basis data).
///
/// Semua batas DIISI PENGGUNA SENDIRI (bawaan hanya contoh yang lazim ditulis
/// di buku kontrol). Aplikasi tidak menilai hasil lab, tidak memberi diagnosis,
/// dan tidak menyarankan obat.
library;

/// Batas target yang dipakai di layar. Semua bisa diubah pengguna.
class TargetVital {
  const TargetVital({
    this.gulaPuasaMin = 80,
    this.gulaPuasaMaks = 130,
    this.gulaSesudahMaks = 180,
    this.sistolikMaks = 130,
    this.diastolikMaks = 80,
  });

  /// Gula darah saat puasa (mg/dL): batas bawah & atas.
  final int gulaPuasaMin;
  final int gulaPuasaMaks;

  /// Gula darah sesudah makan (mg/dL): batas atas.
  final int gulaSesudahMaks;

  /// Tekanan darah: batas atas sistolik & diastolik (mmHg).
  final int sistolikMaks;
  final int diastolikMaks;

  TargetVital salin({
    int? gulaPuasaMin,
    int? gulaPuasaMaks,
    int? gulaSesudahMaks,
    int? sistolikMaks,
    int? diastolikMaks,
  }) =>
      TargetVital(
        gulaPuasaMin: gulaPuasaMin ?? this.gulaPuasaMin,
        gulaPuasaMaks: gulaPuasaMaks ?? this.gulaPuasaMaks,
        gulaSesudahMaks: gulaSesudahMaks ?? this.gulaSesudahMaks,
        sistolikMaks: sistolikMaks ?? this.sistolikMaks,
        diastolikMaks: diastolikMaks ?? this.diastolikMaks,
      );
}

/// Hasil hitungan sederhana sekumpulan bacaan.
class HasilRentang {
  const HasilRentang({
    required this.jumlah,
    required this.dalamRentang,
    this.rataRata,
  });

  final int jumlah;
  final int dalamRentang;

  /// Null bila belum ada bacaan.
  final double? rataRata;

  /// Persen bacaan yang masuk rentang; null bila belum ada bacaan.
  double? get persen =>
      jumlah == 0 ? null : (dalamRentang / jumlah) * 100;

  bool get adaData => jumlah > 0;
}

/// Hitung berapa bacaan yang ada di antara [min] dan [maks] (inklusif).
HasilRentang hitungRentang(
  List<double> nilai, {
  required double min,
  required double maks,
}) {
  if (nilai.isEmpty) return const HasilRentang(jumlah: 0, dalamRentang: 0);
  final masuk = nilai.where((v) => v >= min && v <= maks).length;
  final total = nilai.reduce((a, b) => a + b);
  return HasilRentang(
    jumlah: nilai.length,
    dalamRentang: masuk,
    rataRata: total / nilai.length,
  );
}

/// Konteks bacaan gula darah yang bisa dipilih (teks disimpan apa adanya,
/// memakai kalimat aslinya supaya sama dengan kunci kamus).
const List<String> konteksGula = <String>[
  'Puasa',
  'Sebelum makan',
  'Sesudah makan',
  'Sewaktu',
  'Malam',
];

/// Rentang yang dipakai untuk satu bacaan gula: bacaan berkonteks "Puasa"
/// memakai rentang puasa; sisanya memakai batas sesudah makan.
List<double> batasGula(String? konteks, TargetVital t) {
  if (konteks == 'Puasa') return <double>[t.gulaPuasaMin.toDouble(), t.gulaPuasaMaks.toDouble()];
  return <double>[0, t.gulaSesudahMaks.toDouble()];
}

/// Bacaan tekanan darah masuk rentang bila sistolik ≤ batas atas SISTOLIK dan
/// diastolik ≤ batas atas DIASTOLIK (keduanya diisi pengguna).
bool tensiDalamRentang(int sistolik, int diastolik, TargetVital t) =>
    sistolik <= t.sistolikMaks && diastolik <= t.diastolikMaks;
