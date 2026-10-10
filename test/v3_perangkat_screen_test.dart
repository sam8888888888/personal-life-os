/// Uji layar pencabutan perangkat (10 Okt 2026).
///
/// Layar ini yang dipakai saat HP Papi hilang: pilih HP yang hilang → Cabut →
/// server menolak HP itu + kunci data diputar. Uji di sini memakai jalur yang
/// disuntik (bukan jaringan sungguhan) supaya hasilnya pasti dan cepat.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_life_os/features/akun/perangkat_screen.dart';

const String uidIni = 'hp-ini';

List<Map<String, dynamic>> _perangkatContoh() => [
      {
        'uid': uidIni,
        'nama': 'HP Papi',
        'platform': 'android',
        'terakhir_lihat': '2026-10-10T18:00:00Z',
        'dicabut_pada': null,
      },
      {
        'uid': 'hp-mami',
        'nama': 'HP Mami',
        'platform': 'android',
        'terakhir_lihat': '2026-10-09T10:00:00Z',
        'dicabut_pada': null,
      },
      {
        'uid': 'hp-lama',
        'nama': 'HP Lama',
        'platform': 'android',
        'terakhir_lihat': '2026-10-01T09:00:00Z',
        'dicabut_pada': '2026-10-02T08:00:00Z',
      },
    ];

Widget _bungkus(Widget child) => ProviderScope(child: MaterialApp(home: child));

void main() {
  group('A. daftar perangkat', () {
    testWidgets('menampilkan semua perangkat, menandai HP ini dan yang dicabut',
        (t) async {
      await t.pumpWidget(_bungkus(PerangkatScreen(
        ambilPerangkat: () async => _perangkatContoh(),
        uidPerangkatIni: () async => uidIni,
      )));
      await t.pumpAndSettle();

      expect(find.text('HP Papi'), findsOneWidget);
      expect(find.text('HP Mami'), findsOneWidget);
      expect(find.text('HP Lama'), findsOneWidget);
      expect(find.textContaining('HP ini'), findsOneWidget,
          reason: 'perangkat ini harus diberi tanda supaya tidak salah cabut');
      expect(find.textContaining('SUDAH DICABUT'), findsOneWidget);
      expect(find.textContaining('terakhir dilihat: 2026-10-09'), findsOneWidget);
    });

    testWidgets('HP ini dan perangkat yang sudah dicabut tidak punya tombol Cabut',
        (t) async {
      await t.pumpWidget(_bungkus(PerangkatScreen(
        ambilPerangkat: () async => _perangkatContoh(),
        uidPerangkatIni: () async => uidIni,
      )));
      await t.pumpAndSettle();

      expect(find.byKey(const Key('perangkat_cabut_hp-ini')), findsNothing,
          reason: 'HP sendiri tidak boleh dicabut dari HP itu');
      expect(find.byKey(const Key('perangkat_cabut_hp-lama')), findsNothing,
          reason: 'perangkat yang sudah dicabut tidak perlu dicabut lagi');
      expect(find.byKey(const Key('perangkat_cabut_hp-mami')), findsOneWidget);
    });

    testWidgets('gagal mengambil daftar → pesan jujur, bukan daftar kosong',
        (t) async {
      await t.pumpWidget(_bungkus(PerangkatScreen(
        ambilPerangkat: () async => throw StateError('Server tidak menjawab.'),
        uidPerangkatIni: () async => uidIni,
      )));
      await t.pumpAndSettle();

      expect(find.byKey(const Key('perangkat_galat')), findsOneWidget);
      expect(find.textContaining('Server tidak menjawab'), findsOneWidget);
    });
  });

  group('B. pencabutan', () {
    testWidgets('minta konfirmasi dulu, lalu menjalankan pencabutan sekali',
        (t) async {
      final dipanggil = <String>[];
      await t.pumpWidget(_bungkus(PerangkatScreen(
        ambilPerangkat: () async => _perangkatContoh(),
        uidPerangkatIni: () async => uidIni,
        lakukanCabut: (uid, nama) async {
          dipanggil.add('$uid|$nama');
          return const HasilCabut(
            namaPerangkat: 'HP Mami',
            epochBaru: 7,
            perangkatDilayani: 1,
            perangkatGagal: [],
            catatanSinkron: '2 dikirim, 0 diterapkan',
          );
        },
      )));
      await t.pumpAndSettle();

      await t.tap(find.byKey(const Key('perangkat_cabut_hp-mami')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('perangkat_dialog_cabut')), findsOneWidget);
      expect(find.textContaining('HP Mami'), findsWidgets);
      expect(dipanggil, isEmpty, reason: 'belum boleh jalan sebelum dikonfirmasi');

      await t.tap(find.byKey(const Key('perangkat_dialog_cabut_ya')));
      await t.pumpAndSettle();

      expect(dipanggil, ['hp-mami|HP Mami']);
      expect(find.byKey(const Key('perangkat_dialog_hasil')), findsOneWidget);
      expect(find.textContaining('epoch 7'), findsOneWidget);
      expect(find.textContaining('1 perangkat lain sudah menerima kunci baru'),
          findsOneWidget);
    });

    testWidgets('batal → tidak ada pencabutan', (t) async {
      var jumlah = 0;
      await t.pumpWidget(_bungkus(PerangkatScreen(
        ambilPerangkat: () async => _perangkatContoh(),
        uidPerangkatIni: () async => uidIni,
        lakukanCabut: (uid, nama) async {
          jumlah++;
          return const HasilCabut(
            namaPerangkat: 'HP Mami',
            epochBaru: 1,
            perangkatDilayani: 0,
            perangkatGagal: [],
            catatanSinkron: '',
          );
        },
      )));
      await t.pumpAndSettle();

      await t.tap(find.byKey(const Key('perangkat_cabut_hp-mami')));
      await t.pumpAndSettle();
      await t.tap(find.text('Batal'));
      await t.pumpAndSettle();

      expect(jumlah, 0);
      expect(find.byKey(const Key('perangkat_dialog_cabut')), findsNothing);
    });

    testWidgets('pencabutan gagal → pesan galat ditampilkan apa adanya',
        (t) async {
      await t.pumpWidget(_bungkus(PerangkatScreen(
        ambilPerangkat: () async => _perangkatContoh(),
        uidPerangkatIni: () async => uidIni,
        lakukanCabut: (uid, nama) async =>
            throw StateError('Kunci data belum dibuka di HP ini.'),
      )));
      await t.pumpAndSettle();

      await t.tap(find.byKey(const Key('perangkat_cabut_hp-mami')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('perangkat_dialog_cabut_ya')));
      await t.pumpAndSettle();

      expect(find.byKey(const Key('perangkat_dialog_gagal')), findsOneWidget);
      expect(find.textContaining('Kunci data belum dibuka'), findsOneWidget);
    });
  });
}
