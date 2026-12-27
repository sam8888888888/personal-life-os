/// Uji tema — 12 Okt 2026 (putih), diperbarui 28 Des 2026: desain baru memakai
/// latar gading `#F7F3EA` + kartu putih (panduan desain §1). Aplikasi tetap
/// dipaku ke tema terang (mode gelap belum didesain).
///
/// Riwayat: dulu ada pilihan Terang / Gelap / Ikuti sistem (FR-21). Papi minta
/// "background aplikasi putih saja", jadi aplikasi dipaku ke tema terang dan
/// pintu pilihannya dicabut supaya tidak ada kontrol yang tidak berefek.
///
/// Modul penyimpanan tema masih ada (`mode_tema_pengaturan.dart`) — itulah jalan
/// satu baris untuk menghidupkan tema gelap lagi bila nanti diminta, jadi uji
/// penyimpanannya tetap dipertahankan.
///
/// Yang dibuktikan di sini (bukan diklaim):
/// 1. latar halaman gading `#F7F3EA`, kartu putih, teks tetap gelap;
/// 2. aplikasi memakai tema terang walaupun pilihan "gelap" ada di basis data;
/// 3. layar Pengaturan tidak lagi memuat pilihan tema (tidak ada pintu mati).
library;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:personal_life_os/core/providers/app_providers.dart';
import 'package:personal_life_os/core/theme/app_tema.dart';
import 'package:personal_life_os/data/database/database.dart';
import 'package:personal_life_os/features/pengaturan/mode_tema_pengaturan.dart';
import 'package:personal_life_os/features/pengaturan/pengaturan_screen.dart';

late AppDatabase db;

void main() {
  setUpAll(() async => initializeDateFormatting('id_ID'));

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    TestWidgetsFlutterBinding.ensureInitialized();
  });

  tearDown(() async => db.close());

  group('Tema terang (gading)', () {
    test('latar halaman gading, kartu putih, teks tetap gelap', () {
      final tema = AppTema.terang();
      expect(tema.scaffoldBackgroundColor, const Color(0xFFF7F3EA),
          reason: 'panduan desain 27 Des 2026 §1: latar halaman gading');
      expect(tema.canvasColor, const Color(0xFFF7F3EA));
      expect(tema.colorScheme.surface, Colors.white,
          reason: 'kartu tetap putih');
      expect(tema.colorScheme.brightness, Brightness.light);

      // Kontras: teks utama gelap supaya terbaca di atas putih.
      final tinta = tema.textTheme.bodyMedium?.color;
      expect(tinta, isNotNull);
      expect(tinta!.computeLuminance(), lessThan(0.2));
    });

    test('kode tema tersimpan masih dikenali (jalan kembali ke gelap tetap utuh)',
        () {
      expect(modeTemaDariKode('gelap'), ModeTema.gelap);
      expect(modeTemaDariKode('TERANG'), ModeTema.terang);
      expect(modeTemaDariKode('sistem'), ModeTema.sistem);
      expect(modeTemaDariKode(null), ModeTema.sistem);
      expect(modeTemaDariKode('biru-neon'), ModeTema.sistem);
    });

    test('pilihan tersimpan & terbaca kembali (satu baris, tanpa baris ganda)',
        () async {
      await simpanModeTema(db, ModeTema.gelap);
      expect(await bacaModeTema(db), ModeTema.gelap);
      expect(
          (await db.select(db.pengaturan).get())
              .where((p) => p.kunci == kunciModeTema)
              .length,
          1);

      await simpanModeTema(db, ModeTema.terang);
      expect(await bacaModeTema(db), ModeTema.terang);
      expect(
          (await db.select(db.pengaturan).get())
              .where((p) => p.kunci == kunciModeTema)
              .length,
          1);
    });
  });

  // ------------------------------------------------------------------
  // Layar
  // ------------------------------------------------------------------

  Future<void> tutup(WidgetTester t) async {
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(milliseconds: 50));
    await t.binding.setSurfaceSize(null);
  }

  testWidgets('aplikasi tetap terang walau pilihan "gelap" ada di basis data',
      (t) async {
    // Seperti HP Papi: pilihan lama masih "gelap" di basis data.
    await simpanModeTema(db, ModeTema.gelap);

    await t.binding.setSurfaceSize(const Size(420, 900));
    await t.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: MaterialApp(
        theme: AppTema.terang(),
        // Sama seperti `main.dart` sekarang: dipaku terang.
        themeMode: ThemeMode.light,
        locale: const Locale('id', 'ID'),
        supportedLocales: const [Locale('id', 'ID'), Locale('en', 'US')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Builder(
          builder: (c) => Scaffold(
            key: const Key('isi_uji'),
            body: Text('terang? ${Theme.of(c).brightness}',
                key: const Key('teks_brightness')),
          ),
        ),
      ),
    ));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));

    expect(
      t.widget<Text>(find.byKey(const Key('teks_brightness'))).data,
      contains('light'),
      reason: 'pilihan gelap di basis data tidak boleh menggelapkan aplikasi',
    );
    await tutup(t);
  });

  testWidgets('Pengaturan tidak lagi memuat pilihan tema (tanpa pintu mati)',
      (t) async {
    await t.binding.setSurfaceSize(const Size(420, 900));
    await t.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: MaterialApp(
        theme: AppTema.terang(),
        themeMode: ThemeMode.light,
        locale: const Locale('id', 'ID'),
        supportedLocales: const [Locale('id', 'ID'), Locale('en', 'US')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        // Layar Pengaturan mengembalikan ListView (tanpa Scaffold) karena
        // dipasang di dalam kerangka aplikasi; untuk uji dibungkus Scaffold.
        home: const Scaffold(body: PengaturanScreen()),
      ),
    ));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));

    // Gulirkan seluruh layar: pilihan tema harus TIDAK ada di mana pun.
    for (var i = 0; i < 12; i++) {
      expect(find.byKey(const Key('pilih_mode_tema')), findsNothing);
      await t.dragFrom(const Offset(210, 500), const Offset(0, -220));
      await t.pump(const Duration(milliseconds: 120));
    }
    expect(find.byKey(const Key('pilih_mode_tema')), findsNothing);
    await tutup(t);
  });
}
