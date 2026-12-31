/// Uji hitungan rentang target (murni, tanpa basis data).
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:personal_life_os/core/kesehatan/vital_target.dart';

void main() {
  test('hitungRentang: menghitung yang masuk batas dan rata-ratanya', () {
    final h = hitungRentang(<double>[100, 120, 150],
        min: 80, maks: 130);
    expect(h.jumlah, 3);
    expect(h.dalamRentang, 2);
    expect(h.persen!.round(), 67);
    expect(h.rataRata!.round(), 123);
    expect(h.adaData, isTrue);
  });

  test('hitungRentang: daftar kosong tidak memberi persen', () {
    final h = hitungRentang(const <double>[], min: 0, maks: 10);
    expect(h.jumlah, 0);
    expect(h.persen, isNull);
    expect(h.adaData, isFalse);
  });

  test('batas gula: konteks Puasa memakai rentang puasa, lainnya sesudah makan',
      () {
    const t = TargetVital();
    expect(batasGula('Puasa', t), <double>[80, 130]);
    expect(batasGula('Sesudah makan', t), <double>[0, 180]);
    expect(batasGula(null, t), <double>[0, 180]);
  });

  test('tekanan darah masuk rentang hanya bila kedua angka di bawah batas',
      () {
    const t = TargetVital();
    expect(tensiDalamRentang(120, 80, t), isTrue);
    expect(tensiDalamRentang(135, 80, t), isFalse);
    expect(tensiDalamRentang(120, 85, t), isFalse);
  });

  test('salin() hanya mengganti yang disebut', () {
    const t = TargetVital();
    final b = t.salin(sistolikMaks: 140);
    expect(b.sistolikMaks, 140);
    expect(b.diastolikMaks, t.diastolikMaks);
    expect(b.gulaPuasaMaks, t.gulaPuasaMaks);
  });
}
