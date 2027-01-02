/// FR-29 — Layar Statistik Pembayaran.
///
/// Menampilkan: ringkasan (total, jumlah, rata-rata, terbesar/terkecil, tepat
/// waktu), tren 12 bulan terakhir (grafik batang sederhana tanpa paket luar),
/// dan daftar tagihan menurut total yang dibayar.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/laporan/statistik_pembayaran.dart';
import '../../core/providers/app_providers.dart';
import '../../core/utils/tanggal_utils.dart';
import '../../core/utils/uang_utils.dart';
import '../../core/utils/bahasa.dart';

/// Statistik pembayaran lewat provider (P3-6).
typedef HasilStatistikPembayaran = ({
  StatistikPembayaran stat,
  List<StatistikBulan> perBulan,
  List<StatistikPerTagihan> perTagihan,
});

final statistikPembayaranProvider = FutureProvider.autoDispose
    .family<HasilStatistikPembayaran, DateTime?>((ref, acuan) async {
  final riwayat = await ref.watch(tagihanRepoProvider).riwayatUntukEkspor();
  final baris = riwayat
      .map((r) => PembayaranRingkas(
            namaTagihan: r.namaTagihan,
            tanggalBayar: r.tanggalBayar,
            jumlahSen: r.jumlahSen,
            telatHari: r.telatHari ?? 0,
          ))
      .toList();
  return (
    stat: hitungStatistikPembayaran(baris),
    perBulan: statistikPerBulan(baris, acuan: acuan),
    perTagihan: statistikPerTagihan(baris),
  );
});

class StatistikPembayaranScreen extends ConsumerStatefulWidget {
  const StatistikPembayaranScreen({super.key, this.acuan});

  /// Acuan "hari ini" (boleh disuntik saat uji supaya hasilnya tetap).
  final DateTime? acuan;

  @override
  ConsumerState<StatistikPembayaranScreen> createState() =>
      _StatistikPembayaranScreenState();
}

class _StatistikPembayaranScreenState
    extends ConsumerState<StatistikPembayaranScreen> {
  @override
  Widget build(BuildContext context) {
    final async = ref.watch(statistikPembayaranProvider(widget.acuan));
    if (async.hasError) {
      return Scaffold(
        appBar: AppBar(title: Text(tr('Statistik Pembayaran'))),
        body: Center(child: Text(tr('Tidak bisa memuat statistik saat ini.'))),
      );
    }
    if (!async.hasValue) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    final hasil = async.requireValue;
    final stat = hasil.stat;
    return Scaffold(
      appBar: AppBar(title: Text(tr('Statistik Pembayaran'))),
      body: stat.kosong
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Belum ada riwayat pembayaran.\nSetelah Anda menandai tagihan '
                  'lunas, ringkasannya muncul di sini.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              children: [
                _kartuRingkasan(context),
                const SizedBox(height: 16),
                _kartuTren(context),
                const SizedBox(height: 16),
                _kartuPerTagihan(context),
              ],
            ),
    );
  }

  Widget _kartuRingkasan(BuildContext context) {
    final stat = ref
        .watch(statistikPembayaranProvider(widget.acuan))
        .requireValue
        .stat;
    final gayaJudul = Theme.of(context).textTheme.titleMedium;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr('Ringkasan'), style: gayaJudul),
            const SizedBox(height: 8),
            Text(
              fmtRpDariSen(stat.totalSen),
              key: const Key('stat_total'),
              style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
            ),
            Text(tr('total dibayar dari {p1} pembayaran', {'p1': stat.jumlahPembayaran.toString()})),
            const Divider(height: 24),
            _baris(context, 'Rata-rata per pembayaran',
                fmtRpDariSen(stat.rataRataSen), 'stat_rata'),
            _baris(context, 'Paling besar', fmtRpDariSen(stat.terbesarSen),
                'stat_besar'),
            _baris(context, 'Paling kecil', fmtRpDariSen(stat.terkecilSen),
                'stat_kecil'),
            const Divider(height: 24),
            _baris(
              context,
              'Tepat waktu',
              '${stat.persenTepatWaktu}% '
                  '(${stat.tepatWaktu} dari ${stat.jumlahPembayaran})',
              'stat_tepat',
            ),
            if (stat.lewatJatuhTempo > 0)
              _baris(
                context,
                'Lewat jatuh tempo',
                '${stat.lewatJatuhTempo}× · rata-rata '
                    '${stat.rataHariTelat} hari',
                'stat_telat',
              ),
          ],
        ),
      ),
    );
  }

  Widget _baris(BuildContext context, String label, String nilai, String kunci) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          Text(nilai,
              key: Key(kunci),
              style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _kartuTren(BuildContext context) {
    final perBulan = ref
        .watch(statistikPembayaranProvider(widget.acuan))
        .requireValue
        .perBulan;
    final tertinggi = perBulan.fold<int>(
        0, (a, b) => b.totalSen > a ? b.totalSen : a);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr('Tren 12 bulan terakhir'),
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            SizedBox(
              height: 120,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final b in perBulan)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Container(
                              key: Key('batang_${b.bulan.year}-${b.bulan.month}'),
                              height: tertinggi == 0
                                  ? 2
                                  : (2 + 78 * (b.totalSen / tertinggi)),
                              decoration: BoxDecoration(
                                color: b.totalSen == 0
                                    ? Theme.of(context)
                                        .colorScheme
                                        .surfaceContainerHighest
                                    : Theme.of(context).colorScheme.primary,
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              namaBulanSingkat[b.bulan.month],
                              style: const TextStyle(fontSize: 10),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              tr('Bulan paling besar: {p1}', {'p1': (perBulan.isEmpty || tertinggi == 0 ? "belum ada" : "$_namaBulanTerbesar ${fmtRpDariSen(tertinggi)}").toString()}),
              key: const Key('stat_bulan_terbesar'),
              style: const TextStyle(fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  String get _namaBulanTerbesar {
    final perBulan = ref
        .watch(statistikPembayaranProvider(widget.acuan))
        .requireValue
        .perBulan;
    var terbesar = perBulan.first;
    for (final b in perBulan) {
      if (b.totalSen > terbesar.totalSen) terbesar = b;
    }
    return '${namaBulanSingkat[terbesar.bulan.month]} ${terbesar.bulan.year}';
  }

  Widget _kartuPerTagihan(BuildContext context) {
    final perTagihan = ref
        .watch(statistikPembayaranProvider(widget.acuan))
        .requireValue
        .perTagihan;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr('Menurut tagihan'),
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            for (final t in perTagihan)
              ListTile(
                key: Key('per_tagihan_${t.nama}'),
                contentPadding: EdgeInsets.zero,
                title: Text(t.nama),
                subtitle: Text(tr('{p1}× dibayar · rata-rata {p2} · {p3} tepat waktu', {'p1': t.jumlahPembayaran.toString(), 'p2': (fmtRpDariSen(t.rataRataSen)).toString(), 'p3': t.tepatWaktu.toString()})),
                trailing: Text(fmtRpDariSen(t.totalSen),
                    style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
          ],
        ),
      ),
    );
  }
}
