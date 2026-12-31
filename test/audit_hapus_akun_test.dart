/// AUDIT HAPUS AKUN lewat layar Akun (Key 'hapus_akun', 'hapus_akun_sandi',
/// 'hapus_akun_yakin').
///
/// Yang dibuktikan: dialog muncul, sandi diminta, dan saat ditekan "Hapus
/// permanen" klien API benar-benar menerima panggilan hapusAkun dengan token
/// sesi + sandi yang diketik. (Panggilan ke server-nya sendiri ditiru — tidak
/// ada jaringan di uji.)
library;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:personal_life_os/core/akun/identitas_perangkat.dart';
import 'package:personal_life_os/core/akun/klien_akun.dart';
import 'package:personal_life_os/core/platform/brankas_rahasia.dart';
import 'package:go_router/go_router.dart';
import 'package:personal_life_os/app_router.dart';
import 'package:personal_life_os/core/providers/akun_providers.dart';
import 'package:personal_life_os/core/theme/app_tema.dart';
import 'package:personal_life_os/core/providers/app_providers.dart';
import 'package:personal_life_os/core/sinkron/kunci_gelombang3.dart';
import 'package:personal_life_os/core/sinkron/kunci_sinkron.dart';
import 'package:personal_life_os/data/database/database.dart';
import 'package:personal_life_os/data/repository/pengaturan_repository.dart';
import 'bantuan/gudang_memori.dart';

void main() {
  late AppDatabase db;
  late PengaturanRepository pengaturan;
  late GudangMemori gudang;

  setUpAll(() async {
    await initializeDateFormatting('id_ID');
    await initializeDateFormatting('ms_MY');
    await initializeDateFormatting('en_US');
  });

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    pengaturan = PengaturanRepository(db);
    gudang = GudangMemori();
  });

  tearDown(() async => db.close());

  testWidgets('hapus akun mengirim token + sandi ke klien API', (t) async {
    await t.binding.setSurfaceSize(const Size(420, 1200));

    final List<Map<String, Object?>> panggilan = <Map<String, Object?>>[];
    Future<Map<String, dynamic>> kirim(
      String metode,
      String jalur, {
      Map<String, dynamic>? isi,
      String? token,
    }) async {
      panggilan.add(<String, Object?>{
        'metode': metode,
        'jalur': jalur,
        'sandi': isi?['sandi'],
        'token': token,
      });
      return <String, dynamic>{'ok': true};
    }

    final GoRouter router = buatRouter(awal: '/akun');
    addTearDown(router.dispose);

    await t.pumpWidget(ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        sesiAkunProvider.overrideWith((ref) async => const AkunSesi(
              token: 'tok-uji',
              email: 'papi@uji.id',
              nama: 'Papi Uji',
            )),
        kunciSinkronProvider.overrideWithValue(
            KunciSinkron(PenyimpanRahasia(pengaturan, gudang: gudang))),
        identitasPerangkatProvider.overrideWithValue(
            IdentitasPerangkat(PenyimpanRahasia(pengaturan, gudang: gudang))),
        kunciGelombang3Provider.overrideWithValue(
          (String email, String deviceUid) => KunciGelombang3(
            rahasia: PenyimpanRahasia(pengaturan, gudang: gudang),
            klien: KlienAkun(pengirim: kirim),
            email: email,
            deviceUid: deviceUid,
          ),
        ),
        klienAkunProvider.overrideWithValue(KlienAkun(pengirim: kirim)),
      ],
      child: MaterialApp.router(
        theme: AppTema.terang(),
        routerConfig: router,
      ),
    ));
    await t.pump();
    await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 500)));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));

    final Finder tombol = find.byKey(const Key('hapus_akun'));
    expect(tombol, findsOneWidget, reason: 'menu "Hapus akun" tidak ada');
    await t.ensureVisible(tombol);
    await t.pump();
    await t.tap(tombol);
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));

    final Finder kolomSandi = find.byKey(const Key('hapus_akun_sandi'));
    expect(kolomSandi, findsOneWidget, reason: 'dialog tidak meminta sandi');
    await t.enterText(kolomSandi, 'sandi12345');

    final Finder yakin = find.byKey(const Key('hapus_akun_yakin'));
    expect(yakin, findsOneWidget);
    await t.tap(yakin);
    await t.pump();
    await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 500)));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));

    final bool adaHapus = panggilan.any((Map<String, Object?> p) =>
        '${p['metode']}'.toUpperCase() == 'DELETE' &&
        '${p['jalur']}'.contains('akun') &&
        p['token'] == 'tok-uji' &&
        p['sandi'] == 'sandi12345');
    expect(adaHapus, isTrue,
        reason: 'klien API tidak menerima panggilan hapus akun: $panggilan');

    // Habiskan timer SnackBar/animasi supaya tidak menggantung saat teardown.
    await t.pump(const Duration(seconds: 6));
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(milliseconds: 50));
    await t.binding.setSurfaceSize(null);
  });
}
