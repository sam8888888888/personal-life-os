/// Audit jelajah semua layar — membuka SETIAP rute yang terdaftar di router
/// dengan basis data uji KOSONG (keadaan pengguna baru), lalu mencatat rute
/// mana yang melempar galat.
///
/// Alat manual (bukan bagian suite harian):
///   flutter test tool/audit_semua_layar_test.dart
///
/// Keluaran akhir: `=== AUDIT SEMUA LAYAR: total=N ok=N gagal=N ===` diikuti
/// daftar `GAGAL /rute :: pesan galat`.
library;

import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:personal_life_os/app_router.dart';
import 'package:personal_life_os/core/notifikasi/jejak.dart';
import 'package:personal_life_os/core/notifikasi/layanan_notifikasi.dart';
import 'package:personal_life_os/core/notifikasi/model_pengingat.dart';
import 'package:personal_life_os/core/providers/app_providers.dart';
import 'package:personal_life_os/core/theme/app_tema.dart';
import 'package:personal_life_os/core/utils/waktu.dart';
import 'package:personal_life_os/data/database/database.dart';
import 'package:personal_life_os/data/repository/pengaturan_repository.dart';

final DateTime _waktuUji = DateTime(2026, 10, 12, 9, 30);

/// Font asli dari Flutter SDK — tanpa ini font uji (Ahem) jauh lebih lebar
/// sehingga tata letak bisa "overflow" palsu.
String _cariFontDasar() {
  final String? akar = Platform.environment['FLUTTER_ROOT'];
  const relatif = '/bin/cache/artifacts/material_fonts/';
  final kandidat = <String>[
    if (akar != null && akar.isNotEmpty) '$akar$relatif',
    '/opt/flutter$relatif',
    '/usr/local/flutter$relatif',
  ];
  for (final p in kandidat) {
    if (Directory(p).existsSync()) return p;
  }
  return kandidat.first;
}

Future<void> _muatFont(String nama, List<String> berkas) async {
  final loader = FontLoader(nama);
  for (final b in berkas) {
    final data = File('${_cariFontDasar()}$b').readAsBytesSync();
    loader.addFont(Future.value(ByteData.view(data.buffer)));
  }
  await loader.load();
}

/// Kumpulkan seluruh jalur rute (termasuk yang bersarang) dari konfigurasi.
List<String> _semuaRute(GoRouter r) {
  final hasil = <String>[];
  void telusur(List<RouteBase> daftar, String awalan) {
    for (final rute in daftar) {
      if (rute is GoRoute) {
        var p = rute.path;
        if (!p.startsWith('/')) p = '$awalan/$p';
        hasil.add(p);
        telusur(rute.routes, p);
      } else if (rute is StatefulShellRoute) {
        for (final cabang in rute.branches) {
          telusur(cabang.routes, awalan);
        }
      } else if (rute is ShellRoute) {
        telusur(rute.routes, awalan);
      }
    }
  }

  telusur(r.configuration.routes, '');
  // rute berparameter (:id) → isi dengan angka 1 agar bisa dibuka
  return hasil.map((r) => r.replaceAll(RegExp(r':[A-Za-z_]+'), '1')).toSet().toList()
    ..sort();
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID');
    pakaiSumberWaktu(() => _waktuUji);
    await _muatFont('Roboto', [
      'Roboto-Regular.ttf',
      'Roboto-Medium.ttf',
      'Roboto-Bold.ttf',
      'Roboto-Light.ttf',
      'Roboto-Black.ttf',
    ]);
    await _muatFont('MaterialIcons', ['MaterialIcons-Regular.otf']);
  });
  tearDownAll(pakaiWaktuAsli);

  Future<void> jelajah(WidgetTester tester,
      {required String label, required bool isiContoh}) async {
    penentuJejak = () async => null;
    await tester.binding.setSurfaceSize(const Size(420, 900));

    final rute = _semuaRute(buatRouter());
    final gagal = <String>[];

    for (final r in rute) {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      if (isiContoh) {
        await PengaturanRepository(db).isiContohData(acuan: _waktuUji);
      }
      try {
        await tester.pumpWidget(ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            layananNotifikasiProvider.overrideWithValue(_LayananUji()),
          ],
          child: MaterialApp.router(
            debugShowCheckedModeBanner: false,
            theme: AppTema.terang().copyWith(
              textTheme:
                  ThemeData.light().textTheme.apply(fontFamily: 'Roboto'),
            ),
            locale: const Locale('id', 'ID'),
            supportedLocales: const [Locale('id', 'ID'), Locale('en', 'US')],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            routerConfig: buatRouter(awal: r),
          ),
        ));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 400));
        final e = tester.takeException();
        if (e != null) {
          gagal.add('GAGAL $r :: ${e.toString().split('\n').first}');
        }
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 50));
      } catch (e) {
        gagal.add('GAGAL $r :: ${e.toString().split('\n').first}');
        await tester.pumpWidget(const SizedBox.shrink());
      } finally {
        await db.close();
      }
    }

    await tester.binding.setSurfaceSize(null);

    // ignore: avoid_print
    print('=== AUDIT SEMUA LAYAR [$label]: total=${rute.length} '
        'ok=${rute.length - gagal.length} gagal=${gagal.length} ===');
    for (final g in gagal) {
      // ignore: avoid_print
      print(g);
    }
  }

  testWidgets('jelajah semua rute — DB kosong',
      (tester) => jelajah(tester, label: 'kosong', isiContoh: false),
      timeout: const Timeout(Duration(minutes: 30)));

  testWidgets('jelajah semua rute — DB berisi contoh',
      (tester) => jelajah(tester, label: 'berisi contoh', isiContoh: true),
      timeout: const Timeout(Duration(minutes: 30)));
}

/// Layanan notifikasi tiruan — sama seperti di uji tangkapan layar.
class _LayananUji implements LayananNotifikasi {
  @override
  HasilPasang? get hasilPasangTerakhir => null;

  @override
  bool get siap => true;

  @override
  Future<void> siapkan() async {}

  @override
  Future<StatusIzinPengingat> statusIzin() async =>
      const StatusIzinPengingat(notifikasiDiizinkan: true, alarmTepatDiizinkan: false);

  @override
  Future<bool> mintaIzinNotifikasi() async => true;

  @override
  Future<bool> mintaIzinAlarmTepat() async => true;

  @override
  Future<void> pasangJadwal(List<Pengingat> daftar) async {}

  @override
  Future<void> batalkanSemua() async {}

  @override
  Future<void> jadwalkanSatu(Pengingat p) async {}

  @override
  Future<void> tampilkanUji({Duration tunda = const Duration(seconds: 10)}) async {}

  @override
  Future<List<({int id, String? judul, DateTime? waktu})>> tertunda() async => const [];
}
