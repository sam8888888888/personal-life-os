/// Hitungan kalori murni (tanpa basis data): MET, BMR, tidur.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:personal_life_os/core/kesehatan/kalori.dart';

void main() {
  group('aktivitas (MET × berat × jam)', () {
    test('daftar aktivitas tidak kosong dan kode unik', () {
      expect(daftarAktivitasKalori.length, greaterThan(15));
      final kode = daftarAktivitasKalori.map((a) => a.kode).toSet();
      expect(kode.length, daftarAktivitasKalori.length);
      for (final a in daftarAktivitasKalori) {
        expect(a.met, greaterThan(0));
        expect(a.sumber, isNotEmpty);
        if (a.mode == ModeHitung.km) expect(a.kph, isNotNull);
        if (a.mode == ModeHitung.ulangan) expect(a.detikPerUlangan, isNotNull);
      }
    });

    test('lari 5 km (9,5 km/j) 70 kg ≈ 343 kkal', () {
      final a = cariAktivitasKalori('lari_5k')!;
      final kalori = kaloriAktivitas(a, beratKg: 70, km: 5)!;
      expect(kalori, closeTo(342.5, 2.5));
      expect(jamAktivitas(a, km: 5)!, closeTo(0.5263, 0.001));
    });

    test('berenang aktif 15 menit 70 kg ≈ 171 kkal', () {
      final a = cariAktivitasKalori('renang_aktif')!;
      expect(kaloriAktivitas(a, beratKg: 70, menit: 15)!, closeTo(171.5, 1.5));
    });

    test('push up 100 kali 70 kg ≈ 22 kkal (3 detik per ulangan)', () {
      final a = cariAktivitasKalori('push_up')!;
      final kalori = kaloriAktivitas(a, beratKg: 70, ulangan: 100)!;
      expect(kalori, closeTo(22.17, 0.3));
      expect(jamAktivitas(a, ulangan: 100)! * 60, closeTo(5.0, 0.01));
    });

    test('angka belum lengkap → null (bukan 0)', () {
      final a = cariAktivitasKalori('push_up')!;
      expect(kaloriAktivitas(a, beratKg: 70), isNull);
      expect(kaloriAktivitas(a, beratKg: null, ulangan: 100), isNull);
      expect(kaloriAktivitas(a, beratKg: 0, ulangan: 100), isNull);
      expect(jamAktivitas(a, ulangan: 0), isNull);
      expect(kaloriAktivitas(cariAktivitasKalori('lari_5k')!,
          beratKg: 70, km: -1), isNull);
    });

    test('berat lebih besar → kalori lebih besar (sebanding)', () {
      final a = cariAktivitasKalori('jalan_cepat')!;
      final ringan = kaloriAktivitas(a, beratKg: 60, menit: 30)!;
      final berat = kaloriAktivitas(a, beratKg: 90, menit: 30)!;
      expect(berat / ringan, closeTo(1.5, 0.001));
    });
  });

  group('BMR Mifflin-St Jeor', () {
    test('laki-laki 70 kg, 170 cm, 30 tahun = 1.617,5 kkal', () {
      expect(
        bmrMifflin(beratKg: 70, tinggiCm: 170, umur: 30, lakiLaki: true)!,
        closeTo(1617.5, 0.01),
      );
    });

    test('perempuan 60 kg, 160 cm, 30 tahun = 1.289 kkal', () {
      expect(
        bmrMifflin(beratKg: 60, tinggiCm: 160, umur: 30, lakiLaki: false)!,
        closeTo(1289.0, 0.01),
      );
    });

    test('data belum lengkap → null', () {
      expect(bmrMifflin(beratKg: 70, tinggiCm: 170, umur: null, lakiLaki: true),
          isNull);
      expect(bmrMifflin(beratKg: null, tinggiCm: 170, umur: 30, lakiLaki: true),
          isNull);
      expect(bmrMifflin(beratKg: 70, tinggiCm: 170, umur: 3, lakiLaki: true),
          isNull);
    });

    test('tidur 7 jam ≈ 0,95 × BMR/24 per jam', () {
      expect(kaloriTidur(bmr: 1617.5, jamTidur: 7), closeTo(448.2, 0.5));
      expect(kaloriTidur(bmr: 1617.5, jamTidur: 0), 0);
      expect(kaloriTidur(bmr: 0, jamTidur: 7), 0);
    });

    test('daftar faktor aktivitas berurutan naik', () {
      expect(daftarFaktorAktivitas.first.nilai, 1.2);
      expect(daftarFaktorAktivitas.last.nilai, 1.9);
      expect(faktorAktivitasBawaan().nilai, 1.375);
    });
  });
}
