/// Peta nama ikon & warna kategori arus kas (FR-71).
///
/// Nilai disimpan sebagai teks di tabel `kategori_transaksi` (`ikon`, `warna`),
/// jadi berkas ini menerjemahkannya ke [PhosphorDuotoneIconData] dan [Color] untuk layar.
///
/// AMAN KALAU KOSONG / TIDAK DIKENAL: selalu ada nilai cadangan
/// ([PhosphorIconsDuotone.squaresFour] dan [warnaKategoriBawaan]) supaya layar tidak rusak saat
/// nama ikon baru dipakai seed tanpa didaftarkan di sini.
library;

import 'package:flutter/material.dart';
import 'package:phosphor_glyphs/phosphor_glyphs.dart';

/// Nama ikon Material yang dikenal (urutan = urutan tampil di pemilih ikon).
const Map<String, PhosphorDuotoneIconData> petaIkonKategori = {
  'category': PhosphorIconsDuotone.squaresFour,
  'home': PhosphorIconsDuotone.house,
  'restaurant': PhosphorIconsDuotone.forkKnife,
  'directions_bus': PhosphorIconsDuotone.bus,
  'directions_car': PhosphorIconsDuotone.car,
  'school': PhosphorIconsDuotone.graduationCap,
  'family_restroom': PhosphorIconsDuotone.users,
  'movie': PhosphorIconsDuotone.filmSlate,
  'health_and_safety': PhosphorIconsDuotone.shieldCheck,
  'medical_services': PhosphorIconsDuotone.firstAidKit,
  'shopping_bag': PhosphorIconsDuotone.shoppingBag,
  'shopping_cart': PhosphorIconsDuotone.shoppingCart,
  'credit_card': PhosphorIconsDuotone.creditCard,
  'receipt_long': PhosphorIconsDuotone.receipt,
  'payments': PhosphorIconsDuotone.money,
  'business_center': PhosphorIconsDuotone.briefcase,
  'storefront': PhosphorIconsDuotone.storefront,
  'sell': PhosphorIconsDuotone.tag,
  'account_balance': PhosphorIconsDuotone.bank,
  'account_balance_wallet': PhosphorIconsDuotone.wallet,
  'card_giftcard': PhosphorIconsDuotone.gift,
  'redeem': PhosphorIconsDuotone.gift,
  'trending_up': PhosphorIconsDuotone.trendUp,
  'savings': PhosphorIconsDuotone.piggyBank,
  'subscriptions': PhosphorIconsDuotone.repeat,
  'laptop_mac': PhosphorIconsDuotone.laptop,
  'work': PhosphorIconsDuotone.briefcase,
  'home_work': PhosphorIconsDuotone.buildings,
  'wifi': PhosphorIconsDuotone.wifiHigh,
  'phone_android': PhosphorIconsDuotone.deviceMobile,
  'bolt': PhosphorIconsDuotone.lightning,
  'water_drop': PhosphorIconsDuotone.drop,
  'coffee': PhosphorIconsDuotone.coffee,
  'pets': PhosphorIconsDuotone.pawPrint,
  'fitness_center': PhosphorIconsDuotone.barbell,
  'book': PhosphorIconsDuotone.book,
  'music_note': PhosphorIconsDuotone.musicNote,
  'flight': PhosphorIconsDuotone.airplane,
  'sports_esports': PhosphorIconsDuotone.gameController,
  'checkroom': PhosphorIconsDuotone.coatHanger,
  'celebration': PhosphorIconsDuotone.confetti,
  'volunteer_activism': PhosphorIconsDuotone.handHeart,
};

/// Pilihan ikon untuk pengguna — seluruh isi [petaIkonKategori], jadi tidak
/// mungkin ada nama ikon yang tidak dikenal.
final List<String> pilihanIkon =
    petaIkonKategori.keys.toList(growable: false);

/// Ikon dari nama; [PhosphorIconsDuotone.squaresFour] bila kosong atau tidak dikenal.
PhosphorDuotoneIconData ikonKategori(String? nama) {
  final kunci = nama?.trim() ?? '';
  if (kunci.isEmpty) return PhosphorIconsDuotone.squaresFour;
  return petaIkonKategori[kunci] ?? PhosphorIconsDuotone.squaresFour;
}

/// Warna cadangan bila nama warna kosong atau tidak sah.
const Color warnaKategoriBawaan = Color(0xFF4A90D9);

/// Warna heks yang dikenal (urutan = urutan tampil di pemilih warna).
const Map<String, Color> petaWarnaKategori = {
  '#6D4C41': Color(0xFF6D4C41),
  '#F4511E': Color(0xFFF4511E),
  '#43A047': Color(0xFF43A047),
  '#7CB342': Color(0xFF7CB342),
  '#D81B60': Color(0xFFD81B60),
  '#8E24AA': Color(0xFF8E24AA),
  '#E53935': Color(0xFFE53935),
  '#546E7A': Color(0xFF546E7A),
  '#3949AB': Color(0xFF3949AB),
  '#1E88E5': Color(0xFF1E88E5),
  '#757575': Color(0xFF757575),
  '#4A90D9': Color(0xFF4A90D9),
  '#00897B': Color(0xFF00897B),
  '#00ACC1': Color(0xFF00ACC1),
  '#5E35B1': Color(0xFF5E35B1),
  '#FB8C00': Color(0xFFFB8C00),
  '#FFB300': Color(0xFFFFB300),
};

/// Pilihan warna untuk pengguna — seluruh isi [petaWarnaKategori].
final List<String> pilihanWarna =
    petaWarnaKategori.keys.toList(growable: false);

/// Warna dari teks heks `#RRGGBB` (juga menerima heks baru yang belum ada di
/// peta). Kembali ke [warnaKategoriBawaan] bila kosong / tidak sah.
Color warnaKategori(String? heks) {
  final teks = heks?.trim().toUpperCase() ?? '';
  if (teks.isEmpty) return warnaKategoriBawaan;
  final dikenal = petaWarnaKategori[teks];
  if (dikenal != null) return dikenal;
  final angka = teks.startsWith('#') ? teks.substring(1) : teks;
  if (angka.length != 6) return warnaKategoriBawaan;
  final nilai = int.tryParse(angka, radix: 16);
  if (nilai == null) return warnaKategoriBawaan;
  return Color(0xFF000000 | nilai);
}

/// [Color] -> teks heks `#RRGGBB` (bentuk yang disimpan di database).
String heksDariWarna(Color c) {
  String dua(int v) => v.toRadixString(16).padLeft(2, '0').toUpperCase();
  return '#${dua((c.r * 255).round())}${dua((c.g * 255).round())}'
      '${dua((c.b * 255).round())}';
}
