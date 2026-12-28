/// Tema aplikasi Personal Life OS — arah desain baru (panduan 27 Des 2026).
///
/// Prinsip:
/// - Latar gading `#F7F3EA`, kartu putih bergaris `#E6DDC8`, kepala zamrud
///   `#0B3B2E` dengan aksen emas `#D9BE7C` — identitas "SAM LIFE OS".
/// - Warna menu (10 pasang terang→gelap) sebagai pembeda kategori, bukan
///   penanda status. Status tetap memakai warna semantik ([positif],
///   [perhatian], [urgensi]).
/// - Judul & angka besar memakai Fraunces; isi memakai Plus Jakarta Sans
///   (keduanya dibundel di `assets/fonts/`, lisensi OFL).
/// - Mode gelap BELUM didesain (panduan §0.6): [gelap] dibiarkan apa adanya.
///
/// Kelas & nama method tetap (`AppTema.terang()` / `AppTema.gelap()`) supaya
/// seluruh aplikasi ikut berubah tanpa menyentuh pemanggilnya.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Pasangan warna menu: [terang] → [gelap] sebagai arah gradasi.
class PasanganWarna {
  const PasanganWarna(this.terang, this.gelap);

  final Color terang;
  final Color gelap;

  /// Gradasi 145° (kotak ikon & kartu) atau 135° (kepala layar).
  LinearGradient gradien({double derajat = 145}) => gradienSudut(
        derajat: derajat,
        warna: <Color>[terang, gelap],
      );
}

/// Gradasi lurus dengan sudut [derajat] (0° = ke atas, 90° = ke kanan).
LinearGradient gradienSudut({
  required double derajat,
  required List<Color> warna,
}) {
  final double rad = derajat * math.pi / 180;
  double dx = math.sin(rad);
  double dy = -math.cos(rad);
  final double maks = math.max(dx.abs(), dy.abs());
  if (maks > 0) {
    dx /= maks;
    dy /= maks;
  }
  return LinearGradient(
    begin: Alignment(-dx, -dy),
    end: Alignment(dx, dy),
    colors: warna,
  );
}

/// Sepuluh warna menu (panduan §1, tabel "Warna menu").
class WarnaMenu {
  const WarnaMenu._();

  static const PasanganWarna ungu =
      PasanganWarna(Color(0xFF8B4CF0), Color(0xFF5B21B6));
  static const PasanganWarna oranye =
      PasanganWarna(Color(0xFFEA620F), Color(0xFFB83E0C));
  static const PasanganWarna pink =
      PasanganWarna(Color(0xFFDB2777), Color(0xFF9D174D));
  static const PasanganWarna biru =
      PasanganWarna(Color(0xFF2F6FE4), Color(0xFF1E40AF));
  static const PasanganWarna hijau =
      PasanganWarna(Color(0xFF0C8F66), Color(0xFF065F46));
  static const PasanganWarna teal =
      PasanganWarna(Color(0xFF0E8C86), Color(0xFF115E63));
  static const PasanganWarna merah =
      PasanganWarna(Color(0xFFE11D48), Color(0xFF9F1239));
  static const PasanganWarna emas =
      PasanganWarna(Color(0xFFC27A06), Color(0xFF8A4B08));
  static const PasanganWarna nila =
      PasanganWarna(Color(0xFF5B5BE6), Color(0xFF3730A3));
  static const PasanganWarna grafit =
      PasanganWarna(Color(0xFF475569), Color(0xFF1E293B));

  /// Cari pasangan dari namanya (mis. `'ungu'`) — dipakai satu sumber data menu.
  static PasanganWarna dariNama(String nama) {
    switch (nama) {
      case 'ungu':
        return ungu;
      case 'oranye':
        return oranye;
      case 'pink':
        return pink;
      case 'biru':
        return biru;
      case 'hijau':
        return hijau;
      case 'teal':
        return teal;
      case 'merah':
        return merah;
      case 'emas':
        return emas;
      case 'nila':
        return nila;
      case 'grafit':
      default:
        return grafit;
    }
  }
}

class AppTema {
  /// Warna benih — zamrud (identitas aplikasi).
  static const seed = Color(0xFF0B3B2E);

  // ---- Token tema terang (panduan desain §1) -----------------------------
  static const kertas = Color(0xFFF7F3EA); // latar halaman (gading)
  static const permukaan = Color(0xFFFFFFFF); // kartu
  static const permukaanLembut = Color(0xFFF1EBDE); // kartu sekunder / kolom isi
  static const tinta = Color(0xFF14211C); // teks utama
  static const tintaRedup = Color(0xFF56635C); // teks pendukung
  static const garis = Color(0xFFE6DDC8); // garis kartu
  static const garisDalamKartu = Color(0xFFEFE8D8); // pemisah dalam kartu
  static const sageTerang = Color(0xFFE4EDE6); // latar kartu utama terang

