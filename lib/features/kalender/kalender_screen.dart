/// Kalender bulanan (UC-2): melihat semua tagihan bulan ini per tanggal.
library;

import '../../core/utils/waktu.dart';
import 'package:flutter/material.dart';
import 'package:phosphor_glyphs/phosphor_glyphs.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/app_providers.dart';
import '../../core/utils/tanggal_utils.dart';
import '../../core/utils/uang_utils.dart';
import '../../data/repository/tagihan_repository.dart';
import '../../core/theme/app_tema.dart';
import '../../core/utils/bahasa.dart';

class KalenderScreen extends ConsumerStatefulWidget {
  const KalenderScreen({super.key});

  @override
  ConsumerState<KalenderScreen> createState() => _KalenderScreenState();
}

class _KalenderScreenState extends ConsumerState<KalenderScreen> {
  late DateTime _bulan;
  DateTime? _pilih;

  @override
  void initState() {
    super.initState();
    final n = waktuSekarang();
    _bulan = DateTime(n.year, n.month);
    _pilih = DateTime(n.year, n.month, n.day);
  }

  @override
  Widget build(BuildContext context) {
    // PB-08: kalender memakai GABUNGAN catatan pembayaran + tagihan belum lunas,
    // supaya tagihan yang sudah dibayar tidak hilang dari tanggal aslinya.
    final async = ref
        .watch(periodeBulanProvider((tahun: _bulan.year, bulan: _bulan.month)));
    final skema = Theme.of(context).colorScheme;

    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text(tr('Gagal memuat: {p1}', {'p1': e.toString()}))),
      data: (barisBulan) {
        final perTanggal = <int, List<BarisPeriode>>{};
        for (final b in barisBulan) {
          perTanggal.putIfAbsent(b.periode.day, () => []).add(b);
        }
        final terpilih = _pilih == null
            ? const <BarisPeriode>[]
            : (perTanggal[_pilih!.day] ?? const <BarisPeriode>[]);
        final totalBulan = barisBulan.fold<int>(0, (a, b) => a + b.jumlahSen);

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => setState(
                        () => _bulan = DateTime(_bulan.year, _bulan.month - 1)),
                    icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.caretLeft),
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        Text(fmtBulanId(_bulan),
                            style: AppTema.judul(ukuran: 18)),
                        Text(tr('{p1} tagihan · {p2}', {'p1': barisBulan.length.toString(), 'p2': (fmtRpDariSen(totalBulan)).toString()}),
                            style:
                                TextStyle(fontSize: 12, color: skema.onSurfaceVariant)),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => setState(
                        () => _bulan = DateTime(_bulan.year, _bulan.month + 1)),
                    icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.caretRight),
                  ),
                ],
              ),
            ),
            _gridBulan(perTanggal),
            const Divider(height: 1),
            Expanded(
              child: terpilih.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          PhosphorDuotoneIcon(PhosphorIconsDuotone.calendarX,
                              size: 40, color: skema.outline),
                          const SizedBox(height: 6),
                          Text(_pilih == null
                              ? 'Pilih tanggal untuk melihat tagihan.'
                              : 'Tidak ada tagihan pada '
                                  '${fmtTanggalId(_pilih!)}.'),
                        ],
                      ),
                    )
                  : ListView(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                          child: Text(fmtTanggalId(_pilih!),
                              style: AppTema.judul(ukuran: 16)),
                        ),
                        ...terpilih.map((b) => ListTile(
                              leading: PhosphorDuotoneIcon(
                                  b.lunas ? PhosphorIconsDuotone.checkCircle : PhosphorIconsDuotone.circle,
                                  color: b.lunas ? skema.primary : skema.error),
                              title: Text(b.nama),
                              subtitle: Text(
                                  b.lunas ? 'Sudah dibayar' : 'Belum dibayar'),
                              trailing: Text(fmtRpDariSen(b.jumlahSen),
                                  style: AppTema.judul(ukuran: 15)),
                              onTap: () => context.push('/ubah/${b.tagihanId}'),
                            )),
                      ],
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _gridBulan(Map<int, List<BarisPeriode>> perTanggal) {
    final skema = Theme.of(context).colorScheme;
    final pertama = DateTime(_bulan.year, _bulan.month, 1);
    final jumlahHari = DateTime(_bulan.year, _bulan.month + 1, 0).day;
    // Senin=1 ... Minggu=7 -> offset kolom (mulai Senin)
    final offset = pertama.weekday - 1;
    final sel = <Widget>[
      for (final s in ['S', 'S', 'R', 'K', 'J', 'S', 'M'])
        Center(
          child: Text(s,
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: skema.onSurfaceVariant)),
        ),
      for (var i = 0; i < offset; i++) const SizedBox.shrink(),
      for (var hari = 1; hari <= jumlahHari; hari++)
        _selTanggal(hari, perTanggal[hari] ?? const []),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: GridView.count(
        crossAxisCount: 7,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        childAspectRatio: 1.05,
        children: sel,
      ),
    );
  }

  Widget _selTanggal(int hari, List<BarisPeriode> daftar) {
    final skema = Theme.of(context).colorScheme;
    final iniHariIni = waktuSekarang();
    final adalahHariIni = _bulan.year == iniHariIni.year &&
        _bulan.month == iniHariIni.month &&
        hari == iniHariIni.day;
    final terpilih = _pilih?.day == hari &&
        _pilih?.month == _bulan.month &&
        _pilih?.year == _bulan.year;

    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => setState(() => _pilih = DateTime(_bulan.year, _bulan.month, hari)),
      child: Container(
        margin: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          color: terpilih
              ? skema.primaryContainer
              : (adalahHariIni ? skema.surfaceContainerHighest : null),
          border: terpilih ? Border.all(color: skema.primary) : null,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('$hari',
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: terpilih ? FontWeight.w700 : FontWeight.w500)),
            const SizedBox(height: 3),
            if (daftar.isNotEmpty)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: daftar.take(3).map((t) {
                  return Container(
                    width: 6,
                    height: 6,
                    margin: const EdgeInsets.symmetric(horizontal: 1),
                    decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: t.lunas ? skema.outline : skema.error),
                  );
                }).toList(),
              )
            else
              const SizedBox(height: 6),
          ],
        ),
      ),
    );
  }
}
