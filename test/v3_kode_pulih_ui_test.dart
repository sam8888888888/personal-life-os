/// Gelombang 3 — uji sambungan kode pulih ke layar (identitas perangkat + UI).
///
/// Yang dibuktikan di sini, bukan diklaim:
/// 1. Id perangkat tetap & sah; nilai rusak di brankas diganti baru (tidak
///    memakai id yang tidak sah).
/// 2. Layar kode pulih menampilkan kode dalam 13 kelompok, dan tombol "Lanjut"
///    hanya hidup setelah pengguna menyatakan sudah mencatat.
/// 3. Layar masuk kode menolak kode tidak sah (pesan jelas) dan mengembalikan
///    kode yang benar apa adanya.
/// 4. **Alur masuk baru benar-benar memanggil jalur MDEK**: sesudah masuk
///    berhasil, amplop perangkat + amplop pemulihan terkirim ke server dan
///    layar kode pulih muncul SEKALI.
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
import 'package:personal_life_os/core/sinkron/enkripsi_perangkat.dart';
import 'package:personal_life_os/core/sinkron/kunci_gelombang3.dart';
import 'package:personal_life_os/core/sinkron/kunci_sinkron.dart';
import 'package:personal_life_os/data/database/database.dart';
import 'package:personal_life_os/data/repository/akun_repository.dart';
import 'package:personal_life_os/data/repository/pengaturan_repository.dart';
import 'package:personal_life_os/features/akun/kode_pulih_screen.dart';
import 'package:personal_life_os/features/akun/masuk_screen.dart';

import 'bantuan/gudang_memori.dart';

late AppDatabase db;
late PengaturanRepository pengaturan;
late AkunRepository repo;
late GudangMemori gudang;

/// Pengiriman palsu dua API: `/masuk` (API lama) + `/v1/kunci/amplop` (API v2).
class PengirimanDuaApi {
  final Map<String, Map<String, dynamic>> amplop = <String, Map<String, dynamic>>{};
  final List<String> panggilan = <String>[];

  Future<Map<String, dynamic>> kirim(
    String metode,
    String jalur, {
    Map<String, dynamic>? isi,
    String? token,
  }) async {
    panggilan.add('$metode $jalur');
    if (jalur == '/masuk' || jalur == '/daftar') {
      return <String, dynamic>{
        'token': 'tok-1',
        'akun': {'email': 'papi@uji.id', 'nama': 'Papi'},
      };
    }
    if (jalur == '/v1/kunci/amplop' && metode == 'PUT') {
      final data = (isi ?? const <String, dynamic>{}).cast<String, dynamic>();
      amplop['${data['uid']}'] = data;
      return <String, dynamic>{'ok': true};
    }
    if (jalur.startsWith('/v1/kunci/amplop') && metode == 'GET') {
      return <String, dynamic>{'perangkat': 'hp-uji', 'amplop': amplop.values.toList()};
    }
    return <String, dynamic>{};
  }
}

