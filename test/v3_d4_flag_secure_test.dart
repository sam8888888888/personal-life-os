/// D4 — FLAG_SECURE pada jendela utama.
///
/// Perilaku Android tidak bisa dijalankan di uji Dart, jadi yang diuji di sini
/// adalah sumber Android-nya: berkas MainActivity wajib memasang
/// `WindowManager.LayoutParams.FLAG_SECURE` pada jendela (cegah tangkapan
/// layar, rekaman layar, dan pratinjau di daftar aplikasi terbaru).
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('MainActivity memasang FLAG_SECURE sebelum tampilan dibuat', () {
    final File berkas = File(
        'android/app/src/main/kotlin/com/personallifeos/personal_life_os/MainActivity.kt');
    expect(berkas.existsSync(), isTrue,
        reason: 'berkas MainActivity.kt harus ada (jalankan dari akar proyek)');
    final String isi = berkas.readAsStringSync();

    expect(isi.contains('FLAG_SECURE'), isTrue,
        reason: 'jendela utama belum memasang FLAG_SECURE — tangkapan layar '
            'dan pratinjau daftar aplikasi terbaru tetap bisa memotret isi '
            'aplikasi');
    final int posOnCreate = isi.indexOf('override fun onCreate');
    final int posFlag = isi.indexOf('FLAG_SECURE');
    expect(posOnCreate, greaterThanOrEqualTo(0));
    expect(posFlag, greaterThan(posOnCreate),
        reason: 'FLAG_SECURE harus dipasang di onCreate (sebelum tampilan)');
  });
}
