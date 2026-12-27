/// D6 — kartu darurat dari layar kunci + tombol Kembali saat PIN aktif.
///
/// Dua hal diuji di sini:
/// 1. **Pintasan kartu darurat tidak boleh bisa dipicu aplikasi lain.**
///    Sebelumnya penanda `plo_darurat=1` ada di `shortcuts.xml` (statis) dan
///    pemeriksaannya hanya `intent.component?.packageName == packageName` —
///    padahal komponen itu bisa ditulis aplikasi mana pun. Sekarang pintasan
///    kartu darurat dibuat DINAMIS oleh aplikasi dengan token rahasia per
///    pemasangan, dan `tampilkanDiAtasKunci` menuntut token itu.
/// 2. **Tombol Kembali tidak melewati layar kunci** (PopScope canPop: false).
library;

import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_life_os/core/kunci/kunci_aplikasi.dart';
import 'package:personal_life_os/core/kunci/penjaga_kunci.dart';
import 'package:personal_life_os/core/platform/brankas_rahasia.dart';
import 'package:personal_life_os/core/providers/app_providers.dart';
import 'package:personal_life_os/data/database/database.dart';
import 'package:personal_life_os/data/repository/pengaturan_repository.dart';

import 'bantuan/gudang_memori.dart';

const String _ktPath =
    'android/app/src/main/kotlin/com/personallifeos/personal_life_os/MainActivity.kt';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('pintasan kartu darurat menuntut token rahasia (bukan penanda statis)',
      () {
    final String kt = File(_ktPath).readAsStringSync();
    final String xml =
        File('android/app/src/main/res/xml/shortcuts.xml').readAsStringSync();

    expect(kt.contains('EXTRA_DARURAT_TOKEN'), isTrue,
        reason: 'MainActivity belum memeriksa token pintasan darurat');
    expect(kt.contains('tokenDarurat()'), isTrue,
        reason: 'token per pemasangan belum dipakai');
    expect(kt.contains('pasangPintasanDarurat'), isTrue,
        reason: 'pintasan darurat harus dibuat dinamis oleh aplikasi');
    expect(xml.contains('plo_darurat'), isFalse,
        reason: 'penanda statis di shortcuts.xml bisa ditiru aplikasi lain — '
            'pintasan kartu darurat harus dinamis');
  });

  testWidgets('tombol Kembali saat terkunci tidak membuka isi aplikasi',
      (WidgetTester t) async {
    final AppDatabase db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final GudangMemori gudang = GudangMemori();
    final KunciAplikasi kunci = KunciAplikasi(PengaturanRepository(db),
        iterasi: 1000,
        rahasia: PenyimpanRahasia(PengaturanRepository(db), gudang: gudang));
    await kunci.pasangPin('246813');

    await t.pumpWidget(ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        kunciAplikasiProvider.overrideWith((ref) => KunciAplikasi(
              PengaturanRepository(db),
              iterasi: 1000,
              rahasia: PenyimpanRahasia(PengaturanRepository(db),
                  gudang: gudang),
            )),
      ],
      child: const MaterialApp(
          home: PenjagaKunci(child: Text('ISI-APLIKASI'))),
    ));

    for (var i = 0; i < 60 && find.text('Aplikasi terkunci').evaluate().isEmpty; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
      await t.pump(const Duration(milliseconds: 25));
    }
    expect(find.text('Aplikasi terkunci'), findsOneWidget);

    // Tekan tombol Kembali (sama seperti handlePopRoute dari sistem).
    await t.binding.handlePopRoute();
    await t.pump(const Duration(milliseconds: 50));

    expect(find.text('Aplikasi terkunci'), findsOneWidget,
        reason: 'layar kunci harus tetap tampil setelah Kembali');
    expect(find.text('ISI-APLIKASI'), findsNothing,
        reason: 'isi aplikasi tidak boleh terbuka lewat tombol Kembali');
  });
}
