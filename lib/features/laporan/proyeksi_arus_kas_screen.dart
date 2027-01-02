/// FR-30 — Layar Proyeksi Arus Kas 3 Bulan.
///
/// Menjawab: "tiga bulan ke depan, berapa uang yang akan keluar?"
/// Sumber: tagihan aktif (semua frekuensi) + langganan yang masih berjalan.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/laporan/proyeksi_arus_kas.dart';
import '../../core/providers/app_providers.dart';
import '../../core/utils/tanggal_utils.dart';
import '../../core/utils/uang_utils.dart';
import '../../core/utils/waktu.dart';
import '../../core/utils/bahasa.dart';

/// Data laporan lewat provider (P3-6), bukan disalin ke state layar.
final proyeksiArusKasProvider = FutureProvider.autoDispose
    .family<List<BarisProyeksi>, ({DateTime acuan, int jumlahBulan})>(
        (ref, p) async {
  final db = ref.watch(databaseProvider);
  final tagihan = await ref.watch(tagihanRepoProvider).ambilSemua();
  final langganan = await db.select(db.langganan).get();
  return proyeksiArusKas(
    tagihan: tagihan,
    langganan: langganan,
    mulai: p.acuan,
    jumlahBulan: p.jumlahBulan,
  );
});

class ProyeksiArusKasScreen extends ConsumerStatefulWidget {
  const ProyeksiArusKasScreen({super.key, this.acuan, this.jumlahBulan = 3});

  /// Acuan "hari ini" (boleh disuntik saat uji supaya hasilnya tetap).
  final DateTime? acuan;
  final int jumlahBulan;

  @override
  ConsumerState<ProyeksiArusKasScreen> createState() =>
      _ProyeksiArusKasScreenState();
}

class _ProyeksiArusKasScreenState
    extends ConsumerState<ProyeksiArusKasScreen> {
  /// Acuan "hari ini" dihitung sekali (bukan state data, hanya penanda waktu).
  late final DateTime _acuan = widget.acuan ?? waktuSekarang();

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(proyeksiArusKasProvider(
        (acuan: _acuan, jumlahBulan: widget.jumlahBulan)));
    if (async.hasError) {
      return Scaffold(
        appBar: AppBar(title: Text(tr('Proyeksi Arus Kas'))),
        body: Center(
            child: Text(tr('Tidak bisa memuat proyeksi arus kas saat ini.'))),
      );
    }
    if (!async.hasValue) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final baris = async.requireValue;
    final total = totalProyeksiSen(baris);
    final terberat = bulanTerberat(baris);
    return Scaffold(
      appBar: AppBar(title: Text(tr('Proyeksi Arus Kas'))),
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
                  Text(tr('{p1} bulan ke depan', {'p1': baris.length.toString()}),
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 6),
                  Text(
                    fmtRpDariSen(total),
                    key: const Key('proyeksi_total'),
                    style: const TextStyle(
                        fontSize: 26, fontWeight: FontWeight.w800),
                  ),
                  Text(tr('perkiraan uang yang akan keluar')),
                  if (terberat != null) ...[
                    const Divider(height: 24),
                    Text(
                      tr('Bulan paling berat: {p1} · {p2}', {'p1': (fmtBulanAman(terberat.bulan)).toString(), 'p2': (fmtRpDariSen(terberat.totalSen)).toString()}),
                      key: const Key('proyeksi_terberat'),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          for (final b in baris) ...[
            Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                key: Key('proyeksi_${b.bulan.year}-${b.bulan.month}'),
                title: Text(fmtBulanAman(b.bulan)),
                subtitle: Text(tr('{p1} tagihan · {p2} langganan', {'p1': b.jumlahTagihan.toString(), 'p2': b.jumlahLangganan.toString()})),
                trailing: Text(fmtRpDariSen(b.totalSen),
                    style: const TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
          ],
          const SizedBox(height: 8),
          Text(
            tr('Perkiraan ini memakai tagihan yang masih aktif dan langganan yang sedang berjalan. Tagihan yang sudah lunas tetap muncul pada jadwal berikutnya sesuai frekuensinya (bulanan, tahunan, dan seterusnya).'),
            style: TextStyle(fontSize: 12),
          ),
        ],
      ),
    );
  }
}
