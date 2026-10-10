// Uji pembungkus MDEK lintas perangkat (Poin 1, 10 Okt 2026).
//
// Yang dibuktikan:
// 1. dua perangkat menghitung kunci bungkus yang SAMA (ECDH + HKDF),
// 2. amplop MDEK yang dibungkus perangkat A bisa dibuka perangkat B,
// 3. perangkat KETIGA tidak bisa membukanya (gagal-tertutup),
// 4. kunci publik tahan bolak-balik teks ↔ titik, dan bentuk ngawur ditolak.
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:personal_life_os/core/sinkron/enkripsi_perangkat.dart';
import 'package:personal_life_os/core/sinkron/pembungkus_perangkat.dart';

List<int> _mdek() =>
    List<int>.generate(32, (_) => Random.secure().nextInt(256));

void main() {
  group('A. kunci pembungkus', () {
    test('A1. dua perangkat menghitung rahasia bersama yang sama', () {
      final a = KunciPembungkus.baru();
      final b = KunciPembungkus.baru();
      final dariA = kunciBungkus(privat: a.privat, publikLawan: b.publik);
      final dariB = kunciBungkus(privat: b.privat, publikLawan: a.publik);
      expect(dariA, isNotNull);
      expect(dariB, isNotNull);
      expect(dariA, equals(dariB));
      expect(dariA!.length, 32);
    });

    test('A2. perangkat ketiga menghasilkan kunci berbeda', () {
      final a = KunciPembungkus.baru();
      final b = KunciPembungkus.baru();
      final c = KunciPembungkus.baru();
      final ab = kunciBungkus(privat: a.privat, publikLawan: b.publik);
      final ca = kunciBungkus(privat: c.privat, publikLawan: a.publik);
      expect(ab, isNot(equals(ca)));
    });

    test('A3. kunci publik tahan bolak-balik teks dan dihitung ulang dari privat', () {
      final a = KunciPembungkus.baru();
      expect(kunciPublikDariTeks(a.publikTeks), equals(a.publik));
      final ulang = KunciPembungkus.dariPrivatBytes(a.privatBytes);
      expect(ulang, isNotNull);
      expect(ulang!.publik, equals(a.publik));
      expect(ulang.privat, equals(a.privat));
      expect(a.publik.length, 65);
      expect(a.publik.first, 0x04);
    });

    test('A4. bentuk kunci ngawur ditolak', () {
      expect(kunciPublikDariTeks(''), isNull);
      expect(kunciPublikDariTeks('pk256:bukan-base64!!'), isNull);
      expect(kunciPublikDariTeks(teksKunciPublik(List<int>.filled(64, 1))), isNull);
      expect(kunciBungkus(privat: KunciPembungkus.baru().privat,
          publikLawan: List<int>.filled(10, 0)), isNull);
      expect(KunciPembungkus.dariPrivatBytes(List<int>.filled(31, 1)), isNull);
    });
  });

  group('B. bungkus MDEK antar perangkat', () {
    test('B1. A membungkus untuk B, B bisa membuka', () {
      final a = KunciPembungkus.baru();
      final b = KunciPembungkus.baru();
      final mdek = _mdek();
      final kunciAb = kunciBungkus(privat: a.privat, publikLawan: b.publik)!;
      final amplop = bungkusMdek(mdek: mdek, kunci: kunciAb);

      final kunciBa = kunciBungkus(privat: b.privat, publikLawan: a.publik)!;
      final dibuka = bukaBungkusMdek(amplop: amplop, kunci: kunciBa);
      expect(dibuka, equals(mdek));
    });

    test('B2. perangkat lain (C) TIDAK bisa membuka amplop itu', () {
      final a = KunciPembungkus.baru();
      final b = KunciPembungkus.baru();
      final c = KunciPembungkus.baru();
      final mdek = _mdek();
      final amplop = bungkusMdek(
          mdek: mdek, kunci: kunciBungkus(privat: a.privat, publikLawan: b.publik)!);

      final kunciCa = kunciBungkus(privat: c.privat, publikLawan: a.publik)!;
      expect(bukaBungkusMdek(amplop: amplop, kunci: kunciCa), isNull);
      // kunci perangkat biasa pun tidak bisa membukanya
      expect(bukaBungkusMdek(amplop: amplop, kunci: kunciPerangkatBaru()), isNull);
    });

    test('B3. amplop rusak / terpotong tidak menghasilkan kunci asal-asalan', () {
      final a = KunciPembungkus.baru();
      final b = KunciPembungkus.baru();
      final kunci = kunciBungkus(privat: a.privat, publikLawan: b.publik)!;
      final amplop = bungkusMdek(mdek: _mdek(), kunci: kunci);
      final mentah = base64Decode(amplop.substring(awalanAmplopMdek.length));
      final terpotong = '$awalanAmplopMdek${base64Encode(mentah.sublist(0, 40))}';
      expect(bukaBungkusMdek(amplop: terpotong, kunci: kunci), isNull);
      expect(bukaBungkusMdek(amplop: 'bukan-amplop', kunci: kunci), isNull);
    });

    test('B4. dua perangkat berbeda tidak pernah dapat kunci sama', () {
      final a = KunciPembungkus.baru();
      final b = KunciPembungkus.baru();
      final k1 = kunciBungkus(privat: a.privat, publikLawan: b.publik);
      final k2 = kunciBungkus(privat: a.privat, publikLawan: b.publik);
      expect(k1, equals(k2)); // deterministik untuk pasangan yang sama
      final c = KunciPembungkus.baru();
      expect(kunciBungkus(privat: c.privat, publikLawan: b.publik),
          isNot(equals(k1)));
    });
  });

  group('C. bentuk simpanan kunci privat', () {
    test('C1. kunci privat 32 byte dan bisa dipulihkan', () {
      final a = KunciPembungkus.baru();
      expect(a.privatBytes.length, 32);
      final pulih = KunciPembungkus.dariPrivatBytes(a.privatBytes);
      expect(pulih!.publikTeks, equals(a.publikTeks));
      expect(Uint8List.fromList(pulih.privatBytes), equals(Uint8List.fromList(a.privatBytes)));
    });
  });
}
