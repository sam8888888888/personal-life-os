/// Komponen bersama untuk arah desain "Editorial Modern".
///
/// Kecil dan dipakai ulang: kartu bagian, judul bagian, kartu utama (sorotan),
/// dan bilah progres. Tujuannya supaya layar tidak lagi menyusun sendiri-sendiri
/// gaya kartu, jarak, dan warna — satu tempat, satu hasil.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphor_glyphs/phosphor_glyphs.dart';

import 'app_tema.dart';
import '../utils/bahasa.dart';

/// Warna yang punya ARTI, seragam di seluruh aplikasi.
///
/// [positif] = kemajuan/beres, [perhatian] = pilih-pilih sebelum lewat,
/// [urgensi] = sudah dekat/terlewat, [tenang] = belum ada data (bukan buruk).
class WarnaEditorial {
  const WarnaEditorial._({
    required this.positif,
    required this.perhatian,
    required this.urgensi,
    required this.tenang,
  });

  final Color positif;
  final Color perhatian;
  final Color urgensi;
  final Color tenang;

  static WarnaEditorial dari(BuildContext context) {
    final gelap = Theme.of(context).brightness == Brightness.dark;
    return WarnaEditorial._(
      positif: gelap ? AppTema.positifGelap : AppTema.positif,
      perhatian: gelap ? AppTema.perhatianGelap : AppTema.perhatian,
      urgensi: gelap ? AppTema.urgensiGelap : AppTema.urgensi,
      tenang: Theme.of(context).colorScheme.onSurfaceVariant,
    );
  }
}

/// Judul bagian: huruf kecil semua dengan jarak huruf, bisa diberi aksi di kanan.
class JudulSeksi extends StatelessWidget {
  const JudulSeksi(this.label, {super.key, this.aksi, this.padding});

  final String label;
  final Widget? aksi;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Padding(
      padding: padding ?? const EdgeInsets.fromLTRB(16, 22, 16, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Text(
              label.toUpperCase(),
              style: tema.textTheme.labelSmall,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          ?aksi,
        ],
      ),
    );
  }
}

/// Kartu isi biasa: latar permukaan, garis tipis, sudut 18.
class KartuEditorial extends StatelessWidget {
  const KartuEditorial({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.warna,
    this.kunci,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? warna;
  final Key? kunci;

  @override
  Widget build(BuildContext context) {
    final skema = Theme.of(context).colorScheme;
    return Container(
      key: kunci,
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: warna ?? skema.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: skema.outlineVariant),
      ),
      child: child,
    );
  }
}

/// Kartu sorotan (satu hal terpenting di layar): latar aksen lembut.
class KartuUtama extends StatelessWidget {
  const KartuUtama({
    super.key,
    required this.label,
    required this.judul,
    this.anak,
    this.kunci,
  });

  final String label;
  final String judul;
  final Widget? anak;
  final Key? kunci;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Container(
      key: kunci,
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 16),
      decoration: BoxDecoration(
        color: tema.colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: tema.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label.toUpperCase(), style: tema.textTheme.labelSmall?.copyWith(
            color: tema.colorScheme.onPrimaryContainer.withValues(alpha: 0.75),
          )),
          const SizedBox(height: 10),
          Text(judul, style: tema.textTheme.titleLarge?.copyWith(
            fontSize: 17,
            color: tema.colorScheme.onPrimaryContainer,
          )),
          if (anak != null) ...[const SizedBox(height: 10), anak!],
        ],
      ),
    );
  }
}

/// Bilah progres sederhana: [nilai] 0..1.
class BilahProgres extends StatelessWidget {
  const BilahProgres(this.nilai, {super.key, this.warna, this.tinggi = 8});

  final double nilai;
  final Color? warna;
  final double tinggi;

