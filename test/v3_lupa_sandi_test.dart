/// Uji "Lupa sandi" (kode pulih) + "Hapus akun" — klien API & layarnya.
library;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_life_os/core/akun/identitas_perangkat.dart';
import 'package:personal_life_os/core/akun/klien_akun.dart';
import 'package:personal_life_os/core/platform/brankas_rahasia.dart';
import 'package:personal_life_os/core/providers/akun_providers.dart';
import 'package:personal_life_os/core/providers/app_providers.dart';
import 'package:personal_life_os/core/sinkron/kunci_gelombang3.dart';
import 'package:personal_life_os/core/sinkron/kunci_sinkron.dart';
import 'package:personal_life_os/data/database/database.dart';
import 'package:personal_life_os/data/repository/akun_repository.dart';
import 'package:personal_life_os/data/repository/pengaturan_repository.dart';
import 'package:personal_life_os/features/akun/lupa_sandi_screen.dart';
import 'bantuan/gudang_memori.dart';

late AppDatabase db;
late PengaturanRepository pengaturan;
late AkunRepository repo;
late GudangMemori gudang;

class PengirimanUji {
  PengirimanUji({this.balasan = const {}});

  final Map<String, dynamic> balasan;
  final List<String> panggilan = [];
  final List<Map<String, dynamic>?> isi = [];
  final List<String?> token = [];

  Future<Map<String, dynamic>> kirim(
    String metode,
    String jalur, {
    Map<String, dynamic>? isi,
    String? token,
  }) async {
    panggilan.add('$metode $jalur');
    this.isi.add(isi);
    this.token.add(token);
    return balasan;
  }
}

Widget bungkus(Widget anak, {KlienAkun? klien}) => ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        pengaturanRepoProvider.overrideWithValue(pengaturan),
        akunRepoProvider.overrideWithValue(repo),
        kunciSinkronProvider.overrideWithValue(
            KunciSinkron(PenyimpanRahasia(pengaturan, gudang: gudang))),
        identitasPerangkatProvider.overrideWithValue(
            IdentitasPerangkat(PenyimpanRahasia(pengaturan, gudang: gudang))),
        kunciGelombang3Provider.overrideWithValue(
          (email, deviceUid) => KunciGelombang3(
            rahasia: PenyimpanRahasia(pengaturan, gudang: gudang),
            klien: klien ?? KlienAkun(pengirim: PengirimanUji().kirim),
            email: email,
            deviceUid: deviceUid,
          ),
        ),
        if (klien != null) klienAkunProvider.overrideWithValue(klien),
      ],
      child: MaterialApp(
        locale: const Locale('id', 'ID'),
        supportedLocales: const [Locale('id', 'ID'), Locale('en', 'US')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: anak,
      ),
    );

void main() {
  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    pengaturan = PengaturanRepository(db);
    gudang = GudangMemori();
    repo = AkunRepository(pengaturan,
        rahasia: PenyimpanRahasia(pengaturan, gudang: gudang));
    TestWidgetsFlutterBinding.ensureInitialized();
  });

  tearDown(() async => db.close());

  group('Klien: lupa sandi & hapus akun', () {
    test('lupaSandi memanggil /lupa-sandi dan mengembalikan pesannya', () async {
      final kirim = PengirimanUji(balasan: {'ok': true, 'pesan': 'Pakai kode pulih.'});
      final pesan =
          await KlienAkun(pengirim: kirim.kirim).lupaSandi(email: 'papi@uji.id ');
      expect(kirim.panggilan, ['POST /lupa-sandi']);
      expect(kirim.isi.single!['email'], 'papi@uji.id');
      expect(pesan, 'Pakai kode pulih.');
    });

    test('pulihSandi mengirim kode_pulih + sandi_baru dan mengurai sesi', () async {
      final kirim = PengirimanUji(balasan: {
        'ok': true,
        'token': 'tok-pulih',
        'akun': {'email': 'papi@uji.id', 'nama': 'Papi'},
      });
      final sesi = await KlienAkun(pengirim: kirim.kirim).pulihSandi(
          email: 'papi@uji.id', kodePulih: ' KODE-PULIH-123 ', sandiBaru: 'sandiBaru123');
      expect(kirim.panggilan, ['POST /pulih-sandi']);
      expect(kirim.isi.single!['kode_pulih'], 'KODE-PULIH-123');
      expect(kirim.isi.single!['sandi_baru'], 'sandiBaru123');
      expect(kirim.isi.single!['email'], 'papi@uji.id');
      expect(sesi.token, 'tok-pulih');
    });

    test('aturKodePulih memakai PUT /kode-pulih dengan token', () async {
      final kirim = PengirimanUji(balasan: {'ok': true});
      await KlienAkun(pengirim: kirim.kirim)
          .aturKodePulih(token: 'tok-x', sandi: 'sandi12345', kodePulih: 'KODE-1');
      expect(kirim.panggilan, ['PUT /kode-pulih']);
      expect(kirim.token.single, 'tok-x');
      expect(kirim.isi.single!['kode_pulih'], 'KODE-1');
    });

    test('hapusAkun memakai DELETE /akun dengan sandi dan token', () async {
      final kirim = PengirimanUji(balasan: {'ok': true});
      await KlienAkun(pengirim: kirim.kirim)
          .hapusAkun(token: 'tok-y', sandi: 'sandi12345');
      expect(kirim.panggilan, ['DELETE /akun']);
      expect(kirim.token.single, 'tok-y');
      expect(kirim.isi.single!['sandi'], 'sandi12345');
    });
  });

  group('Layar Lupa sandi', () {
    testWidgets('cek langkah menampilkan pesan server', (t) async {
      final kirim = PengirimanUji(balasan: {'ok': true, 'pesan': 'Pakai kode pulih Anda.'});
      await t.pumpWidget(bungkus(
          LupaSandiScreen(emailAwal: 'papi@uji.id'),
          klien: KlienAkun(pengirim: kirim.kirim)));
      await t.enterText(find.byKey(const Key('lupa_email')), 'papi@uji.id');
      await t.tap(find.byKey(const Key('lupa_tanya')));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('Pakai kode pulih Anda.'), findsOneWidget);
      expect(kirim.panggilan, contains('POST /lupa-sandi'));
    });

    testWidgets('kode pendek ditolak sebelum memanggil server', (t) async {
      final kirim = PengirimanUji(balasan: {'ok': true});
      await t.pumpWidget(bungkus(
          LupaSandiScreen(emailAwal: 'papi@uji.id'),
          klien: KlienAkun(pengirim: kirim.kirim)));
      await t.enterText(find.byKey(const Key('lupa_kode')), 'pendek');
      await t.enterText(find.byKey(const Key('lupa_sandi_baru')), 'sandiBaru123');
      await t.tap(find.byKey(const Key('lupa_simpan')));
      await t.pump(const Duration(milliseconds: 200));
      expect(find.text('Kode pulih minimal 8 karakter'), findsOneWidget);
      expect(kirim.panggilan, isEmpty);
    });
  });
}
