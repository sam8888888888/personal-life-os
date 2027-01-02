// Model & galat cadangan — dipecah dari ekspor_impor.dart (audit P3-5).
// Berkas ini bagian dari pustaka ekspor_impor.dart.
part of 'ekspor_impor.dart';

const String formatCadangan = 'plo-backup';

/// Penanda berkas cadangan yang **TERENKRIPSI** (amplop AES-256-GCM).
///
/// Berkas jenis ini hanya memuat metadata ringan (waktu, versi) di bagian luar
/// dan isi data di dalam amplop — sehingga berkas boleh dibagikan lewat
/// WhatsApp/Drive tanpa membocorkan keuangan, kesehatan, dan dokumen keluarga.
const String formatCadanganTerenkripsi = 'plo-backup-terenkripsi';

/// Panjang frasa sandi cadangan paling pendek.
const int panjangSandiCadanganMin = 8;

/// Versi aplikasi yang ditulis ke berkas cadangan.
///
/// Diambil dari SATU sumber kebenaran (`lib/core/versi.dart`), bukan dari
/// konstanta kedua di berkas ini: versi kedua itu dulu tertinggal ('1.0.0+1'
/// padahal pubspec sudah jauh di atasnya) sehingga berkas cadangan menulis
/// versi yang salah. Uji `test/versi_konsisten_test.dart` menjaga pubspec &
/// berkas ini tetap sinkron.
String get versiAplikasiCadangan => '${versi.versiAplikasi}+${versi.nomorBuild}';

/// Awalan nama berkas cadangan (dipakai juga saat mendaftar berkas).
const String awalanBerkasCadangan = 'plo_backup';

/// Penentu folder cadangan (bisa diganti saat pengujian).
typedef PenentuFolderCadangan = Future<Directory> Function();

/// Galat berkas cadangan — pesannya sudah siap tampil untuk pengguna.
class GalatCadangan implements Exception {
  const GalatCadangan(this.pesan);

  /// Kalimat Bahasa Indonesia yang menjelaskan masalah + keadaan data.
  final String pesan;

  @override
  String toString() => pesan;
}

/// Berkas cadangan terenkripsi meminta frasa sandi (belum diberikan).
///
/// Dipisah dari [GalatCadangan] supaya layar tahu bahwa yang dibutuhkan adalah
/// frasa sandi — bukan berkasnya yang rusak.
class GalatCadanganButuhSandi extends GalatCadangan {
  const GalatCadanganButuhSandi()
      : super('Berkas cadangan ini terenkripsi. Masukkan frasa sandi yang '
            'dipakai saat membuatnya. Data di perangkat Anda tidak diubah.');
}

/// Frasa sandi tidak cocok, atau isi amplop rusak.
class GalatCadanganSandiSalah extends GalatCadangan {
  const GalatCadanganSandiSalah()
      : super('Frasa sandi tidak cocok dengan berkas cadangan ini (atau '
            'berkasnya rusak). Data di perangkat Anda tidak diubah — silakan '
            'coba lagi dengan frasa sandi yang benar.');
}

/// Keterangan singkat satu berkas cadangan di folder dokumen aplikasi.
class BerkasCadangan {
  const BerkasCadangan({
    required this.nama,
    required this.path,
    required this.diubahPada,
    required this.ukuranByte,
  });

  final String nama;
  final String path;

  /// Waktu berkas terakhir diubah menurut sistem berkas.
  final DateTime diubahPada;

  /// Ukuran berkas dalam byte (untuk ditampilkan).
  final int ukuranByte;
}

/// Hasil ekspor: lokasi berkas + jumlah baris per tabel.
class HasilEkspor {
  const HasilEkspor({
    required this.path,
    required this.namaBerkas,
    required this.dibuatPada,
    required this.jumlahBaris,
    required this.totalBaris,
    this.terenkripsi = false,
  });

  final String path;
  final String namaBerkas;

  /// Waktu cadangan dibuat (dari sumber waktu aplikasi).
  final DateTime dibuatPada;

  /// Jumlah baris per nama tabel.
  final Map<String, int> jumlahBaris;

  /// Jumlah seluruh baris pada semua tabel.
  final int totalBaris;

  /// Apakah berkas ditulis TERENKRIPSI (amplop AES-256-GCM).
  final bool terenkripsi;
}

/// Hasil pemeriksaan berkas SEBELUM ada data yang diubah.
class PratinjauCadangan {
  const PratinjauCadangan({
    required this.path,
    required this.namaBerkas,
    required this.dibuatPada,
    required this.diubahBerkasPada,
    required this.versiSkema,
    required this.versiAplikasi,
    required this.jumlahBaris,
    required this.totalBaris,
    required this.catatanMigrasi,
    required this.tabelTanpaCadangan,
    required this.tabelTidakDikenal,
  });

  final String path;
  final String namaBerkas;

  /// Waktu berkas dibuat menurut isinya (null bila berkas lama belum memuat).
  final DateTime? dibuatPada;

  /// Waktu berkas diubah menurut sistem berkas (selalu ada).
  final DateTime diubahBerkasPada;

  /// Versi skema yang tertulis di berkas.
  final int versiSkema;

  /// Versi aplikasi yang membuat berkas (null bila tidak dicatat).
  final String? versiAplikasi;

  /// Jumlah baris per tabel menurut berkas.
  final Map<String, int> jumlahBaris;

  final int totalBaris;

  /// Catatan migrasi bila berkas memakai skema lebih lama dari aplikasi.
  final List<String> catatanMigrasi;

  /// Tabel aplikasi yang tidak ada di berkas (isinya menjadi kosong).
  final List<String> tabelTanpaCadangan;

  /// Tabel di berkas yang tidak dikenal aplikasi (diabaikan).
  final List<String> tabelTidakDikenal;

  /// True bila pengguna perlu diberi tahu ada bagian yang tidak ikut pulih.
  bool get adaCatatan =>
      catatanMigrasi.isNotEmpty ||
      tabelTanpaCadangan.isNotEmpty ||
      tabelTidakDikenal.isNotEmpty;
}

/// Hasil impor. `berhasil == false` berarti TIDAK ada data yang diubah.
class HasilImpor {
  const HasilImpor({
    required this.berhasil,
    required this.pesan,
    this.namaBerkas,
    this.jumlahBaris = const <String, int>{},
    this.jumlahBarisTerbaca = const <String, int>{},
    this.tabelTidakCocok = const <String>[],
    this.pathCadanganPengaman,
    this.catatanMigrasi = const <String>[],
    this.kolomDiabaikan = const <String>[],
  });

  final bool berhasil;
  final String pesan;
  final String? namaBerkas;

  /// Jumlah baris yang seharusnya tertulis (menurut berkas).
  final Map<String, int> jumlahBaris;

  /// Jumlah baris hasil pembacaan ulang setelah impor (bukti verifikasi).
  final Map<String, int> jumlahBarisTerbaca;

  /// Tabel yang jumlah barisnya tidak sama antara berkas dan hasil baca.
  final List<String> tabelTidakCocok;

  /// Cadangan pengaman yang dibuat sebelum data diubah.
  final String? pathCadanganPengaman;

  final List<String> catatanMigrasi;

  /// Kolom yang ada di berkas tetapi tidak dikenal aplikasi (diabaikan).
  final List<String> kolomDiabaikan;

  /// True bila angka di berkas dan angka hasil baca-balik sama.
  bool get hitunganCocok => berhasil && tabelTidakCocok.isEmpty;
}

/// Layanan inti ekspor & impor cadangan (FR-24).