  @override
  Widget build(BuildContext context) {
    final skema = Theme.of(context).colorScheme;
    final bersih = nilai.isFinite ? nilai.clamp(0.0, 1.0) : 0.0;
    return ClipRRect(
      borderRadius: BorderRadius.circular(tinggi),
      child: LinearProgressIndicator(
        value: bersih,
        minHeight: tinggi,
        backgroundColor: skema.surfaceContainerHighest,
        valueColor: AlwaysStoppedAnimation<Color>(warna ?? skema.primary),
      ),
    );
  }
}

/// Baris "label — nilai" untuk ringkasan angka.
class BarisAngka extends StatelessWidget {
  const BarisAngka({
    super.key,
    required this.label,
    required this.nilai,
    this.warnaNilai,
    this.tebal = false,
  });

  final String label;
  final String nilai;
  final Color? warnaNilai;
  final bool tebal;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: tebal ? tema.textTheme.titleSmall : tema.textTheme.bodyMedium,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 10),
          Text(
            nilai,
            style: tema.textTheme.titleSmall?.copyWith(
              fontWeight: tebal ? FontWeight.w800 : FontWeight.w700,
              color: warnaNilai ?? tema.colorScheme.onSurface,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}


// ════════════════════════════════════════════════════════════════════
// Komponen desain baru (panduan 27 Des 2026, §3 & §4)
// ════════════════════════════════════════════════════════════════════

/// Ikon duotone Phosphor (lapisan kedua 0,32) — dipakai semua kotak ikon.
class IkonDuo extends StatelessWidget {
  const IkonDuo(
    this.ikon, {
    super.key,
    this.ukuran = 25,
    this.warna = Colors.white,
    this.opasitasKedua = 0.32,
  });

  final PhosphorDuotoneIconData ikon;
  final double ukuran;
  final Color warna;
  final double opasitasKedua;

  @override
  Widget build(BuildContext context) => PhosphorDuotoneIcon(
        ikon,
        size: ukuran,
        color: warna,
        secondaryColor: warna.withValues(alpha: opasitasKedua),
      );
}

/// Kotak ikon 44 (sudut 14) bergradasi 145° — [ukuran] 40 untuk baris Kerja.
class KotakIkon extends StatelessWidget {
  const KotakIkon({
    super.key,
    required this.ikon,
    required this.warna,
    this.ukuran = 44,
    this.ukuranIkon = 25,
  });

  final PhosphorDuotoneIconData ikon;
  final PasanganWarna warna;
  final double ukuran;
  final double ukuranIkon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: ukuran,
      height: ukuran,
      decoration: BoxDecoration(
        gradient: warna.gradien(),
        borderRadius: BorderRadius.circular(ukuran >= 44 ? 14 : 12),
      ),
      alignment: Alignment.center,
      child: IkonDuo(ikon, ukuran: ukuranIkon),
    );
  }
}

/// Kepala layar: gradasi berwarna (atau zamrud), sudut bawah 28, garis hias
/// emas, ikon besar samar di kanan, dan tombol kembali "‹ Lainnya".
class KepalaLayar extends StatelessWidget {
  const KepalaLayar({
    super.key,
    required this.judul,
    this.keterangan,
    this.warna,
    this.ikonSamar,
    this.tinggiMinimum = 176,
    this.ukuranJudul = 27,
    this.labelAtas,
    this.labelKembali,
    this.onKembali,
    this.anak,
    this.tombolKanan,
  });

  final String judul;
  final String? keterangan;

  /// Warna gradasi kategori; `null` = zamrud (kepala Hari Ini/Uang/Ibadah).
  final PasanganWarna? warna;

  /// Nama ikon besar samar di kanan (mis. `PhosphorIconsDuotone.houseLine`).
  final PhosphorDuotoneIconData? ikonSamar;
  final double tinggiMinimum;

  /// Ukuran judul Fraunces (27 = bawaan; 31/32 untuk sapaan & judul tab).
  final double ukuranJudul;

  /// Label kecil berhuruf jarang di atas judul (mis. "SAM LIFE OS").
  final String? labelAtas;

