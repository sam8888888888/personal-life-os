/// Uji hitungan siklus haid (murni, tanpa basis data).
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:personal_life_os/core/kesehatan/siklus_haid.dart';

RiwayatSiklus r(int y, int m, int d, {int? lama}) => RiwayatSiklus(
      mulai: DateTime(y, m, d),
      selesai: lama == null ? null : DateTime(y, m, d + lama - 1),
    );

void main() {
  test('satu catatan: memakai angka bawaan 28/5 dan belum ada perkiraan',
      () {
    final hasil = hitungRingkasSiklus(
      <RiwayatSiklus>[r(2026, 1, 1)],
      sekarang: DateTime(2026, 1, 2),
    );
    expect(hasil.pakaiBawaan, isTrue);
    expect(hasil.rataSiklus, siklusBawaan);
    expect(hasil.rataLamaHaid, lamaHaidBawaan);
    expect(hasil.jumlahSiklus, 0);
    expect(hasil.berikutnya, isNotNull);
  });

  test('tiga siklus 28 hari: rata-rata 28 dan perkiraan maju dari catatan terakhir',
      () {
    final hasil = hitungRingkasSiklus(
      <RiwayatSiklus>[
        r(2026, 1, 1, lama: 5),
        r(2026, 1, 29, lama: 5),
        r(2026, 2, 26, lama: 5),
      ],
      sekarang: DateTime(2026, 3, 10),
    );
    expect(hasil.rataSiklus, 28);
    expect(hasil.rataLamaHaid, 5);
    expect(hasil.jumlahSiklus, 2);
    expect(hasil.berikutnya, DateTime(2026, 3, 26));
    expect(hasil.sisaHari(DateTime(2026, 3, 10)), 16);
    // Ovulasi H-14 = 12 Mar, jendela subur ± 2 hari.
    expect(hasil.suburMulai, DateTime(2026, 3, 10));
    expect(hasil.suburSelesai, DateTime(2026, 3, 14));
    expect(hasil.sedangHaid, isFalse);
  });

  test('siklus tidak teratur: memakai rata-rata siklus yang sah saja', () {
    final hasil = hitungRingkasSiklus(
      <RiwayatSiklus>[
        r(2026, 1, 1),
        r(2026, 1, 6), // beda 5 hari -> di luar batas, diabaikan
        r(2026, 2, 3), // beda 28 hari dari 6 Jan? 6 Jan->3 Feb = 28
        r(2026, 3, 3), // 28 hari
      ],
      sekarang: DateTime(2026, 3, 5),
    );
    expect(hasil.rataSiklus, 28);
    expect(hasil.jumlahSiklus, 2);
  });

  test('sedang haid: hari ke-N dihitung dari hari pertama', () {
    final hasil = hitungRingkasSiklus(
      <RiwayatSiklus>[r(2026, 5, 10, lama: 5)],
      sekarang: DateTime(2026, 5, 12),
    );
    expect(hasil.sedangHaid, isTrue);
    expect(hasil.hariKe, 3);
  });

  test('perkiraan maju ke depan bila catatan terakhir sudah lama', () {
    final hasil = hitungRingkasSiklus(
      <RiwayatSiklus>[r(2026, 1, 1), r(2026, 1, 29), r(2026, 2, 26)],
      sekarang: DateTime(2026, 4, 2),
    );
    expect(hasil.berikutnya!.isAfter(DateTime(2026, 4, 2)), isTrue);
  });

  test('hariHaid menandai semua hari dari mulai sampai selesai', () {
    final Set<DateTime> hari = hariHaid(<RiwayatSiklus>[r(2026, 1, 1, lama: 4)]);
    expect(hari.length, 4);
    expect(hari.contains(DateTime(2026, 1, 4)), isTrue);
    expect(hari.contains(DateTime(2026, 1, 5)), isFalse);
  });
}
