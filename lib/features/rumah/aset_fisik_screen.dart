/// FR-124 — Daftar Aset (rumah, kendaraan, perangkat, furnitur, elektronik).
///
/// Satu layar berisi: total nilai aset fisik, daftar aset beserta status
/// garansi & perkiraan umur pakai, dan pintu ke perawatan tiap aset.
///
/// Nada teks mengikuti PRD §III-11: menyebut angka & keadaan, tanpa menilai.
library;

import 'package:flutter/material.dart';
import 'package:phosphor_glyphs/phosphor_glyphs.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/rumah/aset_fisik.dart';
import '../../core/utils/uang_utils.dart';
import '../../data/database/database.dart';
import 'rumah_providers.dart';
import '../../core/utils/waktu.dart';
import '../../core/utils/bahasa.dart';

class RumahAsetScreen extends ConsumerStatefulWidget {
  const RumahAsetScreen({super.key});

  @override
  ConsumerState<RumahAsetScreen> createState() => _RumahAsetScreenState();
}

class _RumahAsetScreenState extends ConsumerState<RumahAsetScreen> {
  late Future<List<AsetData>> _future;
  bool _sertakanArsip = false;

  @override
  void initState() {
    super.initState();
    _future = _muat();
  }

  Future<List<AsetData>> _muat() => ref
      .read(repoRumahProvider)
      .ambilAsetFisik(sertakanArsip: _sertakanArsip);

  void _muatUlang() => setState(() => _future = _muat());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('Aset & Rumah')),
        actions: [
          IconButton(
            key: const Key('aset_saklar_arsip'),
            tooltip: _sertakanArsip ? 'Sembunyikan arsip' : 'Tampilkan arsip',
            onPressed: () {
              setState(() {
                _sertakanArsip = !_sertakanArsip;
                _future = _muat();
              });
            },
            icon: PhosphorDuotoneIcon(_sertakanArsip ? PhosphorIconsDuotone.eye : PhosphorIconsDuotone.eyeClosed),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('aset_tambah'),
        onPressed: () async {
          final tersimpan = await context.push<bool>('/rumah/aset/form');
          if (tersimpan == true) _muatUlang();
        },
        icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.plus),
        label: Text(tr('Tambah aset')),
      ),
      body: FutureBuilder<List<AsetData>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(tr('Daftar aset belum bisa dibuka: {p1}', {'p1': snap.error.toString()})),
              ),
            );
          }
          final daftar = snap.data ?? const <AsetData>[];
          final total = daftar.fold<int>(0, (a, b) => a + (b.hargaBeliSen ?? 0));
          final sekarang = waktuSekarang();
          return ListView(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
            children: [
              Card(
                child: ListTile(
                  key: const Key('aset_total'),
                  leading: const PhosphorDuotoneIcon(PhosphorIconsDuotone.wallet),
                  title: Text(tr('Total nilai aset fisik')),
                  subtitle: Text(tr('{p1} aset · masuk ke Kekayaan Bersih', {'p1': daftar.length.toString()})),
                  trailing: Text(fmtRpDariSen(total),
                      style: Theme.of(context).textTheme.titleMedium),
                ),
              ),
              if (daftar.isEmpty)
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 32, horizontal: 8),
                  child: Text(
                    tr('Belum ada aset tercatat. Tombol "Tambah aset" mengisi nama, tanggal beli, harga, nomor seri, garansi, dan masa pakai.'),
                  ),
                ),
              for (final a in daftar) _barisAset(context, a, sekarang),
            ],
          );
        },
      ),
    );
  }

  Widget _barisAset(BuildContext context, AsetData a, DateTime sekarang) {
    final jenis = JenisAsetFisik.dariKode(a.jenis);
    final garansi = periksaGaransi(a.garansiSampai, sekarang);
    final umur = perkiraanUmurPakai(
      tanggalBeli: a.tanggalBeli,
      masaPakaiBulan: a.masaPakaiBulan,
      hargaBeliSen: a.hargaBeliSen,
      sekarang: sekarang,
    );
    final bagian = <String>[
      if (jenis != null) jenis.label,
      if (a.hargaBeliSen != null) fmtRpDariSen(a.hargaBeliSen!),
      if (a.garansiSampai != null) garansi.keterangan,
      if (umur != null)
        umur.sudahLewat
            ? 'Perkiraan ganti sudah lewat ${-umur.sisaBulan} bulan'
            : 'Perkiraan ganti ${umur.sisaBulan} bulan lagi',
    ];
    return Card(
      child: ListTile(
        key: Key('aset_baris_${a.id}'),
        leading: PhosphorDuotoneIcon(_ikonJenis(jenis)),
        title: Text(a.nama),
        subtitle: Text(bagian.isEmpty ? 'Belum ada keterangan' : bagian.join(' · ')),
        trailing: garansi.perluPerhatian
            ? Chip(
                label: Text(garansi.status == StatusGaransi.berakhir
                    ? 'Garansi berakhir'
                    : 'Garansi dekat'),
                visualDensity: VisualDensity.compact,
              )
            : const PhosphorDuotoneIcon(PhosphorIconsDuotone.caretRight),
        onTap: () async {
          await context.push('/rumah/aset/${a.id}');
          _muatUlang();
        },
      ),
    );
  }

  PhosphorDuotoneIconData _ikonJenis(JenisAsetFisik? j) => switch (j) {
        JenisAsetFisik.rumah => PhosphorIconsDuotone.house,
        JenisAsetFisik.kendaraan => PhosphorIconsDuotone.car,
        JenisAsetFisik.perangkat => PhosphorIconsDuotone.deviceMobile,
        JenisAsetFisik.furnitur => PhosphorIconsDuotone.chair,
        JenisAsetFisik.elektronik => PhosphorIconsDuotone.television,
        _ => PhosphorIconsDuotone.package,
      };
}
