/// FR-143 — Layar "Ramalan saldo" (Forecast).
///
/// PRD: "Proyeksi menampilkan asumsi & rentang (bukan satu angka mutlak)".
/// Karena itu setiap bulan menampilkan tiga angka (pesimis · tengah · optimis)
/// dan daftar asumsi yang dipakai, plus peringatan bila ada bulan yang
/// saldo pesimisnya minus.
library;

import 'package:flutter/material.dart';
import 'package:phosphor_glyphs/phosphor_glyphs.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/analitik/ramalan_saldo.dart';
import '../../core/providers/batch9_providers.dart';
import '../../core/utils/uang_utils.dart';
import '../../core/utils/bahasa.dart';

class RamalanSaldoScreen extends ConsumerStatefulWidget {
  const RamalanSaldoScreen({super.key});

  @override
  ConsumerState<RamalanSaldoScreen> createState() => _RamalanSaldoScreenState();
}

class _RamalanSaldoScreenState extends ConsumerState<RamalanSaldoScreen> {
  RamalanSaldo? _ramalan;
  String? _galat;
  bool _siap = false;
  int _bulan = 4;

  @override
  void initState() {
    super.initState();
    muat();
  }

  Future<void> muat() async {
    try {
      final r = await ref.read(repoPintarProvider).ramalan(jumlahBulan: _bulan);
      if (!mounted) return;
      setState(() {
        _ramalan = r;
        _siap = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _galat = 'Ramalan belum bisa dihitung: $e';
        _siap = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_siap) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final r = _ramalan;
    final minus = r?.bulanPertamaMinus;
    return Scaffold(
      appBar: AppBar(title: Text(tr('Ramalan saldo'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 32),
        children: [
          Card(
            child: ListTile(
              leading: const PhosphorDuotoneIcon(PhosphorIconsDuotone.trendUp),
              title: Text(tr('Mulai dari {p1}', {'p1': (fmtRpDariSen(r?.saldoAwalSen ?? 0)).toString()})),
              subtitle: Text(tr('Perkiraan, bukan janji: angkanya bergerak sesuai catatan Anda.')),
            ),
          ),
          Wrap(
            spacing: 8,
            children: [
              for (final b in [3, 4, 6])
                ChoiceChip(
                  key: Key('ramalan_rentang_$b'),
                  label: Text(tr('{p1} bulan', {'p1': b.toString()})),
                  selected: _bulan == b,
                  onSelected: (_) {
                    setState(() => _bulan = b);
                    muat();
                  },
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (_galat != null)
            Card(
              key: const Key('ramalan_galat'),
              child: ListTile(title: Text(_galat!)),
            ),
          if (minus != null)
            Card(
              key: const Key('ramalan_peringatan'),
              color: Theme.of(context).colorScheme.errorContainer,
              child: ListTile(
                leading: const PhosphorDuotoneIcon(PhosphorIconsDuotone.warning),
                title: Text(tr('Saldo bisa minus pada {p1}', {'p1': minus.label.toString()})),
                subtitle: Text(
                    tr('Hitungan pesimis {p1}. Angka tengah {p2}.', {'p1': (fmtRpDariSen(minus.saldoPesimisSen)).toString(), 'p2': (fmtRpDariSen(minus.saldoTengahSen)).toString()})),
              ),
            ),
          if (r != null)
            for (final b in r.bulan)
              Card(
                key: Key('ramalan_bulan_${b.bulan.year}-${b.bulan.month}'),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(b.label,
                          style: Theme.of(context).textTheme.titleSmall),
                      const SizedBox(height: 6),
                      Text(tr('Masuk {p1} · keluar tetap {p2} · perkiraan harian {p3}', {'p1': (fmtRpDariSen(b.masukSen)).toString(), 'p2': (fmtRpDariSen(b.keluarTetapSen)).toString(), 'p3': (fmtRpDariSen(b.keluarVariabelSen)).toString()})),
                      const SizedBox(height: 6),
                      Text(
                        tr('Saldo: {p1} (pesimis) · {p2} (tengah) · {p3} (optimis)', {'p1': (fmtRpDariSen(b.saldoPesimisSen)).toString(), 'p2': (fmtRpDariSen(b.saldoTengahSen)).toString(), 'p3': (fmtRpDariSen(b.saldoOptimisSen)).toString()}),
                        key: Key('ramalan_nilai_${b.bulan.year}-${b.bulan.month}'),
                      ),
                    ],
                  ),
                ),
              ),
          if (r != null && r.tabrakan.isNotEmpty) ...[
            const SizedBox(height: 8),
            Card(
              key: const Key('ramalan_tabrakan'),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tr('Tenggat bertabrakan'),
                        style: Theme.of(context).textTheme.titleSmall),
                    const SizedBox(height: 6),
                    for (final t in r.tabrakan)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(
                          tr('{p1}/{p2}/{p3}: {p4} — total {p5}', {'p1': t.tanggal.day.toString(), 'p2': t.tanggal.month.toString(), 'p3': t.tanggal.year.toString(), 'p4': (t.nama.join(', ')).toString(), 'p5': (fmtRpDariSen(t.totalSen)).toString()}),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
          if (r != null) ...[
            const SizedBox(height: 8),
            Card(
              key: const Key('ramalan_asumsi'),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tr('Asumsi yang dipakai'),
                        style: Theme.of(context).textTheme.titleSmall),
                    const SizedBox(height: 6),
                    for (final a in r.asumsi)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text('• $a'),
                      ),
                  ],
                ),
              ),
            ),
          ],
          if (r != null && r.belumBisa.isNotEmpty)
            Card(
              key: const Key('ramalan_belum_bisa'),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tr('Yang belum bisa diramal'),
                        style: Theme.of(context).textTheme.titleSmall),
                    const SizedBox(height: 6),
                    for (final b in r.belumBisa)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text('• $b'),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
