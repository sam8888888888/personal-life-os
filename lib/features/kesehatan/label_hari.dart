/// Label hari Bahasa Indonesia untuk grafik & riwayat.
library;
import '../../core/utils/tanggal_utils.dart';

/// "Sen" untuk 2026-09-14 (Senin) — mengikuti bahasa aktif.
String labelHariSingkat(DateTime t) => namaHariPendek(t.weekday);

/// "Senin" untuk 2026-09-14 — mengikuti bahasa aktif.
String labelHariPanjang(DateTime t) => namaHariPanjang(t.weekday);

/// "14/09" — tanggal ringkas tanpa pustaka locale.
String labelTanggalPendek(DateTime t) =>
    '${t.day.toString().padLeft(2, '0')}/${t.month.toString().padLeft(2, '0')}';

/// "14 Sep 2026" — bulan disingkat Bahasa Indonesia.
String labelTanggalSedang(DateTime t) => '${t.day} ${bulanSingkat(t.month)} ${t.year}';

/// "Sep" untuk bulan 9.
String bulanSingkat(int bulan) => namaBulanPendek(bulan);
