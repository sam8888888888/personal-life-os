/// AUDIT: 4 layar yang dibuka lewat push dari tab Uang — apakah punya
/// Scaffold/AppBar dan apakah isinya (TextField) bisa dirender tanpa galat?
library;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_life_os/app_router.dart';
import 'package:personal_life_os/core/providers/app_providers.dart';
import 'package:personal_life_os/core/theme/app_tema.dart';
import 'package:personal_life_os/data/database/database.dart';

void main() {
  for (final String rute in <String>[
    '/uang/mata-uang',
    '/tagihan/pusat-bayar',
    '/tagihan/pola-bayar',
    '/tagihan/pengingat-multi-kanal',
  ]) {
    testWidgets('periksa $rute', (t) async {
      await t.binding.setSurfaceSize(const Size(420, 900));
      final AppDatabase db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(() async {
        await t.binding.setSurfaceSize(null);
        await db.close();
      });

      final router = buatRouter(awal: rute);
      addTearDown(router.dispose);

      await t.pumpWidget(ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: MaterialApp.router(
          theme: AppTema.terang(),
          routerConfig: router,
        ),
      ));
      await t.pump();
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 700)));
      await t.pump();
      await t.pump(const Duration(milliseconds: 200));

      final Map<String, Object?> info = <String, Object?>{
        'rute': rute,
        'scaffold': find.byType(Scaffold).evaluate().length,
        'appbar': find.byType(AppBar).evaluate().length,
        'text': find.byType(Text).evaluate().length,
        'textfield': find.byType(TextField).evaluate().length,
        'spinner': find.byType(CircularProgressIndicator).evaluate().length,
        'galat': t.takeException()?.toString().split('\n').first,
      };
      // ignore: avoid_print
      print('AUDIT $info');

      await t.pumpWidget(const SizedBox.shrink());
      await t.pump(const Duration(milliseconds: 50));
    });
  }
}