  /// Bila diisi, tampil tombol "‹ [labelKembali]" di atas judul.
  final String? labelKembali;
  final VoidCallback? onKembali;

  /// Isi tambahan di dalam kepala (mis. kartu ringkasan Hari Ini).
  final Widget? anak;

  /// Tombol bulat di kanan atas (mis. Ringkasan pagi di Hari Ini).
  final Widget? tombolKanan;

  @override
  Widget build(BuildContext context) {
    final PasanganWarna pasangan =
        warna ?? const PasanganWarna(AppTema.zamrud, AppTema.zamrud);
    final Gradient gradasi = warna == null
        ? const LinearGradient(
            colors: <Color>[AppTema.zamrud, AppTema.zamrud],
          )
        : pasangan.gradien(derajat: 135);
    // Kepala gelap/berwarna: ikon status bar dibuat terang (panduan §5).
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
      child: Container(
        constraints: BoxConstraints(minHeight: tinggiMinimum),
        decoration: BoxDecoration(gradient: gradasi),
        child: Stack(
          children: [
            if (ikonSamar != null)
              Positioned(
                right: -18,
                bottom: -18,
                child: IgnorePointer(
                  child: Icon(
                    ikonSamar!.primary,
                    size: 150,
                    color: Colors.white.withValues(alpha: 0.13),
                  ),
                ),
              ),
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 10, 22, 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (labelKembali != null)
                      _TombolKembali(label: labelKembali!, onTap: onKembali),
                    if (labelKembali != null) const SizedBox(height: 8),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (labelAtas != null) ...[
                                Text(
                                  labelAtas!,
                                  style: AppTema.isi(
                                    ukuran: 10.5,
                                    tebal: FontWeight.w700,
                                    warna: AppTema.emasDiZamrud,
                                  ).copyWith(letterSpacing: 1.6),
                                ),
                                const SizedBox(height: 4),
                              ],
                              Text(
                                judul,
                                style: AppTema.judul(
                                    ukuran: ukuranJudul, warna: Colors.white),
                              ),
                              if (keterangan != null) ...[
                                const SizedBox(height: 6),
                                Text(
                                  keterangan!,
                                  style: AppTema.isi(
                                    ukuran: 12.5,
                                    warna: Colors.white
                                        .withValues(alpha: 0.86),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        ?tombolKanan,
                      ],
                    ),
                    const SizedBox(height: 12),
                    // Garis hias emas muda (panduan §1: #F5D78E).
                    Container(
                      width: 46,
                      height: 3,
                      decoration: BoxDecoration(
                        color: AppTema.hiasKepala,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    if (anak != null) ...[const SizedBox(height: 14), anak!],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }
}

class _TombolKembali extends StatelessWidget {
  const _TombolKembali({required this.label, this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IkonDuo(PhosphorIconsDuotone.caretLeft,
                ukuran: 16, warna: Colors.white, opasitasKedua: 0.2),
            const SizedBox(width: 4),
            Text(
              label,
              style: AppTema.isi(
                  ukuran: 12.5,
                  tebal: FontWeight.w600,
                  warna: Colors.white.withValues(alpha: 0.92)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Baris menu: kotak ikon berwarna, judul, keterangan satu baris, chevron.
/// Tinggi minimum 68 (60 bila layar punya lebih dari 7 baris).
class BarisMenu extends StatelessWidget {
  const BarisMenu({
    super.key,
    required this.judul,
    required this.ikon,
    required this.warna,
    required this.onTap,
    this.keterangan,
    this.tinggiMinimum = 68,
    this.kunci,
    this.garisBawah = true,
    this.garisAtas = false,
    this.ukuranKotak = 44,
    this.latarKartu = true,
  });

  final String judul;
  final String? keterangan;
  final PhosphorDuotoneIconData ikon;
  final PasanganWarna warna;
  final VoidCallback? onTap;
  final double tinggiMinimum;
  final Key? kunci;
  final bool garisBawah;
  final bool garisAtas;
  final double ukuranKotak;
  final bool latarKartu;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final Widget isi = InkWell(
      key: kunci,
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        constraints: BoxConstraints(minHeight: tinggiMinimum),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Row(
          children: [
            KotakIkon(
              ikon: ikon,
              warna: warna,
              ukuran: ukuranKotak,
              ukuranIkon: ukuranKotak >= 44 ? 25 : 22,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    judul,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTema.isi(
                        ukuran: 14, tebal: FontWeight.w700, warna: AppTema.tinta),
                  ),
                  if (keterangan != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      keterangan!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTema.isi(
                          ukuran: 11.5,
                          warna: tema.colorScheme.onSurfaceVariant),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 6),
            IkonDuo(PhosphorIconsDuotone.caretRight,
                ukuran: 17,
                warna: tema.colorScheme.onSurfaceVariant,
                opasitasKedua: 0.25),
          ],
        ),
      ),
    );

    if (!latarKartu) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (garisAtas)
            Divider(height: 1, thickness: 1, color: tema.dividerColor),
          isi,
          if (garisBawah)
            Divider(
              height: 1,
              thickness: 1,
              color: tema.dividerColor,
              indent: 14,
              endIndent: 14,
            ),
        ],
      );
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: tema.colorScheme.outlineVariant),
      ),
      child: isi,
    );
  }
}

/// Kartu kategori di layar induk Lainnya: tinggi min 134, sudut 22, gradasi
/// 145°, ikon tembus pandang, judul, dan jumlah menu.
class KartuKategori extends StatelessWidget {
  const KartuKategori({
    super.key,
    required this.judul,
    required this.jumlah,
    required this.ikon,
    required this.warna,
    required this.onTap,
    this.kunci,
  });

  final String judul;
  final int jumlah;
  final PhosphorDuotoneIconData ikon;
  final PasanganWarna warna;
  final VoidCallback? onTap;
  final Key? kunci;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: kunci,
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Container(
          constraints: const BoxConstraints(minHeight: 134),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: warna.gradien(),
            borderRadius: BorderRadius.circular(22),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(14),
                ),
                alignment: Alignment.center,
                child: IkonDuo(ikon, ukuran: 24),
              ),
              const SizedBox(height: 14),
              Text(
                judul,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTema.judul(ukuran: 17, warna: Colors.white),
              ),
              const SizedBox(height: 3),
              Text(
                tr('{p1} menu', {'p1': jumlah.toString()}),
                style: AppTema.isi(
                  ukuran: 11.5,
                  warna: Colors.white.withValues(alpha: 0.88),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Kotak pintas (grid 2 kolom): kartu putih, kotak ikon berwarna, judul.
class KotakPintas extends StatelessWidget {
  const KotakPintas({
    super.key,
    required this.judul,
    required this.ikon,
    required this.warna,
    required this.onTap,
    this.kunci,
  });

  final String judul;
  final PhosphorDuotoneIconData ikon;
  final PasanganWarna warna;
  final VoidCallback? onTap;
  final Key? kunci;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: kunci,
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          constraints: const BoxConstraints(minHeight: 96),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: tema.colorScheme.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: tema.colorScheme.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              KotakIkon(ikon: ikon, warna: warna, ukuran: 40, ukuranIkon: 22),
              const SizedBox(height: 10),
              Text(
                judul,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTema.isi(
                    ukuran: 12.5, tebal: FontWeight.w700, warna: AppTema.tinta),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Judul bagian desain baru: Fraunces 18–20/600 + aksi opsional di kanan.
class JudulBagian extends StatelessWidget {
  const JudulBagian(this.label, {super.key, this.aksi, this.padding});

  final String label;
  final Widget? aksi;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding ?? const EdgeInsets.fromLTRB(18, 20, 18, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Text(
              label,
              style: AppTema.judul(ukuran: 19),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          ?aksi,
        ],
      ),
    );
  }
}
