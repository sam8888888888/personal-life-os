/// FR-134 — Layar daftar Perjalanan.
///
/// Menyatukan jadwal, anggaran (terhubung Finance) dan dokumen tiap perjalanan.
library;

import 'package:flutter/material.dart';
import 'package:phosphor_glyphs/phosphor_glyphs.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/perjalanan/perjalanan.dart';
import '../../core/providers/batch10_providers.dart';
import '../../core/utils/bahasa.dart';
import '../../core/utils/uang_utils.dart';
import '../../data/database/database.dart';
import 'detail_perjalanan_screen.dart';

/// Daftar perjalanan + ringkasannya — lewat provider (P3-6).
typedef HasilPerjalanan = ({
  List<PerjalananData> daftar,
  Map<int, RingkasanPerjalanan> ringkasan,
  String? galat,
});

final perjalananProvider =
    FutureProvider.autoDispose<HasilPerjalanan>((ref) async {
  try {
    final repo = ref.watch(repoPerjalananProvider);
    final daftar = await repo.semua();
    final ringkas = <int, RingkasanPerjalanan>{};
    for (final p in daftar) {
      ringkas[p.id] = await repo.ringkasan(p);
    }
    return (daftar: daftar, ringkasan: ringkas, galat: null);
  } catch (e) {
    return (
      daftar: const <PerjalananData>[],
      ringkasan: <int, RingkasanPerjalanan>{},
      galat: 'Gagal memuat perjalanan: ${e.runtimeType}.',
    );
  }
});

class PerjalananScreen extends ConsumerStatefulWidget {
  const PerjalananScreen({super.key});

  @override
  ConsumerState<PerjalananScreen> createState() => _PerjalananScreenState();
}

class _PerjalananScreenState extends ConsumerState<PerjalananScreen> {
  @override
  void initState() {
    super.initState();
    // Perjalanan bisa berubah di layar lain — baca ulang saat layar dibuka.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.invalidate(perjalananProvider);
    });
  }

  Future<void> _tambah() async {
    final nama = TextEditingController();
    final tujuan = TextEditingController();
    final mulai = TextEditingController();
    final sampai = TextEditingController();
    final anggaran = TextEditingController();
    final hasil = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('perjalanan.baru')),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
              key: const Key('prj_nama'),
              controller: nama,
              decoration: InputDecoration(labelText: tr('Nama perjalanan')),
            ),
            TextField(
              key: const Key('prj_tujuan'),
              controller: tujuan,
              decoration: InputDecoration(labelText: tr('Tujuan')),
            ),
            TextField(
              key: const Key('prj_mulai'),
              controller: mulai,
              decoration: InputDecoration(
                  labelText: tr('Berangkat (YYYY-MM-DD)'), hintText: '2026-10-05'),
            ),
            TextField(
              key: const Key('prj_sampai'),
              controller: sampai,
              decoration: InputDecoration(
                  labelText: tr('Pulang (YYYY-MM-DD)'), hintText: '2026-10-12'),
            ),
            TextField(
              key: const Key('prj_anggaran'),
              controller: anggaran,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                  labelText: tr('Anggaran (Rp, boleh kosong)')),
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('umum.batal'))),
          FilledButton(
            key: const Key('prj_simpan'),
            onPressed: () => Navigator.pop(c, true),
            child: Text(tr('umum.simpan')),
          ),
        ],
      ),
    );
    if (hasil != true) return;

    final a = DateTime.tryParse(mulai.text.trim());
    final b = DateTime.tryParse(sampai.text.trim());
    if (nama.text.trim().isEmpty || a == null || b == null) {
      _pesan('Nama, tanggal berangkat dan tanggal pulang wajib diisi '
          '(format tanggal: 2026-10-05).');
      return;
    }
    try {
      await ref.read(repoPerjalananProvider).tambah(
            nama: nama.text,
            tujuan: tujuan.text,
            mulai: a,
            sampai: b,
            anggaranSen: senDariKetikan(anggaran.text),
          );
      ref.invalidate(perjalananProvider);
      await ref.read(perjalananProvider.future);
      _pesan('Perjalanan disimpan.');
    } catch (e) {
      _pesan(e is ArgumentError ? '${e.message}' : 'Gagal menyimpan: ${e.runtimeType}.');
    }
  }

  void _pesan(String teks) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(teks)));
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(perjalananProvider);
    final h = async.value;
    final daftar = h?.daftar ?? const <PerjalananData>[];
    final ringkasan = h?.ringkasan ?? <int, RingkasanPerjalanan>{};
    final galat = h?.galat;
    return Scaffold(
      appBar: AppBar(title: Text(tr('perjalanan.judul'))),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('perjalanan_tambah'),
        onPressed: _tambah,
        icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.plus),
        label: Text(tr('umum.tambah')),
      ),
      body: !async.hasValue
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              children: [
                if (galat != null)
                  Card(
                    key: const Key('perjalanan_galat'),
                    color: Theme.of(context).colorScheme.errorContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(galat),
                    ),
                  ),
                if (daftar.isEmpty && galat == null)
                  Card(
                    key: const Key('perjalanan_kosong'),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(tr('{p1} Tekan tombol "+ {p2}" untuk membuat perjalanan pertama: agenda, tiket, hotel, anggaran, dokumen, daftar bawaan, dan pengingat keberangkatan.', {'p1': (tr('umum.belumAda')).toString(), 'p2': (tr('umum.tambah')).toString()})),
                    ),
                  ),
                for (final p in daftar) _kartu(p, ringkasan[p.id]),
              ],
            ),
    );
  }

  Widget _kartu(PerjalananData p, RingkasanPerjalanan? r) {
    final peringatan = r?.peringatan ?? <String>[];
    return Card(
      key: Key('perjalanan_${p.id}'),
      child: InkWell(
        onTap: () async {
          await Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => DetailPerjalananScreen(id: p.id),
          ));
          ref.invalidate(perjalananProvider);
      await ref.read(perjalananProvider.future);
        },
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(p.nama,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text('${p.tujuan} · ${p.mulai.day}/${p.mulai.month}/${p.mulai.year} – '
                '${p.sampai.day}/${p.sampai.month}/${p.sampai.year}'),
            const SizedBox(height: 2),
            Text(
              r == null
                  ? 'Ringkasan belum bisa dihitung.'
                  : r.hariLagi > 0
                      ? '${r.hariLagi} hari lagi'
                      : r.sedangBerlangsung
                          ? 'Sedang berlangsung'
                          : 'Sudah selesai',
            ),
            const SizedBox(height: 6),
            if (r?.persenAnggaran != null)
              LinearProgressIndicator(
                value: (r!.persenAnggaran! / 100).clamp(0.0, 1.0),
              ),
            const SizedBox(height: 4),
            Text(r?.dasarAnggaran ?? ''),
            if ((r?.jumlahBawaan ?? 0) > 0) ...[
              const SizedBox(height: 2),
              Text(tr('Bawaan siap {p1}/{p2} ({p3}%)', {'p1': (r!.bawaanSiap).toString(), 'p2': r.jumlahBawaan.toString(), 'p3': r.persenBawaan.toString()})),
            ],
            for (final w in peringatan) ...[
              const SizedBox(height: 4),
              Text('• $w',
                  style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
            for (final b in (r?.belumBisa ?? const <String>[])) ...[
              const SizedBox(height: 4),
              Text('${tr('umum.belumBisa')}: $b',
                  style: const TextStyle(fontStyle: FontStyle.italic)),
            ],
          ]),
        ),
      ),
    );
  }
}
