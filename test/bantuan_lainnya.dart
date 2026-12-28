/// Pembantu uji untuk tab Lainnya (desain baru 27 Des 2026 §7).
///
/// Sejak Lainnya menjadi layar INDUK berisi 8 kartu kategori, setiap menu ada
/// di dalam layarnya sendiri. Pembantu ini membuka kategori dulu, lalu mencari
/// Key menunya — pemeriksaan di uji tetap sama, hanya jalannya yang berubah.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_life_os/features/hari_ini/lainnya_data.dart';

/// Nama kategori yang memuat [kunci] (mis. `buka_akun` → `aplikasi`).
String kategoriUntukKunci(String kunci) {
  for (final KategoriLainnya k in kategoriLainnya) {
    for (final ButirLainnya b in k.butir) {
      if (b.kunci == kunci) return k.nama;
    }
  }
  throw StateError('Kunci $kunci tidak ada di daftar kategori Lainnya');
}

Future<void> _gulirKe(WidgetTester t, Finder target) async {
  for (var i = 0; i < 30 && target.evaluate().isEmpty; i++) {
    await t.drag(find.byType(Scrollable).first, const Offset(0, -240));
    await t.pump(const Duration(milliseconds: 100));
  }
  await t.ensureVisible(target);
  await t.pump(const Duration(milliseconds: 100));
}

/// Dari layar induk: gulir ke kartu kategori lalu buka layarnya.
Future<void> bukaKategoriLainnya(WidgetTester t, String nama) async {
  final target = find.byKey(Key('kategori_$nama'));
  await _gulirKe(t, target);
  await t.tap(target);
  await t.pumpAndSettle(const Duration(milliseconds: 50));
}

/// Dari layar induk: buka kategori yang memuat [kunci], lalu buka menunya.
Future<void> bukaMenuLainnya(WidgetTester t, String kunci) async {
  await bukaKategoriLainnya(t, kategoriUntukKunci(kunci));
  final target = find.byKey(Key(kunci));
  await _gulirKe(t, target);
  await t.tap(target);
  await t.pumpAndSettle(const Duration(milliseconds: 50));
}

/// Gulir di layar kategori sampai [kunci] terlihat (kategori sudah terbuka).
Future<void> gulirKeMenuLainnya(WidgetTester t, String kunci) async {
  await _gulirKe(t, find.byKey(Key(kunci)));
}
