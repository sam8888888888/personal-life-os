/// Gelombang 3 — putar ulang MDEK (rotasi kunci) saat perangkat dicabut.
///
/// Kenapa rotasi wajib: kalau perangkat hilang hanya "dicabut" statusnya, ia
/// masih memegang MDEK lama dan **masih bisa membuka data yang sudah ada** —
/// atau data baru kalau MDEK tidak diganti. Karena itu saat mencabut:
///
/// 1. MDEK baru dibuat (`kunciDataBaru`).
/// 2. Semua baris `plo1:` dibuka dengan MDEK lama lalu disandikan ulang dengan
///    MDEK baru ([putarBarisTersandi]).
/// 3. MDEK baru dibungkus untuk perangkat-perangkat yang MASIH terdaftar +
///    recovery key, lalu amplop lama dibuang (`/v1/kunci/amplop`).
///
/// Perangkat yang dicabut tidak lagi punya jalur memperoleh MDEK baru.
///
/// Aturan gagal-tertutup: baris yang **tidak bisa** dibuka dengan MDEK lama
/// (rusak atau dari kunci lain) TIDAK ditimpa dan TIDAK dilewatkan diam-diam —
/// ia dilaporkan di [HasilRotasi.gagal] supaya tidak ada data hilang tanpa jejak.
library;

import 'enkripsi_sinkron.dart';

/// Hasil satu putaran rotasi.
class HasilRotasi {
  HasilRotasi({required this.baris, required this.berhasil, required this.gagal});

  /// Baris dengan isi yang sudah disandikan ulang (siap dikirim ke server).
  final List<Map<String, Object?>> baris;

  /// Jumlah baris yang berhasil diputar.
  final int berhasil;

  /// Penanda baris yang GAGAL dibuka (isi lama dipertahankan apa adanya).
  final List<String> gagal;

  bool get bersih => gagal.isEmpty;
}

/// Putar satu peta isi catatan dari [kunciLama] ke [kunciBaru].
///
/// * Peta tanpa penanda `terenkripsi` (catatan lama sebelum enkripsi) dikembalikan
///   apa adanya — tidak ada yang perlu diputar.
/// * Peta bertanda yang gagal dibuka → `null` (pemanggil wajib mempertahankan
///   isi lama & melaporkannya).
Map<String, Object?>? putarPetaTersandi({
  required List<int> kunciLama,
  required List<int> kunciBaru,
  required Map<String, Object?> isi,
  String? aad,
}) {
  final tersandi = isi[kunciIsiTersandi];
  if (tersandi == null) return Map<String, Object?>.from(isi);
  if (tersandi is! String) return null;
  if (!tersandi.startsWith(awalanTeksTersandi) &&
      !tersandi.startsWith(awalanTeksTersandiAad)) {
    return null;
  }

  final polos = bukaPetaTersandi(kunciLama, isi, aad: aad);
  if (polos == null) return null;

  final dibungkus = sandikanPeta(kunciBaru, polos, aad: aad);
  return <String, Object?>{...isi, ...dibungkus};
}

/// Putar banyak baris sekaligus.
///
/// [idDari] mengambil penanda baris untuk laporan kegagalan (mis. `uid`).
List<Map<String, Object?>> putarBarisTersandi({
  required List<int> kunciLama,
  required List<int> kunciBaru,
  required List<Map<String, Object?>> daftar,
  String Function(Map<String, Object?> baris)? idDari,
}) {
  final hasil = <Map<String, Object?>>[];
  for (final baris in daftar) {
    final isi = baris['isi'];
    if (isi is! Map) {
      hasil.add(baris); // baris tanpa isi (mis. tombstone) tidak diputar
      continue;
    }
    if (baris['dihapus'] == true) {
      hasil.add(baris); // tombstone: tidak ada isi untuk diputar
      continue;
    }
    final String? tabel = baris['tabel'] is String ? baris['tabel']! as String : null;
    final String? uid = baris['uid'] is String ? baris['uid']! as String : null;
    final diputar = putarPetaTersandi(
      kunciLama: kunciLama,
      kunciBaru: kunciBaru,
      isi: isi.cast<String, Object?>(),
      aad: (tabel != null && uid != null) ? aadBarisSinkron(tabel, uid) : null,
    );
    if (diputar == null) {
      hasil.add(baris); // GAGAL BUKA: isi lama dipertahankan apa adanya
      continue;
    }
    hasil.add(<String, Object?>{...baris, 'isi': diputar});
  }
  return hasil;
}

/// Jalankan rotasi lengkap atas daftar baris + laporkan hasilnya.
HasilRotasi putarUlang({
  required List<int> kunciLama,
  required List<int> kunciBaru,
  required List<Map<String, Object?>> daftar,
  String Function(Map<String, Object?> baris)? idDari,
}) {
  final penanda = idDari ?? (b) => '${b['uid'] ?? b['id_lokal'] ?? '?'}';
  final gagal = <String>[];
  final keluaran = <Map<String, Object?>>[];
  var berhasil = 0;

  for (final baris in daftar) {
    final isi = baris['isi'];
    final perluPutar = isi is Map &&
        isi[kunciIsiTersandi] is String &&
        baris['dihapus'] != true;
    if (!perluPutar) {
      keluaran.add(baris);
      continue;
    }
    final String? tabel = baris['tabel'] is String ? baris['tabel']! as String : null;
    final String? uid = baris['uid'] is String ? baris['uid']! as String : null;
    final diputar = putarPetaTersandi(
      kunciLama: kunciLama,
      kunciBaru: kunciBaru,
      isi: isi.cast<String, Object?>(),
      aad: (tabel != null && uid != null) ? aadBarisSinkron(tabel, uid) : null,
    );
    if (diputar == null) {
      gagal.add(penanda(baris));
      keluaran.add(baris); // TIDAK ditimpa
      continue;
    }
    berhasil++;
    keluaran.add(<String, Object?>{...baris, 'isi': diputar});
  }
  return HasilRotasi(baris: keluaran, berhasil: berhasil, gagal: gagal);
}
