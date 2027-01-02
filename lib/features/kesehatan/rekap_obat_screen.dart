/// Rekap jadwal minum obat — laporan angka apa adanya.
///
/// Tidak ada kata penilaian ("patuh", "bolong", "gagal"): yang ditampilkan
/// hanya berapa jadwal yang seharusnya ada dan bagaimana catatannya. Aplikasi
/// tidak mengubah jadwal, tidak menghitung dosis, tidak menyarankan apa pun.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/bahasa.dart';
import '../../data/repository/obat_repository.dart';
import 'provider_kesehatan.dart';

/// Rekap minum obat lewat provider (P3-6) — data aplikasi, bukan state layar.
final rekapObatProvider = FutureProvider.autoDispose
    .family<RekapMinumObat, int>((ref, hari) async =>
        ref.watch(obatRepoProvider).rekapMinum(hari: hari));

class RekapObatScreen extends ConsumerStatefulWidget {
  const RekapObatScreen({super.key});

  @override
  ConsumerState<RekapObatScreen> createState() => _RekapObatScreenState();
}

class _RekapObatScreenState extends ConsumerState<RekapObatScreen> {
  int _hari = 7;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final async = ref.watch(rekapObatProvider(_hari));
    final r = async.value;

    return Scaffold(
      appBar: AppBar(title: Text(tr('Rekap jadwal minum obat'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 32),
        children: <Widget>[
          SegmentedButton<int>(
            segments: <ButtonSegment<int>>[
              ButtonSegment<int>(
                value: 7,
                label: Text(tr('{p1} hari', {'p1': '7'}),
                    key: const Key('rekap_7')),
              ),
              ButtonSegment<int>(
                value: 30,
                label: Text(tr('{p1} hari', {'p1': '30'}),
                    key: const Key('rekap_30')),
              ),
            ],
            selected: <int>{_hari},
            onSelectionChanged: (p) => setState(() => _hari = p.first),
          ),
          const SizedBox(height: 12),
          if (async.hasError)
            Card(
              key: const Key('rekap_galat'),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(tr('Tidak bisa memuat rekap saat ini.')),
              ),
            )
          else if (r == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (!r.adaJadwal)
            Card(
              key: const Key('rekap_kosong'),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(tr('Belum ada jadwal obat pada rentang ini.')),
              ),
            )
          else ...<Widget>[
            Card(
              key: const Key('rekap_total'),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      tr('{p1} dari {p2} jadwal tercatat diminum ({p3}%)', {
                        'p1': '${r.diminum}',
                        'p2': '${r.jadwal}',
                        'p3': '${(r.persenDiminum ?? 0).round()}',
                      }),
                      key: const Key('rekap_total_teks'),
                      style: tema.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      tr('Ditunda {p1} · Dilewati {p2} · Belum tercatat {p3}', {
                        'p1': '${r.ditunda}',
                        'p2': '${r.dilewati}',
                        'p3': '${r.belum}',
                      }),
                      key: const Key('rekap_rinci'),
                      style: tema.textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      tr('Jadwal dihitung {p1} hari terakhir, termasuk hari ini.', {
                        'p1': '${r.hari}',
                      }),
                      style: tema.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  children: <Widget>[
                    for (final o in r.perObat)
                      ListTile(
                        key: Key('rekap_obat_${o.obatId}'),
                        dense: true,
                        title: Text(o.nama),
                        subtitle: Text(
                          tr('{p1} dari {p2} tercatat diminum · ditunda {p3} · dilewati {p4}', {
                            'p1': '${o.diminum}',
                            'p2': '${o.jadwal}',
                            'p3': '${o.ditunda}',
                            'p4': '${o.dilewati}',
                          }),
                          key: Key('rekap_obat_teks_${o.obatId}'),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Text(
            tr('Ini laporan angka apa adanya. Aplikasi tidak menilai, tidak menghitung dosis, dan tidak mengubah jadwal Anda.'),
            key: const Key('catatan_rekap'),
            style: tema.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
