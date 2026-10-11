/// Uji penjaga MEREK (11 Okt 2026) — logo Papi benar-benar ikut dibundel.
///
/// Kenapa perlu: logo hanya dirujuk di kode + `pubspec.yaml`; kalau asetnya tidak
/// ikut dibundel atau jalurnya salah, layar tetap tampil tanpa logo dan tidak ada
/// uji lain yang menangkapnya (tangkapan layar Pengaturan hanya memotret bagian
/// ATAS layar, sedangkan logo ada di kartu "Tentang" di bawah).
///
/// Uji TAMPILANNYA (logo muncul di kartu Tentang) ada di alat audit manual
/// `tool/audit_logo_merek_test.dart` — uji widget itu menahan aliran data
/// pengaturan dan meninggalkan Timer 0-detik (gagal "Pending timers" walau
/// asersinya lulus), jadi tidak layak masuk suite harian.
library;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('berkas logo merek ikut dibundel di dalam aplikasi', () async {
    final data = await rootBundle.load('assets/logo/logo_lifeos.png');
    expect(data.lengthInBytes, greaterThan(10000),
        reason: 'logo harus benar-benar ikut dibundel, bukan berkas kosong');
  });
}
