/// Kartu Pilar Harian (FR-61).
///
/// Aturan III-11: kartu kosong WAJIB menulis "Belum ada data" — bukan "0",
/// bukan angka contoh. Kartu Ibadah tidak pernah berwarna merah.
///
/// Gaya: desain baru (panduan 27 Des 2026 §1 & §6) — garis & kotak ikon tetap
/// per pilar, tingkat ditunjukkan oleh warna teks keterangan.
library;

import 'package:flutter/material.dart';

import '../../core/hari_ini/model_hari_ini.dart';
import '../../core/theme/app_tema.dart';
import '../../core/theme/editorial.dart';
import 'warna_tingkat.dart';

class KartuPilar extends StatelessWidget {
  const KartuPilar({super.key, required this.nilai, this.onTap});

  final NilaiPilar nilai;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final PasanganWarna wp = warnaPilarDuo(nilai.pilar);
    final Color warnaStatus = nilai.pilar == Pilar.ibadah &&
            nilai.tingkat == TingkatPrioritas.merah
        ? WarnaMenu.ungu.gelap
        : warnaTingkat(nilai.tingkat, tema);

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: wp.gelap.withValues(alpha: 0.30)),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Row(
                children: <Widget>[
                  KotakIkon(
                    ikon: ikonPilarDuo(nilai.pilar),
                    warna: wp,
                    ukuran: 36,
                    ukuranIkon: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      nilai.pilar.label,
                      style: AppTema.judul(ukuran: 14, warna: AppTema.tinta),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                nilai.angka,
                style: AppTema.isi(
                  ukuran: 13.5,
                  tebal: FontWeight.w600,
                  warna: nilai.belumAdaData ? AppTema.tintaRedup : AppTema.tinta,
                ),
                maxLines: 3,
              ),
              if (nilai.keterangan.isNotEmpty) ...<Widget>[
                const SizedBox(height: 4),
                Text(
                  nilai.keterangan,
                  style: AppTema.isi(ukuran: 11.5, warna: warnaStatus),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
