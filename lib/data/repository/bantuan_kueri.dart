/// Bantuan kecil untuk kueri repositori.
///
/// Kenapa ada: audit simpan (12 Okt 2026) menemukan **24 jalur simpan** yang
/// setelah menulis memanggil `.getSingle()` pada baris yang bisa saja sudah
/// tidak ada (mis. dihapus di HP lain lewat sinkron). Hasilnya pengguna melihat
/// `Bad state: No element` — pesan mentah yang tidak menjelaskan apa pun,
/// padahal layarnya sudah bilang "gagal menyimpan".
///
/// [barisWajibAda] menggantikan `.getSingle()` di jalur-jalur itu: kalau
/// barisnya memang sudah tidak ada, galatnya [GalatBasisData] dengan kalimat
/// yang bisa dibaca pengguna (`pesanGalatSimpan` sudah menampilkan `pesan`-nya
/// apa adanya).
library;

import '../database/enkripsi_basisdata.dart';

/// Kalimat bawaan saat baris yang dicari sudah tidak ada.
const String pesanBarisHilang =
    'Data ini sudah tidak ada di HP ini (mungkin sudah dihapus di perangkat '
    'lain). Muat ulang layarnya, lalu coba lagi.';

/// Ambil baris yang WAJIB ada. `null` → [GalatBasisData] yang ramah, bukan
/// `Bad state: No element`.
Future<T> barisWajibAda<T>(Future<T?> kueri, {String? pesan}) async {
  final baris = await kueri;
  if (baris == null) throw GalatBasisData(pesan ?? pesanBarisHilang);
  return baris;
}
