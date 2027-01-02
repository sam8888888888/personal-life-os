/// FR-36 — Layar Skor Disiplin Tagihan (lokal).
///
/// Menampilkan skor 0–100, rentetan tepat waktu, capaian, dan penjelasan cara
/// menghitungnya. Disertai penegasan: ini bukan skor kredit.
library;

import 'package:flutter/material.dart';
import 'package:phosphor_glyphs/phosphor_glyphs.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/laporan/skor_disiplin.dart';
import '../../core/providers/app_providers.dart';
import '../../core/utils/bahasa.dart';

/// Skor disiplin lewat provider (P3-6).
final skorDisiplinProvider =
    FutureProvider.autoDispose.family<HasilSkorDisiplin, DateTime?>(
        (ref, acuan) async {
  final riwayat = await ref.watch(tagihanRepoProvider).riwayatUntukEkspor();
  return hitungSkorDisiplin(
    riwayat
        .map((r) => (
              tepatWaktu: (r.telatHari ?? 0) <= 0,
              tanggalBayar: r.tanggalBayar,
            ))
        .toList(),
    acuan: acuan,
  );
});

class SkorDisiplinScreen extends ConsumerStatefulWidget {
  const SkorDisiplinScreen({super.key, this.acuan});

  final DateTime? acuan;

  @override
  ConsumerState<SkorDisiplinScreen> createState() => _SkorDisiplinScreenState();
}

class _SkorDisiplinScreenState extends ConsumerState<SkorDisiplinScreen> {
  @override
  Widget build(BuildContext context) {
    final async = ref.watch(skorDisiplinProvider(widget.acuan));
    if (async.hasError) {
      return Scaffold(
        appBar: AppBar(title: Text(tr('Skor disiplin tagihan'))),
        body: Center(child: Text(tr('Tidak bisa memuat skor saat ini.'))),
      );
    }
    if (!async.hasValue) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final h = async.requireValue;
    return Scaffold(
      appBar: AppBar(title: Text(tr('Skor disiplin tagihan'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!h.adaRiwayat) ...[
                    Text(tr('Belum ada riwayat pembayaran. Setelah Anda menandai tagihan lunas, skornya mulai terhitung.')),
                  ] else ...[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          '${h.skor}',
                          key: const Key('skor_angka'),
                          style: const TextStyle(
                              fontSize: 44, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(width: 4),
                        const Text('/ 100'),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(tr('Rentetan tepat waktu: {p1}×', {'p1': h.streak.toString()}),
                        key: const Key('skor_streak')),
                    Text(tr('{p1} dari {p2} pelunasan tepat waktu{p3}', {'p1': h.tepatWaktu.toString(), 'p2': h.jumlahPembayaran.toString(), 'p3': (h.lewatJatuhTempo > 0 ? " · ${h.lewatJatuhTempo} lewat jatuh tempo" : "").toString()})),
                    const Divider(height: 24),
                    Text(tr('Cara menghitung: {p1}', {'p1': h.penjelasan.toString()}),
                        key: const Key('skor_penjelasan'),
                        style: const TextStyle(fontSize: 12)),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (h.capaian.isNotEmpty)
            Card(
              margin: EdgeInsets.zero,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                    child: Text(tr('Capaian'),
                        style: Theme.of(context).textTheme.titleMedium),
                  ),
                  for (final c in h.capaian)
                    ListTile(
                      key: Key('capaian_${c.judul}'),
                      leading: const PhosphorDuotoneIcon(PhosphorIconsDuotone.trophy),
                      title: Text(c.judul),
                      subtitle: Text(c.keterangan),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 12),
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                tr('Catatan penting: ini skor lokal di HP Anda sendiri, dihitung dari catatan pembayaran tagihan Anda. Ini BUKAN skor kredit (SLIK/BI checking) dan tidak dikirim ke bank atau pihak mana pun.'),
                key: Key('skor_disclaimer'),
                style: TextStyle(fontSize: 12),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
