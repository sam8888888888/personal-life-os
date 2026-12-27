/// D3 — aksi widget layar utama ("Tandai lunas") tidak boleh berjalan selagi
/// aplikasi terkunci PIN.
///
/// Sebelum diperbaiki: `PenanganAksiWidget` dipasang DI LUAR `PenjagaKunci`,
/// jadi aksi tulis langsung dijalankan padahal layar kunci masih menutup
/// aplikasi (pengguna belum memasukkan PIN).
///
/// Sesudah: aksi widget dipasang DI DALAM penjaga — selama terkunci tidak ada
/// aksi yang berjalan; setelah PIN benar, aksi yang tertinggal di intent
/// (`aksiAwal`) dijalankan saat penangan dipasang.
library;

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_life_os/core/kunci/kunci_aplikasi.dart';
import 'package:personal_life_os/core/platform/brankas_rahasia.dart';
import 'package:personal_life_os/core/providers/app_providers.dart';
import 'package:personal_life_os/core/widget_utama/aksi_widget.dart';
import 'package:personal_life_os/data/database/database.dart';
import 'package:personal_life_os/data/repository/pengaturan_repository.dart';
import 'package:personal_life_os/data/repository/tagihan_repository.dart';

import 'bantuan/gudang_memori.dart';

Future<void> _tungguSampai(WidgetTester t, bool Function() syarat,
    {int putaran = 60}) async {
  for (var i = 0; i < putaran && !syarat(); i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
    await t.pump(const Duration(milliseconds: 25));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const MethodChannel kanalRute = MethodChannel('lifeos/rute');

  testWidgets('aksi "lunas" dari widget TIDAK berjalan saat aplikasi terkunci',
      (WidgetTester t) async {
    final AppDatabase db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final TagihanRepository repo = TagihanRepository(db);
    final int id = (await repo.tambah(TagihanCompanion.insert(
      nama: 'Listrik',
      jatuhTempo: DateTime(2026, 10, 25),
      jumlahSen: const Value<int>(100000),
    )))
        .id;

    final GudangMemori gudang = GudangMemori();
    final KunciAplikasi kunci = KunciAplikasi(PengaturanRepository(db),
        iterasi: 1000,
        rahasia: PenyimpanRahasia(PengaturanRepository(db), gudang: gudang));
    await kunci.pasangPin('246813');

    // Tiru pengguna menekan "Tandai lunas" di widget layar utama.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(kanalRute, (MethodCall call) async {
      if (call.method == 'aksiAwal') {
        return <String, String>{'aksi': 'lunas', 'id': '$id'};
      }
      return null;
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(kanalRute, null);
    });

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
      child: MaterialApp(home: jagaAplikasi(const Text('ISI-APLIKASI'))),
    ));

    await _tungguSampai(
        t, () => find.text('Aplikasi terkunci').evaluate().isNotEmpty);
    expect(find.text('Aplikasi terkunci'), findsOneWidget);
    expect(find.text('ISI-APLIKASI'), findsNothing);

    // Beri kesempatan aksi berjalan (bila susunannya salah, di sinilah ketahuan).
    for (var i = 0; i < 10; i++) {
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)));
      await t.pump(const Duration(milliseconds: 25));
    }

    // Tagihan bulanan: "lunas" berarti tercatatnya satu riwayat pembayaran.
    final int bayarSaatTerkunci =
        (await db.select(db.riwayatPembayaran).get()).length;
    expect(bayarSaatTerkunci, 0,
        reason: 'aksi tulis tidak boleh berjalan selagi aplikasi terkunci');

    // PIN benar → aplikasi terbuka → aksi yang tertinggal dijalankan.
    await t.enterText(find.byKey(const Key('pin_kunci')), '246813');
    await t.tap(find.byKey(const Key('buka_kunci')));
    await _tungguSampai(
        t, () => find.text('ISI-APLIKASI').evaluate().isNotEmpty);
    for (var i = 0; i < 20; i++) {
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)));
      await t.pump(const Duration(milliseconds: 25));
    }

    final int bayarSesudahBuka =
        (await db.select(db.riwayatPembayaran).get()).length;
    expect(bayarSesudahBuka, 1,
        reason: 'setelah kunci dibuka, aksi widget dijalankan');
  });
}
