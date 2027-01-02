/// FR-152 — Lapisan bahasa (Indonesia · Melayu · Inggris).
///
/// Cara pakai: layar memanggil `tr('kunci')` (atau `tr('kunci', {'n': '3'})`
/// untuk teks berparameter) supaya teks ikut pilihan bahasa di Pengaturan.
///
/// Kejujuran status: lapisan ini + kamus + pemasangannya sudah berlaku untuk
/// kerangka aplikasi (judul tab, Pengaturan, dan semua layar baru). Layar yang
/// dibuat SEBELUM lapisan ini masih berbahasa Indonesia — dicatat apa adanya
/// di peta fitur (FR-152 SEBAGIAN), bukan diklaim tuntas.
library;

import 'package:flutter/widgets.dart';

part 'kamus/kamus_01.dart';
part 'kamus/kamus_02.dart';
part 'kamus/kamus_03.dart';
part 'kamus/kamus_04.dart';

enum Bahasa {
  indonesia('id', 'ID', 'Indonesia', Locale('id', 'ID')),
  melayu('ms', 'MS', 'Melayu', Locale('ms', 'MY')),
  inggris('en', 'EN', 'English', Locale('en', 'US'));

  const Bahasa(this.kode, this.kodePendek, this.label, this.locale);

  final String kode;
  final String kodePendek;
  final String label;
  final Locale locale;
}

Bahasa _aktif = Bahasa.indonesia;

Bahasa get bahasaAktif => _aktif;

/// Ganti bahasa aktif — dipanggil saat aplikasi mulai & dari Pengaturan.
void pakaiBahasa(Bahasa b) => _aktif = b;

Bahasa bahasaDariKode(String? kode) {
  if (kode == null) return Bahasa.indonesia;
  final k = kode.trim().toLowerCase();
  for (final b in Bahasa.values) {
    if (b.kode == k || b.kodePendek.toLowerCase() == k) return b;
  }
  return Bahasa.indonesia;
}

/// Kamus: kunci → [Indonesia, Melayu, Inggris].
///
/// Hanya kunci yang SUDAH ada di sini yang diterjemahkan. Kunci tak dikenal
/// dikembalikan apa adanya (tidak pernah menampilkan kunci mentah ke pengguna
/// karena pemanggil memakai bentuk `tr('kunci', ...)` dengan kunci yang ada).
final Map<String, List<String>> _kamus = <String, List<String>>{
  ..._kamus1,
  ..._kamus2,
  ..._kamus3,
  ..._kamus4,
};

/// Terjemahkan [kunci] ke bahasa aktif. [nilai] mengisi `{nama}` di dalam teks.
String tr(String kunci, [Map<String, String>? nilai]) {
  final baris = _kamus[kunci];
  var teks = baris == null
      ? kunci
      : baris[bahasaAktif.index].isEmpty
          ? baris[0]
          : baris[bahasaAktif.index];
  if (nilai != null) {
    for (final e in nilai.entries) {
      teks = teks.replaceAll('{${e.key}}', e.value);
    }
  }
  return teks;
}

/// Jumlah kunci yang sudah ada (dipakai uji & laporan cakupan).
int get jumlahKunciKamus => _kamus.length;

/// Kunci yang dipakai aplikasi — dijaga uji supaya tidak ada kunci kosong.
List<String> get semuaKunciKamus => _kamus.keys.toList()..sort();
