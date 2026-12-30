/// Tab Lainnya — layar INDUK berisi 8 kartu kategori (panduan desain
/// 27 Des 2026 §7). Sebelumnya satu daftar panjang 8 kelompok.
///
/// Satu sumber data: [kategoriLainnya] di `lainnya_data.dart`. Layar kategori
/// memakai widget yang sama untuk semua kategori (bukan 8 layar salinan).
///
/// Catatan perawatan: semua `Key('buka_...')` dan rute lama DIPERTAHANKAN.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_glyphs/phosphor_glyphs.dart';

import '../../core/peta_fitur/data_peta_fitur.dart';
import '../../core/providers/akun_providers.dart';
import '../../core/theme/app_tema.dart';
import '../../core/utils/bahasa.dart';
import '../../core/theme/editorial.dart';
import '../../core/versi.dart';
import 'lainnya_data.dart';

class LainnyaScreen extends ConsumerWidget {
  const LainnyaScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tema = Theme.of(context);
    final Widget kepala = Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            tr('SAM LIFE OS'),
            style: AppTema.isi(
              ukuran: 11,
              tebal: FontWeight.w700,
              warna: AppTema.emasTeks,
            ).copyWith(letterSpacing: 1.8),
          ),
          const SizedBox(height: 4),
          Text(tr('Lainnya'), style: AppTema.judul(ukuran: 32)),
        ],
      ),
    );

    final Widget cari = Padding(
      padding: const EdgeInsets.fromLTRB(0, 14, 0, 16),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: () => context.push('/cari'),
          child: Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: tema.colorScheme.outlineVariant),
            ),
            child: Row(
              children: <Widget>[
                IkonDuo(PhosphorIconsDuotone.magnifyingGlass,
                    ukuran: 18, warna: AppTema.tintaRedup, opasitasKedua: 0.25),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    tr('Cari catatan dan data'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTema.isi(ukuran: 13, warna: AppTema.tintaRedup),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    // 2 kolom; tiap baris disamakan tingginya supaya kartu tidak terpotong.
    final List<Widget> kisi = <Widget>[];
    for (var i = 0; i < kategoriLainnya.length; i += 2) {
      final kiri = kategoriLainnya[i];
      final kanan = i + 1 < kategoriLainnya.length ? kategoriLainnya[i + 1] : null;
      kisi.add(Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(child: _kartu(context, kiri)),
              const SizedBox(width: 12),
              Expanded(
                child: kanan == null
                    ? const SizedBox.shrink()
                    : _kartu(context, kanan),
              ),
            ],
          ),
        ),
      ));
    }

    return Scaffold(
      body: Scrollbar(
        thumbVisibility: true,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 112),
          children: <Widget>[
            kepala,
            cari,
            ...kisi,
          ],
        ),
      ),
    );
  }

  Widget _kartu(BuildContext context, KategoriLainnya k) => KartuKategori(
        kunci: Key('kategori_${k.nama}'),
        judul: k.judul,
        jumlah: k.butir.length,
        ikon: k.ikon,
        warna: k.warna,
        onTap: () => context.go('/lainnya/${k.nama}'),
      );
}

/// Layar satu kategori: kepala berwarna + satu kartu putih berisi baris menu.
class LainnyaKategoriScreen extends ConsumerWidget {
  const LainnyaKategoriScreen({super.key, required this.nama});

  final String nama;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tema = Theme.of(context);
    final KategoriLainnya? k = kategoriLainnyaDari(nama);
    if (k == null) {
      return Scaffold(
        appBar: AppBar(title: Text(tr('Lainnya'))),
        body: Center(child: Text(tr('Kategori tidak ditemukan'))),
      );
    }

    final List<Widget> baris = <Widget>[];
    for (var i = 0; i < k.butir.length; i++) {
      baris.add(_baris(
        context,
        ref,
        k.butir[i],
        garisBawah: i < k.butir.length - 1,
        tinggiMinimum: k.butir.length > 7 ? 60 : 68,
      ));
    }

    return Scaffold(
      body: Scrollbar(
        thumbVisibility: true,
        child: ListView(
          padding: EdgeInsets.zero,
          children: <Widget>[
            KepalaLayar(
              judul: k.judul,
              keterangan: k.kalimat,
              warna: k.warna,
              ikonSamar: k.ikon,
              labelKembali: 'Lainnya',
              onKembali: () => context.go('/lainnya'),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 12),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: tema.colorScheme.outlineVariant),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(children: baris),
              ),
            ),
            if (k.nama == 'aplikasi')
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 0),
                child: Text(
                  tr('SAM Life OS · versi {p1} (build {p2})', {'p1': versiAplikasi.toString(), 'p2': nomorBuild.toString()}),
                  textAlign: TextAlign.center,
                  style: tema.textTheme.bodySmall
                      ?.copyWith(color: tema.colorScheme.outline),
                ),
              ),
            const SizedBox(height: 112),
          ],
        ),
      ),
    );
  }

  Widget _baris(
    BuildContext context,
    WidgetRef ref,
    ButirLainnya b, {
    required bool garisBawah,
    required double tinggiMinimum,
  }) {
    String? keterangan = b.keterangan;
    if (b.kunci == 'buka_akun') {
      final sesi = ref.watch(sesiAkunProvider).value;
      keterangan = sesi == null
          ? 'Belum masuk — masuk supaya semua HP isinya sama'
          : 'Masuk sebagai ${sesi.nama}';
    } else if (b.kunci == 'buka_peta_fitur') {
      keterangan = '${ringkasanPetaFitur()[StatusFitur.selesai]} dari '
          '${petaFitur.length} butir sudah selesai';
    }
    return BarisMenu(
      kunci: Key(b.kunci),
      judul: b.judul,
      keterangan: keterangan,
      ikon: b.ikon,
      warna: b.warna,
      garisBawah: garisBawah,
      tinggiMinimum: tinggiMinimum,
      latarKartu: false,
      onTap: () => context.push(b.rute),
    );
  }
}
