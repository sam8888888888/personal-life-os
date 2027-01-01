/// Menu Kalori: penyimpanan (profil, bakar, makanan) + layarnya.
library;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:personal_life_os/app_router.dart';
import 'package:personal_life_os/core/kesehatan/kalori.dart';
import 'package:personal_life_os/core/providers/app_providers.dart';
import 'package:personal_life_os/core/theme/app_tema.dart';
import 'package:personal_life_os/data/database/database.dart';
import 'package:personal_life_os/data/repository/kalori_repository.dart';
import 'package:personal_life_os/data/repository/pengaturan_repository.dart';

late AppDatabase db;
late KaloriRepository repo;

const ProfilKalori _profilUji = ProfilKalori(
  beratKg: 70,
  tinggiCm: 170,
  umur: 30,
  lakiLaki: true,
  faktor: 1.375,
);

Future<void> buka(WidgetTester t) async {
  await t.binding.setSurfaceSize(const Size(420, 1600));
  final GoRouter router = buatRouter(awal: '/kesehatan/kalori');
  addTearDown(router.dispose);
  await t.pumpWidget(ProviderScope(
    overrides: [databaseProvider.overrideWithValue(db)],
    child: MaterialApp.router(theme: AppTema.terang(), routerConfig: router),
  ));
  await t.pump();
  await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
  await t.pump();
  await t.pump(const Duration(milliseconds: 200));
}

Future<void> tenang(WidgetTester t) async {
  await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
  await t.pump();
  await t.pump(const Duration(milliseconds: 200));
}

