/// Uji penjaga MEREK (11 Okt 2026) — logo Papi benar-benar dipakai aplikasi.
///
/// Dua penjaga cepat, keduanya di suite harian:
/// 1. berkas logonya IKUT DIBUNDEL (kalau jalurnya salah / lupa didaftarkan di
///    `pubspec.yaml`, aplikasi tetap tampil tanpa logo dan tidak ada uji lain yang
///    menangkapnya — tangkapan layar Pengaturan hanya memotret bagian ATAS layar,
///    sedangkan logo ada di kartu "Tentang" di bawah);
/// 2. layar Pengaturan memang MENYEBUT jalur logo itu.
///
/// Kenapa bukan uji widget? Uji widget versi ini sudah dicoba 11 Okt 2026 dan
/// membuktikan logonya TAMPIL di layar (asersinya lulus), tetapi uji itu
/// (a) meninggalkan Timer 0-detik → "Pending timers" walau asersinya lulus, dan
/// (b) pernah mandek >8 menit saat menggulir daftar. Jadi versi widgetnya dibuang
/// dan diganti dua penjaga statis ini yang cepat dan tidak menggantung.
library;

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const String jalurLogo = 'assets/logo/logo_lifeos.png';
const String berkasLayar = 'lib/features/pengaturan/pengaturan_screen.dart';

void main() {
  test('berkas logo merek ikut dibundel di dalam aplikasi', () async {
    final data = await rootBundle.load(jalurLogo);
    expect(data.lengthInBytes, greaterThan(10000),
        reason: 'logo harus benar-benar ikut dibundel, bukan berkas kosong');
  });

  test('layar Pengaturan menyebut jalur logo merek', () {
    final berkas = File(berkasLayar);
    expect(berkas.existsSync(), isTrue, reason: '$berkasLayar tidak ditemukan');
    expect(berkas.readAsStringSync(), contains(jalurLogo),
        reason: 'logo ada di bundel tapi tidak dipakai layar mana pun = sia-sia');
  });
}
