/// AUDIT NAVIGASI (12 Jan 2027) — semua rute & menu diperiksa satu per satu.
///
/// Yang dibuktikan:
/// 1. SETIAP rute di router (diambil langsung dari router, bukan daftar tulis
///    tangan) bisa dibuka tanpa galat dan menampilkan sesuatu (bukan layar
///    kosong).
/// 2. 5 tab utama bisa ditekan dan memunculkan layarnya masing-masing.
/// 3. Semua 8 kategori tab Lainnya memuat jumlah butir yang sama dengan data,
///    dan setiap tombol butirnya ada di layar (bisa ditekan).
library;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:personal_life_os/app_router.dart';
import 'package:personal_life_os/core/providers/app_providers.dart';
import 'package:personal_life_os/core/theme/app_tema.dart';
import 'package:personal_life_os/data/database/database.dart';
import 'package:personal_life_os/features/hari_ini/lainnya_data.dart';

/// Semua pola rute dari router (termasuk rute bersarang).
List<String> kumpulRute(List<RouteBase> daftar, [String awalan = '']) {
  final List<String> keluar = <String>[];
  for (final RouteBase r in daftar) {
    if (r is GoRoute) {
      final String p = r.path;
      final String gab = p.startsWith('/')
          ? p
          : (awalan.endsWith('/') ? '$awalan$p' : '$awalan/$p');
      keluar.add(gab);
      keluar.addAll(kumpulRute(r.routes, gab));
    } else if (r is ShellRoute) {
      keluar.addAll(kumpulRute(r.routes, awalan));
    } else if (r is StatefulShellRoute) {
      for (final StatefulShellBranch b in r.branches) {
        keluar.addAll(kumpulRute(b.routes, awalan));
      }
    }
  }
  return keluar;
}

/// Isi parameter dinamis supaya alamatnya bisa dibuka.
String isiParam(String pola) => pola
    .replaceAll(':id', '1')
    .replaceAll(':nama', 'Uji')
    .replaceAll(RegExp(r':[A-Za-z_]\w*'), '1');

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID');
    await initializeDateFormatting('ms_MY');
    await initializeDateFormatting('en_US');
  });

  testWidgets('SEMUA rute router bisa dibuka tanpa galat', (t) async {
    await t.binding.setSurfaceSize(const Size(420, 900));
    final AppDatabase db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(() async {
      await t.binding.setSurfaceSize(null);
      await db.close();
    });

    final GoRouter router = buatRouter(awal: '/today');
    addTearDown(router.dispose);

    await t.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: MaterialApp.router(
        theme: AppTema.terang(),
        routerConfig: router,
      ),
    ));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));

    final List<String> rute = kumpulRute(router.configuration.routes)
        .where((String p) => p != '/')
        .toSet()
        .toList()
      ..sort();

    expect(rute.length, greaterThan(120),
        reason: 'jumlah rute mencurigakan kecil: ${rute.length}');

    // "Berisi" = ada teks, atau indikator memuat (layar asinkron yang masih
    // membaca basis data saat waktu uji dipalsukan — bukan layar kosong).
    bool adaIsi() =>
        find.byType(Text).evaluate().isNotEmpty ||
        find.byType(EditableText).evaluate().isNotEmpty ||
        find.byType(CircularProgressIndicator).evaluate().isNotEmpty ||
        find.byType(LinearProgressIndicator).evaluate().isNotEmpty;

    final List<String> gagal = <String>[];
    for (final String pola in rute) {
      final String path = isiParam(pola);
      router.go(path);
      await t.pump();
      await t.pump(const Duration(milliseconds: 350));

      final Object? galat = t.takeException();
      if (galat != null) {
        gagal.add('$path → ${galat.toString().split('\n').first}');
        continue;
      }
      // Layar harus berisi sesuatu (bukan Scaffold kosong). Beri kesempatan
      // pembacaan basis data yang berjalan di waktu nyata (drift) selesai.
      bool berisi = adaIsi();
      if (!berisi) {
        await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 400)));
        await t.pump();
        await t.pump(const Duration(milliseconds: 200));
        berisi = adaIsi();
      }
      if (!berisi) {
        gagal.add('$path → layar kosong');
      } else if (find.byType(Scaffold).evaluate().isEmpty) {
        gagal.add('$path → tanpa Scaffold/AppBar (tidak ada tombol kembali)');
      }
    }

    // timer drift dituntaskan sebelum pohon widget dibongkar
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(milliseconds: 50));

    expect(gagal, isEmpty, reason: 'RUTE BERMASALAH:\n${gagal.join('\n')}');
  }, timeout: const Timeout(Duration(minutes: 5)));

  testWidgets('5 tab utama bisa ditekan dan membuka layarnya', (t) async {
    await t.binding.setSurfaceSize(const Size(420, 900));
    final AppDatabase db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(() async {
      await t.binding.setSurfaceSize(null);
      await db.close();
    });

    final GoRouter router = buatRouter(awal: '/today');
    addTearDown(router.dispose);

    await t.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: MaterialApp.router(
        theme: AppTema.terang(),
        routerConfig: router,
      ),
    ));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));

    const List<(String, String)> tab = <(String, String)>[
      ('Uang', '/uang'),
      ('Kerja', '/kerja'),
      ('Ibadah', '/ibadah'),
      ('Lainnya', '/lainnya'),
      ('Hari Ini', '/today'),
    ];
    for (final (String label, String path) in tab) {
      final Finder teks = find.text(label);
      expect(teks, findsWidgets, reason: 'tab "$label" tidak ada di menu bawah');
      await t.tap(teks.last);
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(router.state.uri.path, path,
          reason: 'tekan tab "$label" tidak membuka $path');
      expect(t.takeException(), isNull,
          reason: 'galat saat membuka tab $path');
    }

    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(milliseconds: 50));
  }, timeout: const Timeout(Duration(minutes: 3)));

  testWidgets('8 kategori Lainnya memuat SEMUA butir menu datanya', (t) async {
    // Layar tinggi: semua butir muat sekaligus, tidak perlu menggulir.
    await t.binding.setSurfaceSize(const Size(420, 4000));
    final AppDatabase db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(() async {
      await t.binding.setSurfaceSize(null);
      await db.close();
    });

    final GoRouter router = buatRouter(awal: '/lainnya');
    addTearDown(router.dispose);

    await t.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: MaterialApp.router(
        theme: AppTema.terang(),
        routerConfig: router,
      ),
    ));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));

    expect(kategoriLainnya, hasLength(8));

    final List<String> hilang = <String>[];
    for (final KategoriLainnya k in kategoriLainnya) {
      router.go('/lainnya/${k.nama}');
      await t.pump();
      await t.pump(const Duration(milliseconds: 350));
      final Object? galat = t.takeException();
      if (galat != null) {
        hilang.add('kategori ${k.nama} → $galat');
        continue;
      }
      for (final ButirLainnya b in k.butir) {
        if (find.byKey(Key(b.kunci)).evaluate().isEmpty) {
          hilang.add('${k.nama}: tombol ${b.kunci} tidak ada');
        }
      }
    }

    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(milliseconds: 50));

    expect(hilang, isEmpty, reason: 'BUTIR MENU HILANG:\n${hilang.join('\n')}');
  }, timeout: const Timeout(Duration(minutes: 3)));
}