  static const zamrud = Color(0xFF0B3B2E); // kepala utama, tombol utama
  static const zamrudKartu = Color(0xFF104636); // kartu di dalam kepala
  static const zamrudGaris = Color(0xFF6F7F55); // garis kartu di dalam kepala
  static const emasDiZamrud = Color(0xFFD9BE7C); // emas di atas zamrud
  static const emasTeks = Color(0xFF7A5F22); // emas untuk teks di latar terang
  static const emasGarisMenu = Color(0xFFB8943F); // garis emas menu bawah
  static const hiasKepala = Color(0xFFF5D78E); // garis hias di kepala berwarna

  // ---- Token tema gelap (BELUM didesain — dibiarkan apa adanya) ----------
  static const kertasGelap = Color(0xFF141815);
  static const permukaanGelap = Color(0xFF1C211D);
  static const permukaanLembutGelap = Color(0xFF232923);
  static const tintaGelap = Color(0xFFF1F2EC);
  static const tintaRedupGelap = Color(0xFFA6B0A8);
  static const garisGelap = Color(0xFF333B35);
  static const sageGelap = Color(0xFFA9C9B1);

  // ---- Warna semantik (arti tetap, bukan sekadar hiasan) -----------------
  static const positif = Color(0xFF0B7A55);
  static const perhatian = Color(0xFFB4620A);
  static const urgensi = Color(0xFFC0392F);
  static const positifGelap = Color(0xFFAFD3B8);
  static const perhatianGelap = Color(0xFFE0BC86);
  static const urgensiGelap = Color(0xFFE0938C);

  /// Nama keluarga huruf (didaftarkan di `pubspec.yaml`).
  static const hurufJudul = 'Fraunces';
  static const hurufIsi = 'PlusJakartaSans';

  /// Angka rata (lining figures) untuk semua angka besar.
  static const angka = <FontFeature>[FontFeature.liningFigures()];

  /// Gaya judul Fraunces siap pakai.
  static TextStyle judul({
    double ukuran = 27,
    FontWeight tebal = FontWeight.w600,
    Color? warna,
    double tinggi = 1.12,
  }) =>
      TextStyle(
        fontFamily: hurufJudul,
        fontSize: ukuran,
        fontWeight: tebal,
        height: tinggi,
        letterSpacing: -0.4,
        color: warna ?? tinta,
        fontFeatures: angka,
      );

  /// Gaya isian/nilai (dropdown, kolom pilihan) — tetap Plus Jakarta Sans
  /// supaya nilai pilihan tidak ikut jadi serif seperti judul bagian.
  static const TextStyle gayaIsiIsian = TextStyle(
    fontFamily: hurufIsi,
    fontSize: 14.5,
    fontWeight: FontWeight.w500,
    color: tinta,
  );

  /// Gaya isi Plus Jakarta Sans siap pakai.
  static TextStyle isi({
    double ukuran = 14,
    FontWeight tebal = FontWeight.w500,
    Color? warna,
    double tinggi = 1.4,
  }) =>
      TextStyle(
        fontFamily: hurufIsi,
        fontSize: ukuran,
        fontWeight: tebal,
        height: tinggi,
        color: warna ?? tinta,
      );

  static ColorScheme _skemaTerang() {
    final dasar = ColorScheme.fromSeed(seedColor: seed);
    return dasar.copyWith(
      primary: zamrud,
      onPrimary: Colors.white,
      primaryContainer: sageTerang,
      onPrimaryContainer: const Color(0xFF0B3B2E),
      secondary: emasTeks,
      onSecondary: Colors.white,
      secondaryContainer: const Color(0xFFF1E4C2),
      onSecondaryContainer: const Color(0xFF4A3A10),
      error: urgensi,
      onError: Colors.white,
      surface: permukaan,
      onSurface: tinta,
      onSurfaceVariant: tintaRedup,
      surfaceContainerLowest: Colors.white,
      surfaceContainerLow: permukaanLembut,
      surfaceContainer: permukaanLembut,
      surfaceContainerHigh: const Color(0xFFEAE3D3),
      surfaceContainerHighest: const Color(0xFFE6DECB),
      outline: const Color(0xFF9AA097),
      outlineVariant: garis,
      inverseSurface: tinta,
      onInverseSurface: permukaan,
    );
  }

