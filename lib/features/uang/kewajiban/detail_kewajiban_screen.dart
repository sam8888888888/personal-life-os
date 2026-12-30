/// Detail satu kewajiban (FR-74).
///
/// Isi layar:
/// * sisa utang, bagian pokok & bunga yang sudah dibayar, jadwal jatuh tempo;
/// * tombol catat pembayaran;
/// * riwayat pembayaran (terbaru lebih dulu) dengan tombol hapus + konfirmasi;
/// * tombol ubah & hapus kewajiban. Hapus kewajiban memakai aturan hapus
///   berdampingan di repositori: seluruh pembayarannya ikut terhapus.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:phosphor_glyphs/phosphor_glyphs.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/uang/jadwal_kewajiban.dart';
import '../../../core/utils/tanggal_utils.dart';
import '../../../core/utils/uang_utils.dart';
import '../../../core/utils/waktu.dart';
import '../../../data/database/database.dart';
import '../../../data/repository/pembayaran_kewajiban_repository.dart';
import '../kekayaan/form_kewajiban_screen.dart';
import 'form_pembayaran_kewajiban_screen.dart';
import 'provider_uang_lanjutan.dart';
import '../../../core/utils/bahasa.dart';

class DetailKewajibanScreen extends ConsumerStatefulWidget {
  const DetailKewajibanScreen({
    super.key,
    required this.kewajibanId,
    this.jamSekarang,
  });

  final int kewajibanId;

  /// Jam uji; dianggap waktu perangkat.
  final DateTime Function()? jamSekarang;

  @override
  ConsumerState<DetailKewajibanScreen> createState() =>
      DetailKewajibanScreenState();
}

