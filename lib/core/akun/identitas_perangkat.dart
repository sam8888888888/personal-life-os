/// Gelombang 3 — identitas perangkat untuk amplop MDEK.
///
/// Setiap HP punya satu id tetap. Id ini disebut `device_uid` di API v2 dan
/// dipakai untuk:
/// * amplop MDEK milik perangkat itu sendiri (perangkat lain tidak melihatnya),
/// * pencabutan perangkat (perangkat hilang tidak bisa memakai data lagi).
///
/// Id dibuat DI HP, bukan dikirim pusat: server tidak perlu tahu merek/IMEI,
/// dan dua HP berbeda tidak mungkin bertabrakan (16 byte acak).
///
/// Disimpan lewat [PenyimpanRahasia] (brankas Keystore bila ada; kalau tidak,
/// tabel `pengaturan` seperti perilaku lama — jujur, bukan diam-diam).
library;

import 'dart:math';

import '../platform/brankas_rahasia.dart';

class IdentitasPerangkat {
  IdentitasPerangkat(this.rahasia);

  final PenyimpanRahasia rahasia;

  /// Nama rahasia penyimpan id perangkat.
  static const String namaRahasia = 'sinkron.perangkat.uid';

  /// Id perangkat (32 huruf heksadesimal). Dibuat sekali, dipakai seterusnya.
  Future<String> uid() async {
    final ada = await rahasia.baca(namaRahasia);
    if (ada != null && sah(ada)) return ada;
    final baru = acak();
    await rahasia.simpan(namaRahasia, baru);
    return baru;
  }

  /// Apakah teks berbentuk id perangkat yang sah.
  static bool sah(String teks) =>
      RegExp(r'^[0-9a-f]{32}$').hasMatch(teks.trim().toLowerCase());

  /// Id perangkat baru (16 byte acak aman).
  static String acak() {
    final r = Random.secure();
    final b = StringBuffer();
    for (var i = 0; i < 16; i++) {
      b.write(r.nextInt(256).toRadixString(16).padLeft(2, '0'));
    }
    return b.toString();
  }
}
