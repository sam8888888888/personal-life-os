/// Dasbor Ringkasan (UC-5): total tagihan bulan ini, "uang tersisa",
/// dan tagihan terdekat. Halaman pertama yang dilihat pengguna.
library;

import '../../core/utils/waktu.dart';
import 'package:flutter/material.dart';
import 'package:phosphor_glyphs/phosphor_glyphs.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/app_providers.dart';
import '../../core/utils/tanggal_utils.dart';
import '../../core/utils/uang_utils.dart';
import '../../core/theme/editorial.dart';
import '../../widgets/kartu_tagihan.dart';
import '../../core/theme/app_tema.dart';
import '../../core/utils/bahasa.dart';

class RingkasanScreen extends ConsumerWidget {
  const RingkasanScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final aktif = ref.watch(tagihanAktifProvider);
    // PB-08: angka bulan ini memakai riwayat pembayaran + tagihan belum lunas,
    // sehingga pembayaran yang sudah dilakukan tidak hilang setelah rollover.
    final ringkas = ref.watch(ringkasanBulanProvider);
    final pemasukan = ref.watch(pemasukanBulanIniProvider);
    final skema = Theme.of(context).colorScheme;

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(tagihanAktifProvider),
      child: aktif.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(tr('Gagal memuat data: {p1}', {'p1': e.toString()}))),
        data: (daftar) {
          final sekarang = waktuSekarang();
          final dataBulan = ringkas.value;
          final totalBulanIni = dataBulan?.totalSen ?? 0;
          final totalBelumBayar = dataBulan?.belumSen ?? 0;
          final jumlahBelum = dataBulan?.jumlahBelum ?? 0;
          final jumlahBaris = dataBulan?.baris.length ?? 0;
          final masuk = pemasukan.value ?? 0;
          final sisa = masuk - totalBelumBayar;
          final terdekat = daftar
              .where((t) => !t.lunas && selisihHari(sekarang, t.jatuhTempo) <= 30)
              .toList()
            ..sort((a, b) => a.jatuhTempo.compareTo(b.jatuhTempo));

          return ListView(
            // ponytail: sisa 96 di bawah supaya kartu terakhir tidak tertutup
            // tombol tambah (FAB) — sama seperti layar Hari Ini & Kesehatan.
            padding: const EdgeInsets.only(bottom: 96),
            children: [
              _kartuUangTersisa(context, skema, masuk, totalBelumBayar, sisa),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(tr('Ringkasan bulan {p1}', {'p1': (fmtBulanId(sekarang)).toString()}),
                          overflow: TextOverflow.ellipsis,
                          style: AppTema.judul(ukuran: 18)),
                    ),
                    const SizedBox(width: 8),
                    Text(tr('{p1} tagihan', {'p1': jumlahBaris.toString()}),
                        style: TextStyle(color: skema.onSurfaceVariant)),
                  ],
                ),
              ),
              _barisInfo(context, 'Total tagihan bulan ini', fmtRpDariSen(totalBulanIni)),
              _barisInfo(context, 'Sudah dibayar',
                  fmtRpDariSen(dataBulan?.dibayarSen ?? 0),
                  warna: WarnaEditorial.dari(context).positif),
              if ((dataBulan?.dibayarSen ?? 0) > 0)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
                  child: Text(
                    tr('Termasuk pembayaran yang sudah dicatat pada periode ini.'),
                    style: TextStyle(
                        fontSize: 12, color: skema.onSurfaceVariant),
                  ),
                ),
              _barisInfo(context, 'Belum dibayar ($jumlahBelum tagihan)',
                  fmtRpDariSen(totalBelumBayar),
                  warna: WarnaEditorial.dari(context).urgensi),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(tr('Terdekat 30 hari'),
                          overflow: TextOverflow.ellipsis,
                          style: AppTema.judul(ukuran: 18)),
                    ),
                    TextButton(
                      onPressed: () => context.go('/tagihan'),
                      child: Text(tr('Lihat semua')),
                    ),
                  ],
                ),
              ),
              if (terdekat.isEmpty)
                _kosong(context, ref, daftar.isEmpty)
              else
                ...terdekat.map((t) => KartuTagihan(
                      tagihan: t,
                      onTap: () => context.push('/ubah/${t.id}'),
                      onTandaiLunas: () => _lunas(context, ref, t.id, t.jatuhTempo),
                    )),
            ],
          );
        },
      ),
    );
  }

  Widget _kartuUangTersisa(BuildContext c, ColorScheme skema, int masuk,
      int belumBayar, int sisa) {
    final positif = sisa >= 0;
    final tema = Theme.of(c);
    final diDepan = positif ? skema.onPrimaryContainer : skema.onErrorContainer;
    final warnaBar = positif ? skema.primary : skema.error;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: positif ? AppTema.zamrud : const Color(0xFF9F1239),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(positif ? 'Uang tersisa bulan ini' : 'Uang bulan ini kurang',
              style: AppTema.isi(
                ukuran: 10.5,
                tebal: FontWeight.w700,
                warna: AppTema.emasDiZamrud,
              ).copyWith(letterSpacing: 1.2)),
          const SizedBox(height: 8),
          Text(
            fmtRp(sisa / 100),
            style: AppTema.judul(ukuran: 39, warna: Colors.white),
          ),
          const SizedBox(height: 10),
          Text(
            masuk == 0
                ? 'Isi pemasukan bulan ini di menu Pengaturan agar hitungannya akurat.'
                : 'Pemasukan ${fmtRpDariSen(masuk)} − tagihan belum dibayar ${fmtRpDariSen(belumBayar)}',
            style: tema.textTheme.bodySmall?.copyWith(
              color: diDepan.withValues(alpha: 0.82),
            ),
          ),
          if (masuk > 0) ...[
            const SizedBox(height: 14),
            BilahProgres(belumBayar / masuk, warna: warnaBar, tinggi: 6),
            const SizedBox(height: 7),
            Text(
              tr('{p1}% pemasukan bulan ini masih tersambung ke tagihan yang belum dibayar', {'p1': (((belumBayar / masuk) * 100).round()).toString()}),
              style: tema.textTheme.bodySmall?.copyWith(
                color: diDepan.withValues(alpha: 0.82),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _barisInfo(BuildContext c, String label, String nilai, {Color? warna}) =>
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
        child: Row(
          children: [
            Expanded(
              child: Text(label,
                  style:
                      TextStyle(color: Theme.of(c).colorScheme.onSurfaceVariant)),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(nilai,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: AppTema.judul(ukuran: 16, warna: warna ?? AppTema.tinta)),
            ),
          ],
        ),
      );

  Widget _kosong(BuildContext context, WidgetRef ref, bool belumAdaApaPun) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            PhosphorDuotoneIcon(PhosphorIconsDuotone.receipt, size: 48, color: Theme.of(context).colorScheme.outline),
            const SizedBox(height: 8),
            Text(tr('Belum ada tagihan tercatat.')),
            const SizedBox(height: 4),
            Text(
              tr('Tambah tagihan pertama Anda dalam 30 detik (UC-1).'),
              textAlign: TextAlign.center,
              style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () => context.push('/tambah'),
              icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.plus),
              label: Text(tr('Tambah tagihan')),
            ),
            if (belumAdaApaPun) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () async {
                  final n = await ref.read(pengaturanRepoProvider).isiContohData();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(tr('{p1} tagihan contoh ditambahkan', {'p1': n.toString()}))));
                  }
                },
                icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.playlist),
                label: Text(tr('Isi dari template (contoh)')),
              ),
            ],
          ],
        ),
      );

  Future<void> _lunas(BuildContext context, WidgetRef ref, int id,
      DateTime periode) async {
    // PB-06: kirim periode yang SEDANG dilihat pengguna, supaya dua ketukan
    // beruntun tidak menggeser periode dua kali.
    await ref
        .read(tagihanRepoProvider)
        .tandaiLunas(id, periodeYangDibayar: periode);
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(tr('Ditandai sudah dibayar'))));
    }
  }
}
