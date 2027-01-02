/// FR-114 — Peringatan Dini (watch) + pengaturan ambang batasnya.
library;

import 'package:flutter/material.dart';
import 'package:phosphor_glyphs/phosphor_glyphs.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/kesehatan/peringatan_dini.dart';
import '../../core/providers/app_providers.dart';
import '../../data/repository/kesehatan_pemantau_repository.dart';
import '../../data/repository/pengaturan_repository.dart';
import '../../core/utils/waktu.dart';
import '../../core/utils/bahasa.dart';

/// Ambang + daftar peringatan dini — lewat provider (P3-6).
typedef HasilPeringatanDini = ({
  AmbangPeringatan ambang,
  List<PeringatanDini> daftar,
});

final peringatanDiniProvider =
    FutureProvider.autoDispose<HasilPeringatanDini>((ref) async {
  final db = ref.watch(databaseProvider);
  final pengaturan = PengaturanRepository(db);
  final ambang = AmbangPeringatan.dariPeta({
    'minggu_berat_naik': await pengaturan.baca('minggu_berat_naik'),
    'persen_tidur_turun': await pengaturan.baca('persen_tidur_turun'),
    'persen_aktivitas_turun': await pengaturan.baca('persen_aktivitas_turun'),
    'kenaikan_sistolik': await pengaturan.baca('kenaikan_sistolik'),
  });
  final repo = KesehatanPemantauRepository(db);
  final hasil = susunPeringatanDini(
    sekarang: waktuSekarang(),
    berat: await repo.berat(),
    tidur: await repo.tidur(),
    aktivitas: await repo.aktivitas(),
    sistolik: await repo.tekanan(),
    ambang: ambang,
  );
  return (ambang: ambang, daftar: hasil);
});

class PeringatanDiniScreen extends ConsumerStatefulWidget {
  const PeringatanDiniScreen({super.key});

  @override
  ConsumerState<PeringatanDiniScreen> createState() =>
      _PeringatanDiniScreenState();
}

class _PeringatanDiniScreenState extends ConsumerState<PeringatanDiniScreen> {
  @override
  void initState() {
    super.initState();
    // Ambang & catatan bisa berubah di layar lain — baca ulang saat dibuka.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.invalidate(peringatanDiniProvider);
    });
  }

  AmbangPeringatan get _ambang =>
      ref.read(peringatanDiniProvider).value?.ambang ??
      const AmbangPeringatan();

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(peringatanDiniProvider);
    final galat =
        async.hasError ? 'Data belum bisa dibaca: ${async.error}' : null;
    final ambang = async.value?.ambang ?? const AmbangPeringatan();
    final daftar = async.value?.daftar ?? const <PeringatanDini>[];
    if (!async.hasValue && !async.hasError) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('Peringatan dini')),
        actions: [
          IconButton(
            key: const Key('peringatan_ambang'),
            tooltip: tr('Atur ambang batas'),
            onPressed: _aturAmbang,
            icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.sliders),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 32),
        children: [
          Card(
            child: ListTile(
              leading: PhosphorDuotoneIcon(PhosphorIconsDuotone.info),
              title: Text(tr('Bukan diagnosis')),
              subtitle: Text(tr('Peringatan dihitung dari catatan aplikasi dibanding kebiasaan sendiri. Bukan hasil pemeriksaan dan bukan penilaian.')),
            ),
          ),
          if (galat != null)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(galat, key: const Key('peringatan_galat')),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 4),
            child: Text(tr('Ambang saat ini: berat naik {p1} minggu · tidur < {p2}% · aktivitas < {p3}% · sistolik +{p4} mmHg', {'p1': ambang.mingguBeratNaik.toString(), 'p2': ambang.persenTidurTurun.toString(), 'p3': ambang.persenAktivitasTurun.toString(), 'p4': ambang.kenaikanSistolik.toString()}),
                key: const Key('peringatan_ambang_teks'),
                style: Theme.of(context).textTheme.bodySmall),
          ),
          if (daftar.isEmpty)
            Card(
              key: Key('peringatan_kosong'),
              child: ListTile(
                leading: PhosphorDuotoneIcon(PhosphorIconsDuotone.checkCircle),
                title: Text(tr('Belum ada yang perlu diperhatikan')),
                subtitle: Text(tr('Belum ada pola yang melewati ambang. Ini bukan berarti sehat atau tidak sehat — hanya belum ada polanya.')),
              ),
            ),
          for (final p in daftar)
            Card(
              key: Key('peringatan_${p.jenis.name}'),
              child: ListTile(
                leading: const PhosphorDuotoneIcon(PhosphorIconsDuotone.bellRinging),
                title: Text(p.judul),
                subtitle: Text('${p.dasar}\n${p.saran}'),
                isThreeLine: true,
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _aturAmbang() async {
    var kerja = _ambang;
    final simpan = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setDialog) {
          Widget baris(String label, int nilai, int min, int max,
                  int langkah, AmbangPeringatan Function(int) ubah,
                  String kunci) =>
              Row(
                children: [
                  Expanded(child: Text('$label: $nilai')),
                  IconButton(
                    key: Key('${kunci}_kurang'),
                    onPressed: nilai <= min
                        ? null
                        : () => setDialog(() => kerja = ubah(nilai - langkah)),
                    icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.minus),
                  ),
                  IconButton(
                    key: Key('${kunci}_tambah'),
                    onPressed: nilai >= max
                        ? null
                        : () => setDialog(() => kerja = ubah(nilai + langkah)),
                    icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.plus),
                  ),
                ],
              );
          return AlertDialog(
            title: Text(tr('Ambang peringatan')),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  baris('Minggu berat naik', kerja.mingguBeratNaik, 2, 12, 1,
                      (v) => kerja.salin(mingguBeratNaik: v), 'ambang_minggu'),
                  baris('Tidur (%)', kerja.persenTidurTurun, 50, 100, 5,
                      (v) => kerja.salin(persenTidurTurun: v), 'ambang_tidur'),
                  baris('Aktivitas (%)', kerja.persenAktivitasTurun, 30, 100, 5,
                      (v) => kerja.salin(persenAktivitasTurun: v), 'ambang_akt'),
                  baris('Sistolik (mmHg)', kerja.kenaikanSistolik, 5, 60, 1,
                      (v) => kerja.salin(kenaikanSistolik: v), 'ambang_sistolik'),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: Text(tr('Batal')),
              ),
              FilledButton(
                key: const Key('ambang_simpan'),
                onPressed: () => Navigator.pop(c, true),
                child: Text(tr('Simpan')),
              ),
            ],
          );
        },
      ),
    );
    if (simpan != true) return;
    final pengaturan = PengaturanRepository(ref.read(databaseProvider));
    for (final e in kerja.kePeta().entries) {
      await pengaturan.simpan(e.key, '${e.value}');
    }
    ref.invalidate(peringatanDiniProvider);
    await ref.read(peringatanDiniProvider.future);
  }
}
