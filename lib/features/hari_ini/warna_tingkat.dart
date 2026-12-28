/// Warna & ikon untuk Modul 0.
///
/// `netral` sengaja abu-abu: data yang belum ada bukan nilai buruk (III-11).
library;

import 'package:flutter/material.dart';

import 'package:phosphor_glyphs/phosphor_glyphs.dart';

import '../../core/hari_ini/model_hari_ini.dart';
import '../../core/theme/app_tema.dart';

Color warnaTingkat(TingkatPrioritas t, ThemeData tema) => switch (t) {
      TingkatPrioritas.merah => const Color(0xFFC62828),
      TingkatPrioritas.oranye => const Color(0xFFEF6C00),
      TingkatPrioritas.kuning => const Color(0xFFF9A825),
      TingkatPrioritas.hijau => const Color(0xFF2E7D32),
      TingkatPrioritas.netral => tema.colorScheme.outline,
    };

PhosphorDuotoneIconData ikonPilar(Pilar p) => switch (p) {
      Pilar.health => PhosphorIconsDuotone.heart,
      Pilar.money => PhosphorIconsDuotone.wallet,
      Pilar.productivity => PhosphorIconsDuotone.listChecks,
      Pilar.family => PhosphorIconsDuotone.users,
      Pilar.ibadah => PhosphorIconsDuotone.mosque,
    };

PhosphorDuotoneIconData ikonButir(JenisButir j) => switch (j) {
      JenisButir.tagihan => PhosphorIconsDuotone.receipt,
      JenisButir.dokumen => PhosphorIconsDuotone.fileText,
      JenisButir.janji => PhosphorIconsDuotone.calendarBlank,
      JenisButir.tugas => PhosphorIconsDuotone.checkCircle,
      JenisButir.sholat => PhosphorIconsDuotone.mosque,
    };

/// Warna & ikon pilar gaya baru (panduan §6 Hari Ini).
PasanganWarna warnaPilarDuo(Pilar p) => switch (p) {
      Pilar.health => WarnaMenu.merah,
      Pilar.money => WarnaMenu.hijau,
      Pilar.productivity => WarnaMenu.oranye,
      Pilar.family => WarnaMenu.pink,
      Pilar.ibadah => WarnaMenu.ungu,
    };

PhosphorDuotoneIconData ikonPilarDuo(Pilar p) => switch (p) {
      Pilar.health => PhosphorIconsDuotone.heartbeat,
      Pilar.money => PhosphorIconsDuotone.wallet,
      Pilar.productivity => PhosphorIconsDuotone.checkCircle,
      Pilar.family => PhosphorIconsDuotone.usersThree,
      Pilar.ibadah => PhosphorIconsDuotone.mosque,
    };

PhosphorDuotoneIconData ikonButirDuo(JenisButir j) => switch (j) {
      JenisButir.tagihan => PhosphorIconsDuotone.receipt,
      JenisButir.dokumen => PhosphorIconsDuotone.identificationCard,
      JenisButir.janji => PhosphorIconsDuotone.calendarDots,
      JenisButir.tugas => PhosphorIconsDuotone.checkCircle,
      JenisButir.sholat => PhosphorIconsDuotone.mosque,
    };

/// Pasangan warna kotak ikon untuk satu tingkat (mendesak=merah, perhatian=oranye,
/// lainnya=biru) — panduan §1.
PasanganWarna pasanganTingkat(TingkatPrioritas t) => switch (t) {
      TingkatPrioritas.merah => WarnaMenu.merah,
      TingkatPrioritas.oranye => WarnaMenu.oranye,
      TingkatPrioritas.kuning => WarnaMenu.emas,
      TingkatPrioritas.hijau => WarnaMenu.hijau,
      TingkatPrioritas.netral => WarnaMenu.biru,
    };

PhosphorDuotoneIconData ikonPerhatianDuo(JenisPerhatian j) => switch (j) {
      JenisPerhatian.tagihanTerlambat => PhosphorIconsDuotone.receipt,
      JenisPerhatian.hambatanSistem => PhosphorIconsDuotone.warning,
      JenisPerhatian.tenggatDekat => PhosphorIconsDuotone.clock,
      JenisPerhatian.dokumenKedaluwarsa => PhosphorIconsDuotone.identificationCard,
      JenisPerhatian.garansiAset => PhosphorIconsDuotone.shieldCheck,
      JenisPerhatian.perawatanAset => PhosphorIconsDuotone.wrench,
    };