class DetailKewajibanScreenState
    extends ConsumerState<DetailKewajibanScreen> {
  bool memuat = true;
  String? galat;
  RingkasanKewajiban? ringkasan;
  List<PembayaranKewajibanData> pembayaran = const [];

  DateTime get sekarang => widget.jamSekarang?.call() ?? waktuSekarang();

  PembayaranKewajibanRepository get repo =>
      ref.read(pembayaranKewajibanRepoProvider);

  @override
  void initState() {
    super.initState();
    muat();
  }

  /// Baca ulang kewajiban + seluruh pembayarannya.
  Future<void> muat() async {
    try {
      final r = await repo
          .ambilRingkasanSatu(widget.kewajibanId)
          .timeout(const Duration(seconds: 5));
      final p = await repo
          .ambilPembayaran(widget.kewajibanId)
          .timeout(const Duration(seconds: 5));
      if (!mounted) return;
      setState(() {
        ringkasan = r;
        pembayaran = p;
        memuat = false;
        galat = r == null ? 'Belum ada data' : null;
      });
    } on TimeoutException {
      if (!mounted) return;
      setState(() {
        memuat = false;
        galat = 'Belum ada data';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        memuat = false;
        galat = 'Belum ada data ($e)';
      });
    }
  }

  // -------------------------------------------------------------------------
  // Aksi
  // -------------------------------------------------------------------------

  Future<void> bukaFormPembayaran() async {
    final r = ringkasan;
    if (r == null) return;
    final tersimpan =
        await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => FormPembayaranKewajibanScreen(
        kewajibanId: r.kewajiban.id,
        namaKewajiban: r.kewajiban.nama,
        sisaSen: r.sisaSen,
        jamSekarang: widget.jamSekarang,
      ),
    ));
    if (tersimpan == true) await muat();
  }

  Future<void> bukaFormUbah() async {
    final r = ringkasan;
    if (r == null) return;
    final tersimpan =
        await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => FormKewajibanScreen(
        kewajiban: r.kewajiban,
        jamSekarang: widget.jamSekarang,
      ),
    ));
    if (tersimpan == true) await muat();
  }

  Future<void> hapusPembayaran(PembayaranKewajibanData p) async {
    final yakin = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        key: const Key('dialog_hapus_pembayaran'),
        title: Text(tr('Hapus pembayaran ini?')),
        content: Text(
            tr('Catatan pembayaran {p1} pada {p2} akan dihapus, sehingga sisa utang dihitung ulang tanpa baris ini.', {'p1': (fmtRpDariSen(p.jumlahSen)).toString(), 'p2': (fmtTanggalAman(p.tanggal)).toString()})),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(c).pop(false),
            child: Text(tr('Batal')),
          ),
          FilledButton(
            key: const Key('konfirmasi_hapus_pembayaran'),
            onPressed: () => Navigator.of(c).pop(true),
            child: Text(tr('Hapus')),
          ),
        ],
      ),
    );
    if (yakin != true) return;
    await repo.hapusPembayaran(p.id);
    await muat();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('Pembayaran dihapus.'))));
  }

  Future<void> hapusKewajiban() async {
    final r = ringkasan;
    if (r == null) return;
    final yakin = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        key: const Key('dialog_hapus_kewajiban'),
        title: Text(tr('Hapus kewajiban "{p1}"?', {'p1': r.kewajiban.nama.toString()})),
        content: Text(tr('Catatan pembayarannya ikut terhapus. Bila hanya ingin menyembunyikannya, pakai "Arsipkan" di layar Kekayaan bersih.')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(c).pop(false),
            child: Text(tr('Batal')),
          ),
          FilledButton(
            key: const Key('konfirmasi_hapus_kewajiban'),
            onPressed: () => Navigator.of(c).pop(true),
            child: Text(tr('Hapus')),
          ),
        ],
      ),
    );
    if (yakin != true) return;
    await repo.hapusKewajiban(widget.kewajibanId);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('Kewajiban dihapus.'))));
    Navigator.of(context).pop(true);
  }

  // -------------------------------------------------------------------------
  // Tampilan
  // -------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final r = ringkasan;
    return Scaffold(
      appBar: AppBar(
        title: Text(r?.kewajiban.nama ?? 'Detail kewajiban'),
        actions: [
          if (r != null)
            IconButton(
              key: const Key('ubah_kewajiban'),
              tooltip: tr('Ubah kewajiban'),
              onPressed: bukaFormUbah,
              icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.pencilSimple),
            ),
        ],
      ),
      body: memuat
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
              children: [
                if (r == null)
                  Card(
                    key: const Key('pesan_galat'),
                    child: ListTile(
                      leading: const PhosphorDuotoneIcon(PhosphorIconsDuotone.tray),
                      title: Text(galat ?? 'Belum ada data'),
                      subtitle:
                          Text(tr('Kewajiban itu belum bisa dibaca.')),
                    ),
                  )
                else ...[
                  _kartuSisa(r),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    key: const Key('catat_pembayaran'),
                    onPressed: bukaFormPembayaran,
                    icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.money),
                    label: Text(tr('Catat pembayaran')),
                  ),
                  const SizedBox(height: 16),
                  Text(tr('Riwayat pembayaran'), style: tema.textTheme.titleSmall),
                  const SizedBox(height: 8),
                  if (pembayaran.isEmpty)
                    Card(
                      key: Key('kosong_riwayat'),
                      child: ListTile(
                        leading: PhosphorDuotoneIcon(PhosphorIconsDuotone.tray),
                        title: Text(tr('Belum ada data')),
                        subtitle:
                            Text(tr('Belum ada pembayaran tercatat untuk kewajiban ini.')),
                      ),
                    )
                  else
                    for (final p in pembayaran) _kartuPembayaran(p),
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    key: const Key('hapus_kewajiban'),
                    onPressed: hapusKewajiban,
                    icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.trash),
                    label: Text(tr('Hapus kewajiban ini')),
                  ),
                ],
              ],
            ),
    );
  }

  Widget _kartuSisa(RingkasanKewajiban r) {
    final tema = Theme.of(context);
    final k = r.kewajiban;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr('Sisa utang'), style: tema.textTheme.labelLarge),
            const SizedBox(height: 4),
            Text(
              fmtRpDariSen(r.sisaSen),
              key: const Key('angka_sisa_utang'),
              style: tema.textTheme.headlineSmall,
            ),
            const SizedBox(height: 12),
            LinearProgressIndicator(
              key: const Key('bilah_pokok'),
              value: r.bagianPokokTerbayar,
            ),
            const SizedBox(height: 8),
            Text(tr('Bagian pokok terbayar {p1} dari {p2}', {'p1': (fmtRpDariSen(r.totalPokokDibayarSen)).toString(), 'p2': (fmtRpDariSen(r.pokokAcuanSen)).toString()})),
            Text(tr('Bagian bunga terbayar {p1}', {'p1': (fmtRpDariSen(r.totalBungaDibayarSen)).toString()})),
            Text(tr('Jumlah pembayaran tercatat: {p1}', {'p1': r.jumlahPembayaran.toString()})),
            if (r.terakhirDibayarPada != null)
              Text(tr('Pembayaran terakhir {p1}', {'p1': (fmtTanggalAman(r.terakhirDibayarPada!)).toString()})),
            const SizedBox(height: 8),
            Text(
              kalimatJatuhTempo(
                hariJatuhTempo: k.tanggalJatuhTempoHari,
                sekarang: sekarang,
                formatTanggal: fmtTanggalAman,
              ),
              key: const Key('jadwal_pembayaran'),
            ),
            if (k.minimumBayarSen != null)
              Text(tr('Minimum bayar {p1}', {'p1': (fmtRpDariSen(k.minimumBayarSen!)).toString()})),
            if (r.lunas) Text(tr('Sudah tuntas')),
          ],
        ),
      ),
    );
  }

  Widget _kartuPembayaran(PembayaranKewajibanData p) {
    final tema = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        key: Key('pembayaran_${p.id}'),
        title: Text(
          fmtRpDariSen(p.jumlahSen),
          key: Key('jumlah_pembayaran_${p.id}'),
        ),
        subtitle: Text(tr('{p1} · pokok {p2} · bunga {p3}{p4}', {'p1': (fmtTanggalAman(p.tanggal)).toString(), 'p2': (fmtRpDariSen(p.pokokSen)).toString(), 'p3': (fmtRpDariSen(p.bungaSen)).toString(), 'p4': (p.catatan == null || p.catatan!.isEmpty ? '' : '\n${p.catatan}').toString()})),
        isThreeLine: true,
        trailing: IconButton(
          key: Key('hapus_pembayaran_${p.id}'),
          tooltip: tr('Hapus pembayaran'),
          onPressed: () => hapusPembayaran(p),
          icon: PhosphorDuotoneIcon(PhosphorIconsDuotone.trash, color: tema.colorScheme.error),
        ),
      ),
    );
  }
}