  static ColorScheme _skemaGelap() {
    final dasar = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: Brightness.dark,
    );
    return dasar.copyWith(
      primary: sageGelap,
      onPrimary: const Color(0xFF15251B),
      primaryContainer: const Color(0xFF2A3A2E),
      onPrimaryContainer: const Color(0xFFD8EBDC),
      secondary: const Color(0xFFB7C4B9),
      onSecondary: const Color(0xFF1B241D),
      secondaryContainer: const Color(0xFF2A322B),
      onSecondaryContainer: const Color(0xFFDCE5DC),
      error: urgensiGelap,
      onError: const Color(0xFF33110D),
      surface: permukaanGelap,
      onSurface: tintaGelap,
      onSurfaceVariant: tintaRedupGelap,
      surfaceContainerLowest: const Color(0xFF111512),
      surfaceContainerLow: permukaanLembutGelap,
      surfaceContainer: permukaanLembutGelap,
      surfaceContainerHigh: const Color(0xFF2A3129),
      surfaceContainerHighest: const Color(0xFF303830),
      outline: const Color(0xFF6E7A70),
      outlineVariant: garisGelap,
      inverseSurface: tintaGelap,
      onInverseSurface: kertasGelap,
    );
  }

  /// Skala huruf: judul Fraunces, isi Plus Jakarta Sans (panduan §2).
  static TextTheme _teks(TextTheme dasar, Color tinta, Color redup) {
    TextStyle? judulW(TextStyle? b, double ukuran, FontWeight tebal) =>
        b?.copyWith(
          fontFamily: hurufJudul,
          fontSize: ukuran,
          fontWeight: tebal,
          letterSpacing: -0.4,
          color: tinta,
          fontFeatures: angka,
        );
    TextStyle? isiW(TextStyle? b, double ukuran, FontWeight tebal,
            {double tinggi = 1.45, Color? warna}) =>
        b?.copyWith(
          fontFamily: hurufIsi,
          fontSize: ukuran,
          fontWeight: tebal,
          height: tinggi,
          color: warna ?? tinta,
        );

    return dasar.copyWith(
      // Angka besar: jam sholat, "perlu perhatian", total belum dibayar.
      displayLarge: judulW(dasar.displayLarge, 53, FontWeight.w600),
      displayMedium: judulW(dasar.displayMedium, 45, FontWeight.w600),
      displaySmall: judulW(dasar.displaySmall, 39, FontWeight.w600),
      headlineLarge: judulW(dasar.headlineLarge, 32, FontWeight.w600),
      headlineMedium: judulW(dasar.headlineMedium, 27, FontWeight.w600),
      headlineSmall: judulW(dasar.headlineSmall, 22, FontWeight.w600),
      titleLarge: judulW(dasar.titleLarge, 18, FontWeight.w600),
      // Judul bagian: serif Fraunces. Nilai dropdown/isian diberi
      // AppTema.gayaIsiIsian supaya tetap Plus Jakarta Sans.
      titleMedium: judulW(dasar.titleMedium, 17, FontWeight.w600),
      titleSmall: judulW(dasar.titleSmall, 15, FontWeight.w600),
      bodyLarge: isiW(dasar.bodyLarge, 15, FontWeight.w500, tinggi: 1.48),
      bodyMedium: isiW(dasar.bodyMedium, 13.5, FontWeight.w500, tinggi: 1.45),
      bodySmall: isiW(dasar.bodySmall, 12, FontWeight.w500,
          tinggi: 1.4, warna: redup),
      labelLarge: isiW(dasar.labelLarge, 13, FontWeight.w700, tinggi: 1.2),
      labelMedium: isiW(dasar.labelMedium, 11.5, FontWeight.w600,
          tinggi: 1.3, warna: redup),
      labelSmall: isiW(dasar.labelSmall, 11, FontWeight.w700,
          tinggi: 1.3, warna: redup),
    );
  }

  static ThemeData terang() => _tema(
        skema: _skemaTerang(),
        latar: kertas,
        tinta: tinta,
        redup: tintaRedup,
      );

  static ThemeData gelap() => _tema(
        skema: _skemaGelap(),
        latar: kertasGelap,
        tinta: tintaGelap,
        redup: tintaRedupGelap,
      );

  static ThemeData _tema({
    required ColorScheme skema,
    required Color latar,
    required Color tinta,
    required Color redup,
  }) {
    final dasar =
        ThemeData(colorScheme: skema, useMaterial3: true, fontFamily: hurufIsi);
    final radiusKartu = BorderRadius.circular(20);
    const radiusKendali = BorderRadius.all(Radius.circular(14));
    final gelap = skema.brightness == Brightness.dark;

    return dasar.copyWith(
      scaffoldBackgroundColor: latar,
      canvasColor: latar,
      textTheme: _teks(dasar.textTheme, tinta, redup),
      appBarTheme: AppBarTheme(
        backgroundColor: latar,
        foregroundColor: tinta,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: judul(ukuran: 22, warna: tinta),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: skema.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: radiusKartu,
          side: BorderSide(color: skema.outlineVariant),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: gelap ? skema.outlineVariant : garisDalamKartu,
        thickness: 1,
        space: 20,
      ),
      inputDecorationTheme: InputDecorationTheme(
        isDense: true,
        filled: true,
        // Kolom putih di atas latar gading, garis krem, fokus emas (panduan §1).
        fillColor: skema.surface,
        labelStyle: TextStyle(fontSize: 13, color: redup, fontFamily: hurufIsi),
        border: const OutlineInputBorder(
          borderRadius: radiusKendali,
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: radiusKendali,
          borderSide: BorderSide(color: skema.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: radiusKendali,
          borderSide: BorderSide(
              color: gelap ? skema.primary : emasTeks, width: 1.6),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          // ponytail: lebar minimum 0, TINGGI saja yang dipatok. `Size.fromHeight`
          // berarti lebar tak terhingga dan membuat tombol di dalam Row meledak.
          minimumSize: const Size(0, 48),
          backgroundColor: skema.primary,
          foregroundColor: skema.onPrimary,
          shape: const RoundedRectangleBorder(borderRadius: radiusKendali),
          textStyle: const TextStyle(
              fontSize: 14, fontWeight: FontWeight.w700, fontFamily: hurufIsi),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 48),
          shape: const RoundedRectangleBorder(borderRadius: radiusKendali),
          side: BorderSide(color: skema.outlineVariant),
          textStyle: const TextStyle(
              fontSize: 14, fontWeight: FontWeight.w700, fontFamily: hurufIsi),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          shape: const RoundedRectangleBorder(borderRadius: radiusKendali),
          textStyle: const TextStyle(
              fontSize: 13.5, fontWeight: FontWeight.w700, fontFamily: hurufIsi),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: skema.surface,
        side: BorderSide(color: skema.outlineVariant),
        shape: const RoundedRectangleBorder(borderRadius: radiusKendali),
        labelStyle: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: tinta,
            fontFamily: hurufIsi),
        secondaryLabelStyle: TextStyle(color: skema.onSurfaceVariant),
      ),
      listTileTheme: ListTileThemeData(
        minVerticalPadding: 6,
        iconColor: skema.onSurfaceVariant,
        titleTextStyle: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: tinta,
            fontFamily: hurufIsi),
        subtitleTextStyle: TextStyle(
            fontSize: 12, color: redup, fontFamily: hurufIsi),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 68,
        elevation: 0,
        backgroundColor: gelap ? skema.surface : Colors.white,
        surfaceTintColor: Colors.transparent,
        indicatorColor: Colors.transparent,
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(
            size: 22,
            color: s.contains(WidgetState.selected)
                ? (gelap ? skema.primary : tinta)
                : skema.onSurfaceVariant,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => TextStyle(
            fontFamily: hurufIsi,
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: s.contains(WidgetState.selected)
                ? (gelap ? skema.primary : tinta)
                : skema.onSurfaceVariant,
          ),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: gelap ? skema.primary : zamrud,
        foregroundColor: Colors.white,
        elevation: 2,
        extendedTextStyle: const TextStyle(
            fontSize: 14, fontWeight: FontWeight.w700, fontFamily: hurufIsi),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(18)),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: skema.primary,
        linearTrackColor: skema.surfaceContainerHighest,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: skema.inverseSurface,
        contentTextStyle: TextStyle(color: skema.onInverseSurface, fontSize: 13),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(14)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: skema.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(20)),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: skema.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: skema.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(14)),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          textStyle: const WidgetStatePropertyAll(
            TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
          ),
          shape: const WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: radiusKendali),
          ),
          side: WidgetStatePropertyAll(BorderSide(color: skema.outlineVariant)),
        ),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: skema.primary,
        unselectedLabelColor: skema.onSurfaceVariant,
        indicatorColor: skema.primary,
        dividerColor: skema.outlineVariant,
        labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        unselectedLabelStyle:
            const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
      ),
    );
  }
}