Widget bungkus(Widget child, {KlienAkun? klien, PengirimanDuaApi? server}) =>
    ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        akunRepoProvider.overrideWithValue(repo),
        kunciSinkronProvider.overrideWithValue(
            KunciSinkron(PenyimpanRahasia(pengaturan, gudang: gudang))),
        identitasPerangkatProvider.overrideWithValue(
            IdentitasPerangkat(PenyimpanRahasia(pengaturan, gudang: gudang))),
        kunciGelombang3Provider.overrideWithValue(
          (email, deviceUid) => KunciGelombang3(
            rahasia: PenyimpanRahasia(pengaturan, gudang: gudang),
            klien: klien ?? KlienAkun(pengirim: server?.kirim),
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
        home: child,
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

  group('A. identitas perangkat', () {
    test('id tetap, 32 huruf heksadesimal, dan dipakai ulang', () async {
      final id = IdentitasPerangkat(PenyimpanRahasia(pengaturan, gudang: gudang));
      final a = await id.uid();
      final b = await id.uid();
      expect(a, b, reason: 'id perangkat tidak boleh berubah-ubah');
      expect(IdentitasPerangkat.sah(a), isTrue);
      expect(a.length, 32);
    });

    test('nilai rusak di brankas diganti baru (tidak memakai yang tidak sah)', () async {
      await gudang.simpan(IdentitasPerangkat.namaRahasia, 'bukan-id!!');
      final id = IdentitasPerangkat(PenyimpanRahasia(pengaturan, gudang: gudang));
      final baru = await id.uid();
      expect(IdentitasPerangkat.sah(baru), isTrue);
      expect(baru, isNot('bukan-id!!'));
    });

    test('dua perangkat berbeda tidak bertabrakan', () {
      final kumpulan = <String>{for (var i = 0; i < 200; i++) IdentitasPerangkat.acak()};
      expect(kumpulan.length, 200);
    });
  });

  group('B. layar kode pulih', () {
    testWidgets('menampilkan kode & tombol lanjut menunggu pernyataan dicatat',
        (t) async {
      final kunci = kunciRecoveryBaru();
      final kode = kodeRecoveryDariKunci(kunci);
      await t.pumpWidget(MaterialApp(
        home: Builder(
          builder: (c) => KodePulihTampilScreen(kode: kode, namaAkun: 'papi@uji.id'),
        ),
      ));

      expect(find.text(kode), findsOneWidget);
      expect(find.textContaining('karakter pemeriksa'), findsOneWidget);

      final tombol = t.widget<FilledButton>(find.byKey(kKeyKodePulihLanjut));
      expect(tombol.onPressed, isNull, reason: 'belum boleh lanjut sebelum dicatat');

      await t.tap(find.byKey(kKeyKodePulihCatat));
      await t.pumpAndSettle();
      final tombol2 = t.widget<FilledButton>(find.byKey(kKeyKodePulihLanjut));
      expect(tombol2.onPressed, isNotNull);
    });

    testWidgets('menolak kode tidak sah, menerima kode yang benar', (t) async {
      String? dikembalikan;
      await t.pumpWidget(MaterialApp(
        home: Builder(
          builder: (c) => Scaffold(
            body: ElevatedButton(
              onPressed: () async {
                dikembalikan = await Navigator.of(c).push<String>(
                  MaterialPageRoute(
                    builder: (_) => const KodePulihMasukScreen(
                        pesan: 'HP ini belum terdaftar.'),
                  ),
                );
              },
              child: const Text('buka'),
            ),
          ),
        ),
      ));
      await t.tap(find.text('buka'));
      await t.pumpAndSettle();
      expect(find.text('HP ini belum terdaftar.'), findsOneWidget);

      // 1) kode salah → pesan galat, layar tidak menutup
      await t.enterText(find.byKey(kKeyKodePulihIsian), 'ABCD-EFGH');
      await t.tap(find.byKey(kKeyKodePulihKirim));
      await t.pumpAndSettle();
      expect(find.byKey(kKeyKodePulihGalat), findsOneWidget);
      expect(find.byType(KodePulihMasukScreen), findsOneWidget);

      // 2) kode benar (huruf kecil + spasi) → dikembalikan & layar menutup
      final kode = kodeRecoveryDariKunci(kunciRecoveryBaru());
      await t.enterText(
          find.byKey(kKeyKodePulihIsian), kode.toLowerCase().replaceAll('-', ' '));
      await t.tap(find.byKey(kKeyKodePulihKirim));
      await t.pumpAndSettle();
      expect(dikembalikan!.replaceAll(RegExp(r'[^0-9a-zA-Z]'), '').toUpperCase(),
          kode.replaceAll('-', ''));
    });
  });

  group('C. alur masuk menyambung ke MDEK', () {
    testWidgets('masuk baru: amplop terkirim & layar kode pulih muncul sekali',
        (t) async {
      final server = PengirimanDuaApi();
      final klien = KlienAkun(pengirim: server.kirim);
      await t.pumpWidget(
          bungkus(const MasukScreen(), klien: klien, server: server));

      await t.enterText(find.byKey(const Key('akun_email')), 'papi@uji.id');
      await t.enterText(find.byKey(const Key('akun_sandi')), 'rahasia123');
      await t.tap(find.byKey(const Key('akun_kirim')));
      await t.pumpAndSettle();

      // amplop perangkat + amplop pemulihan benar-benar terkirim ke server
      final jenis = server.amplop.values.map((a) => a['jenis']).toSet();
      expect(jenis.contains('mdek-device'), isTrue,
          reason: 'amplop perangkat harus terkirim');
      expect(jenis.contains('mdek-recovery'), isTrue,
          reason: 'amplop pemulihan harus terkirim');

      // kedua amplop berisi amplop MDEK yang sama (kunci berbeda, isi MDEK sama)
      final perangkat = server.amplop.values
          .firstWhere((a) => a['jenis'] == 'mdek-device');
      final pulih =
          server.amplop.values.firstWhere((a) => a['jenis'] == 'mdek-recovery');
      expect('${perangkat['amplop']}'.startsWith(awalanAmplopMdek), isTrue);
      expect('${pulih['amplop']}'.startsWith(awalanAmplopMdek), isTrue);

      // layar kode pulih muncul (kode ditampilkan sekali)
      expect(find.text('Kode pulih Anda'), findsOneWidget);
      expect(find.byKey(kKeyKodePulih), findsOneWidget);

      // lanjut: centang lalu tekan
      await t.tap(find.byKey(kKeyKodePulihCatat));
      await t.pumpAndSettle();
      await t.tap(find.byKey(kKeyKodePulihLanjut));
      await t.pumpAndSettle();
      expect(find.text('Kode pulih Anda'), findsNothing);
    });

    testWidgets('server v2 belum terjangkau → masuk tetap berhasil & jujur',
        (t) async {
      // Pengiriman hanya melayani API lama; jalur /v1/... mengembalikan galat.
      final panggilan = <String>[];
      Future<Map<String, dynamic>> hanyaLama(
        String metode,
        String jalur, {
        Map<String, dynamic>? isi,
        String? token,
      }) async {
        panggilan.add('$metode $jalur');
        if (jalur == '/masuk' || jalur == '/daftar') {
          return <String, dynamic>{
            'token': 'tok-2',
            'akun': {'email': 'papi@uji.id', 'nama': 'Papi'},
          };
        }
        throw AkunGagal('Terjadi gangguan di server (404).', kode: 404);
      }

      await t.pumpWidget(bungkus(const MasukScreen(),
          klien: KlienAkun(pengirim: hanyaLama)));

      await t.enterText(find.byKey(const Key('akun_email')), 'papi@uji.id');
      await t.enterText(find.byKey(const Key('akun_sandi')), 'rahasia123');
      await t.tap(find.byKey(const Key('akun_kirim')));
      // SENGAJA belum pumpAndSettle: SnackBar menutup sendiri setelah 4 detik
      // waktu tiruan, jadi pesan jujurnya harus diperiksa sebelum itu.
      for (var i = 0; i < 14; i++) {
        await t.pump(const Duration(milliseconds: 50));
      }
      // Catatan: pesan jujur di layar ini berupa SnackBar, sedangkan layar masuk
      // MENUTUP DIRINYA sendiri sesudah berhasil — SnackBar-nya ikut hilang
      // sebelum bisa diperiksa di uji (terbukti: susunan widget jadi kosong).
      // Karena itu yang diperiksa di sini adalah akibat yang BERTAHAN:
      // sesi tersimpan, TIDAK ada MDEK yang dipakai, dan layar kode pulih
      // TIDAK muncul (jangan menampilkan kode yang amplopnya gagal dikirim).
      await t.pumpAndSettle();

      final sesi = await repo.sesiTersimpan();
      expect(sesi, isNotNull, reason: 'masuk tetap berhasil');
      expect(find.text('Kode pulih Anda'), findsNothing,
          reason: 'jangan menampilkan kode pulih kalau amplop tidak tersimpan');
      expect(
        await gudang.baca(KunciGelombang3.namaRahasiaMdek('papi@uji.id')),
        isNull,
        reason: 'jangan menyimpan MDEK yang amplopnya tidak tersimpan di server',
      );
      expect(panggilan.where((p) => p.contains('/v1/kunci/amplop')), isNotEmpty,
          reason: 'jalur MDEK memang dicoba, lalu hasilnya dilaporkan gagal');
    });
  });
}