Future<void> tutup(WidgetTester t) async {
  await t.pump(const Duration(seconds: 5));
  await t.pumpWidget(const SizedBox.shrink());
  await t.pump(const Duration(milliseconds: 50));
  await t.binding.setSurfaceSize(null);
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID');
    await initializeDateFormatting('ms_MY');
    await initializeDateFormatting('en_US');
  });

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    repo = KaloriRepository(db, PengaturanRepository(db),
        jamSekarang: () => DateTime.now());
  });

  tearDown(() async => db.close());

  group('penyimpanan', () {
    test('profil: simpan lalu baca, dan menolak angka mustahil', () async {
      await repo.simpanProfil(_profilUji);
      final p = await repo.bacaProfil();
      expect(p.beratKg, 70);
      expect(p.tinggiCm, 170);
      expect(p.umur, 30);
      expect(p.lakiLaki, isTrue);
      expect(p.faktor, 1.375);
      expect(p.lengkap, isTrue);

      await expectLater(
        repo.simpanProfil(const ProfilKalori(beratKg: 5)),
        throwsA(isA<GalatKalori>()),
      );
      await expectLater(
        repo.simpanProfil(const ProfilKalori(tinggiCm: 400)),
        throwsA(isA<GalatKalori>()),
      );
    });

    test('push up 100 kali 70 kg tercatat ≈ 22 kkal, 5 menit', () async {
      await repo.simpanProfil(_profilUji);
      final baris = await repo.catatBakar(
        aktivitas: cariAktivitasKalori('push_up')!,
        profil: _profilUji,
        ulangan: 100,
      );
      expect(baris.kalori!, closeTo(22.17, 0.3));
      expect(baris.durasiMenit, 5);
      expect(baris.ulangan, 100);
      expect(baris.jenis, 'push_up');
      expect(baris.met!, 3.8);
      expect(baris.satuanHitung, 'ulangan');
      expect(baris.intensitas, 'sedang');

      final daftar = await repo.daftarBakar(DateTime.now());
      expect(daftar, hasLength(1));
      expect(daftar.first.label, 'Push up');
      expect(daftar.first.kalori, closeTo(22.17, 0.3));

      await repo.hapusBakar(baris.id);
      expect(await repo.daftarBakar(DateTime.now()), isEmpty);
    });

    test('lari 5 km 70 kg tercatat ≈ 343 kkal, 32 menit', () async {
      final baris = await repo.catatBakar(
        aktivitas: cariAktivitasKalori('lari_5k')!,
        profil: _profilUji,
        km: 5,
      );
      expect(baris.kalori!, closeTo(342.6, 1.5));
      expect(baris.jarakKm, 5);
      expect(baris.durasiMenit, 32);
      expect(baris.intensitas, 'berat');
    });

    test('tanpa berat badan → ditolak, bukan 0 kkal', () async {
      await expectLater(
        repo.catatBakar(
          aktivitas: cariAktivitasKalori('push_up')!,
          profil: const ProfilKalori(),
          ulangan: 100,
        ),
        throwsA(isA<GalatKalori>()),
      );
    });

    test('ringkasan hari: BMR + aktivitas, masuk, tidur, selisih', () async {
      await repo.simpanProfil(_profilUji);
      await repo.catatBakar(
        aktivitas: cariAktivitasKalori('renang_aktif')!,
        profil: _profilUji,
        menit: 15,
      );
      // Satu catatan makan berkalori, satu tanpa kalori.
      final id1 = await db.into(db.catatanMakan).insert(CatatanMakanCompanion.insert(
            jenis: 'sarapan',
            isi: 'Nasi goreng',
            waktu: DateTime.now(),
          ));
      await db.into(db.catatanMakan).insert(CatatanMakanCompanion.insert(
            jenis: 'camilan',
            isi: 'Teh',
            waktu: DateTime.now(),
          ));
      await repo.aturKaloriMakan(id1, 500);
      // Tidur 7 jam.
      final tgl = DateTime.now();
      await db.into(db.tidur).insert(TidurCompanion.insert(
            tanggal: DateTime(tgl.year, tgl.month, tgl.day),
            jamTidur: DateTime(tgl.year, tgl.month, tgl.day, 23),
            jamBangun: DateTime(tgl.year, tgl.month, tgl.day, 6),
            durasiMenit: 420,
          ));

      final r = await repo.ringkasanHari(DateTime.now());
      expect(r.bmr!, closeTo(1617.5, 0.01));
      expect(r.aktivitas, closeTo(171.5, 1.0));
      expect(r.masuk, 500);
      expect(r.jumlahMakanBerKalori, 1);
      expect(r.tidurMenit, 420);
      expect(r.tidurKalori!, closeTo(448.2, 1.0));
      expect(r.keluar!, closeTo(1789.0, 1.0));
      expect(r.selisih!, closeTo(500 - 1789.0, 1.0));
    });

    test('kalori makanan: atur, kosongkan, dan tolak angka mustahil', () async {
      final id = await db.into(db.catatanMakan).insert(CatatanMakanCompanion.insert(
            jenis: 'makan_siang',
            isi: 'Ayam bakar',
            waktu: DateTime.now(),
          ));
      await repo.aturKaloriMakan(id, 650);
      var baris = await repo.daftarMakan(DateTime.now());
      expect(baris.first.kalori, 650);
      await repo.aturKaloriMakan(id, null);
      baris = await repo.daftarMakan(DateTime.now());
      expect(baris.first.kalori, isNull);
      await expectLater(repo.aturKaloriMakan(id, 50000),
          throwsA(isA<GalatKalori>()));
    });
  });

  group('layar', () {
    testWidgets('profil lengkap: keluar, masuk, selisih tampil benar',
        (t) async {
      await t.runAsync(() async {
        await repo.simpanProfil(_profilUji);
        final id = await db.into(db.catatanMakan).insert(
            CatatanMakanCompanion.insert(
                jenis: 'sarapan', isi: 'Roti telur', waktu: DateTime.now()));
        await repo.aturKaloriMakan(id, 500);
      });
      await buka(t);

      expect(find.byKey(const Key('keluar_kalori')), findsOneWidget);
      expect(find.text('1.618 kkal'), findsOneWidget);
      expect(find.text('500 kkal'), findsOneWidget);
      expect(find.textContaining('lebih sedikit dari perkiraan keluar'),
          findsOneWidget);
      expect(t.takeException(), isNull);
      await tutup(t);
    });

    testWidgets('profil kosong: diminta isi profil dulu', (t) async {
      await buka(t);
      expect(find.byKey(const Key('profil_kosong')), findsOneWidget);
      expect(find.text('Isi profil dulu supaya keluar bisa dihitung'),
          findsOneWidget);
      expect(find.text('Belum bisa dihitung — profil belum lengkap'),
          findsWidgets);
      expect(t.takeException(), isNull);
      await tutup(t);
    });

    testWidgets('tab Bakar: push up 100 → hitung → simpan → muncul di riwayat',
        (t) async {
      await t.runAsync(() => repo.simpanProfil(_profilUji));
      await buka(t);
      await t.tap(find.byKey(const Key('tab_bakar')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 200));

      await t.tap(find.byKey(const Key('pilih_aktivitas')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      await t.tap(find.text('Push up').last);
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));

      await t.enterText(find.byKey(const Key('jumlah_bakar')), '100');
      await t.pump();
      await t.tap(find.byKey(const Key('hitung_kalori')));
      await t.pump();
      expect(find.textContaining('≈ 22 kkal'), findsOneWidget);

      await t.tap(find.byKey(const Key('simpan_bakar')));
      await t.pump();
      await tenang(t);

      final daftar = await repo.daftarBakar(DateTime.now());
      expect(daftar, hasLength(1));
      expect(daftar.first.kalori, closeTo(22.17, 0.3));
      expect(find.text('Push up'), findsWidgets);
      expect(find.textContaining('22 kkal'), findsOneWidget);
      expect(t.takeException(), isNull);
      await tutup(t);
    });

    testWidgets('tab Makanan: atur kalori satu catatan makan', (t) async {
      late int idMakan;
      await t.runAsync(() async {
        idMakan = await db.into(db.catatanMakan).insert(
            CatatanMakanCompanion.insert(
                jenis: 'makan_malam', isi: 'Sup ayam', waktu: DateTime.now()));
      });
      await buka(t);
      await t.tap(find.byKey(const Key('tab_makan')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 200));

      expect(find.text('Kalori belum diisi'), findsOneWidget);
      await t.tap(find.byKey(Key('atur_kalori_$idMakan')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      await t.enterText(find.byKey(const Key('kalori_makan')), '420');
      await t.pump();
      await t.tap(find.byKey(const Key('simpan_kalori_makan')));
      await t.pump();
      await tenang(t);

      expect(find.text('420 kkal'), findsWidgets);
      expect(t.takeException(), isNull);
      await tutup(t);
    });
  });

  group('audit: batas & label', () {
    test('batas masuk akal menolak salah ketik', () async {
      await expectLater(
        repo.catatBakar(
          aktivitas: cariAktivitasKalori('lari_santai')!,
          profil: _profilUji,
          menit: 2000,
        ),
        throwsA(isA<GalatKalori>()),
      );
      await expectLater(
        repo.catatBakar(
          aktivitas: cariAktivitasKalori('lari_5k')!,
          profil: _profilUji,
          km: 600,
        ),
        throwsA(isA<GalatKalori>()),
      );
      await expectLater(
        repo.catatBakar(
          aktivitas: cariAktivitasKalori('push_up')!,
          profil: _profilUji,
          ulangan: 30000,
        ),
        throwsA(isA<GalatKalori>()),
      );
      // Batas yang sah tetap diterima.
      final baris = await repo.catatBakar(
        aktivitas: cariAktivitasKalori('lari_santai')!,
        profil: _profilUji,
        menit: 1440,
      );
      expect(baris.kalori!, greaterThan(0));
    });

    test('kode aktivitas jadi kalimat; jenis tulisan sendiri apa adanya', () {
      expect(labelJenisAktivitas('push_up'), 'Push up');
      expect(labelJenisAktivitas('lari_5k'), 'Lari 5 km (9,5 km/j)');
      expect(labelJenisAktivitas('senam pagi'), 'senam pagi');
    });

    test('kebutuhan harian memakai tingkat aktivitas pilihan', () async {
      final p = await repo.bacaProfil();
      expect(p.faktor, 1.375);
      await repo.simpanProfil(_profilUji.salin(faktor: 1.55));
      final r = await repo.ringkasanHari(DateTime.now());
      expect(r.kebutuhanHarian!, closeTo(1617.5 * 1.55, 0.5));
      // Kebutuhan harian tidak dicampur ke total keluar.
      expect(r.keluar!, closeTo(1617.5, 0.5));
    });
  });

  group('audit: layar', () {
    testWidgets('layar Aktivitas menampilkan nama, bukan kode push_up',
        (t) async {
      await t.runAsync(() async {
        await repo.catatBakar(
          aktivitas: cariAktivitasKalori('push_up')!,
          profil: _profilUji,
          ulangan: 100,
        );
      });
      await t.binding.setSurfaceSize(const Size(420, 1600));
      final GoRouter router = buatRouter(awal: '/kesehatan/aktivitas');
      addTearDown(router.dispose);
      await t.pumpWidget(ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: MaterialApp.router(
            theme: AppTema.terang(), routerConfig: router),
      ));
      await t.pump();
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 500)));
      await t.pump();
      await t.pump(const Duration(milliseconds: 200));

      expect(find.text('Push up'), findsWidgets);
      expect(find.text('push_up'), findsNothing);
      expect(t.takeException(), isNull);
      await tutup(t);
    });

    testWidgets('kartu kebutuhan harian tampil di tab Hari ini', (t) async {
      await t.runAsync(() => repo.simpanProfil(_profilUji));
      await buka(t);
      expect(find.byKey(const Key('kebutuhan_harian')), findsOneWidget);
      // 1617,5 × 1,375 = 2.224,06 → 2.224
      expect(find.text('2.224 kkal'), findsOneWidget);
      expect(find.textContaining('bukan target diet'), findsOneWidget);
      expect(t.takeException(), isNull);
      await tutup(t);
    });
  });
}
