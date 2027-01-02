/// FR-34 — Layar Kalkulator Denda Terhindarkan.
///
/// Menampilkan berapa denda/bunga yang TIDAK jadi keluar karena tagihan
/// dibayar tepat waktu, plus tempat mengatur aturan denda tiap tagihan.
library;

import 'package:flutter/material.dart';
import 'package:phosphor_glyphs/phosphor_glyphs.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/laporan/denda_terhindarkan.dart';
import '../../core/providers/app_providers.dart';
import '../../core/utils/tanggal_utils.dart';
import '../../core/utils/uang_utils.dart';
import '../../core/utils/waktu.dart';
import '../../core/utils/bahasa.dart';

/// Denda terhindarkan lewat provider (P3-6).
typedef HasilDendaProvider = ({
  HasilDendaTerhindarkan hasil,
  Map<String, AturanDenda> aturan,
  List<String> namaTagihan,
});

final dendaTerhindarkanProvider = FutureProvider.autoDispose
    .family<HasilDendaProvider, DateTime?>((ref, acuan) async {
  final pengaturan = ref.watch(pengaturanRepoProvider);
  final tagihan = await ref.watch(tagihanRepoProvider).ambilSemua();
  final riwayat = await ref.watch(tagihanRepoProvider).riwayatUntukEkspor();

  final nama = tagihan.map((t) => t.nama).toSet().toList()..sort();
  final aturan = <String, AturanDenda>{};
  for (final n in nama) {
    final teks = await pengaturan.baca(kunciAturanDenda(n));
    final a = teksKeAturan(teks);
    if (a != null) aturan[n] = a;
  }

  final hasil = hitungDendaTerhindarkan(
    riwayat: riwayat
        .map((r) => (
              nama: r.namaTagihan,
              tanggalBayar: r.tanggalBayar,
              nominalSen: r.jumlahSen,
              tepatWaktu: (r.telatHari ?? 0) <= 0,
            ))
        .toList(),
    aturan: aturan,
    semuaNamaTagihan: nama,
    acuan: acuan,
  );
  return (hasil: hasil, aturan: aturan, namaTagihan: nama);
});

class DendaTerhindarkanScreen extends ConsumerStatefulWidget {
  const DendaTerhindarkanScreen({super.key, this.acuan});

  final DateTime? acuan;

  @override
  ConsumerState<DendaTerhindarkanScreen> createState() =>
      _DendaTerhindarkanScreenState();
}

class _DendaTerhindarkanScreenState
    extends ConsumerState<DendaTerhindarkanScreen> {
  @override
  void initState() {
    super.initState();
    // Data bisa berubah selama layar tidak tampil (mis. pelunasan dicatat di
    // layar lain) — baca ulang sekali saat layar dibuka.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.invalidate(dendaTerhindarkanProvider);
    });
  }

  Future<void> _aturDenda(String namaTagihan) async {
    final lama = ref
        .read(dendaTerhindarkanProvider(widget.acuan))
        .value
        ?.aturan[namaTagihan];
    final kendaliPersen = TextEditingController(
        text: (lama?.persenPerBulan ?? 0) == 0 ? '' : '${lama!.persenPerBulan}');
    final kendaliNominal = TextEditingController(
        text: (lama?.nominalSen ?? 0) == 0
            ? ''
            : fmtRpDariSen(lama!.nominalSen));
    String? galat;

    final simpan = await showDialog<bool>(
      context: context,
      builder: (konteks) => StatefulBuilder(
        builder: (konteks, set) => AlertDialog(
          title: Text(tr('Denda {p1}', {'p1': namaTagihan.toString()})),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                tr('Isi salah satu atau keduanya. Kalau keduanya diisi, dipakai yang lebih besar (denda minimum seperti di bank).'),
                style: TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('denda_persen'),
                controller: kendaliPersen,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: tr('Denda persen per bulan (%)'),
                  hintText: tr('contoh: 2'),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                key: const Key('denda_nominal'),
                controller: kendaliNominal,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: tr('Denda nominal tetap (Rp)'),
                  hintText: tr('contoh: 25000'),
                ),
              ),
              if (galat != null) ...[
                const SizedBox(height: 8),
                Text(galat!,
                    style: TextStyle(color: Theme.of(konteks).colorScheme.error)),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(konteks).pop(false),
              child: Text(tr('Batal')),
            ),
            FilledButton(
              key: const Key('simpan_denda'),
              onPressed: () {
                if (kendaliPersen.text.trim().isEmpty &&
                    kendaliNominal.text.trim().isEmpty) {
                  set(() => galat = 'Isi minimal salah satu.');
                  return;
                }
                Navigator.of(konteks).pop(true);
              },
              child: Text(tr('Simpan')),
            ),
          ],
        ),
      ),
    );

    if (simpan != true) return;
    final persen = int.tryParse(kendaliPersen.text.trim()) ?? 0;
    final nominal = kendaliNominal.text.trim().isEmpty
        ? 0
        : rupiahKeSen(parseRupiah(kendaliNominal.text) ?? 0);
    // Dicatat per HARI (bukan jam-menit): denda dihitung mulai hari aturan
    // dibuat, jadi pelunasan hari ini tetap ikut terhitung.
    final kini = widget.acuan ?? waktuSekarang();
    final aturan = AturanDenda(
      persenPerBulan: persen,
      nominalSen: nominal,
      ditetapkanPada: DateTime(kini.year, kini.month, kini.day),
    );
    await ref
        .read(pengaturanRepoProvider)
        .simpan(kunciAturanDenda(namaTagihan), aturanKeTeks(aturan));
    if (!mounted) return;
    ref.invalidate(dendaTerhindarkanProvider);
    // Tunggu hasil hitung ulang supaya angka di layar langsung ikut berubah.
    await ref.read(dendaTerhindarkanProvider(widget.acuan).future);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(dendaTerhindarkanProvider(widget.acuan));
    if (async.hasError) {
      return Scaffold(
        appBar: AppBar(title: Text(tr('Denda terhindarkan'))),
        body: Center(child: Text(tr('Tidak bisa memuat data denda saat ini.'))),
      );
    }
    if (!async.hasValue) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final aturan = async.requireValue.aturan;
    final namaTagihan = async.requireValue.namaTagihan;
    final h = async.requireValue.hasil;
    return Scaffold(
      appBar: AppBar(title: Text(tr('Denda terhindarkan'))),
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
                  Text(tr('Uang yang tidak jadi keluar'),
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Text(
                    fmtRpDariSen(h.totalSen),
                    key: const Key('denda_total'),
                    style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
                  ),
                  Text(tr('dari {p1} pelunasan tepat waktu', {'p1': h.daftar.length.toString()})),
                  const Divider(height: 24),
                  Text(tr('Bulan ini: {p1}', {'p1': (fmtRpDariSen(h.bulanIniSen)).toString()}),
                      key: const Key('denda_bulan_ini')),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (h.daftar.isNotEmpty)
            Card(
              margin: EdgeInsets.zero,
              child: Column(
                children: [
                  for (final d in h.daftar)
                    ListTile(
                      key: Key('denda_hemat_${d.namaTagihan}-${d.tanggalBayar.day}'),
                      leading: const PhosphorDuotoneIcon(PhosphorIconsDuotone.piggyBank),
                      title: Text(d.namaTagihan),
                      subtitle: Text(tr('Dibayar {p1} · nominal {p2}', {'p1': (fmtTanggalAman(d.tanggalBayar)).toString(), 'p2': (fmtRpDariSen(d.nominalSen)).toString()})),
                      trailing: Text('+${fmtRpDariSen(d.dendaTerhindarSen)}',
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 16),
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tr('Atur denda per tagihan'),
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(
                    tr('Angka di atas hanya menghitung tagihan yang sudah punya aturan denda. Tagihan lain ditampilkan "belum diatur".'),
                    style: TextStyle(fontSize: 12),
                  ),
                  const SizedBox(height: 8),
                  if (namaTagihan.isEmpty)
                    Text(tr('Belum ada tagihan.'))
                  else
                    for (final n in namaTagihan)
                      ListTile(
                        key: Key('atur_denda_$n'),
                        contentPadding: EdgeInsets.zero,
                        title: Text(n),
                        subtitle: Text(aturan[n]?.ada ?? false
                            ? '${aturan[n]!.persenPerBulan}% per bulan'
                                '${aturan[n]!.nominalSen > 0 ? " · min ${fmtRpDariSen(aturan[n]!.nominalSen)}" : ""}'
                            : 'Belum diatur'),
                        trailing: const PhosphorDuotoneIcon(PhosphorIconsDuotone.pencilSimple),
                        onTap: () => _aturDenda(n),
                      ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            tr('Perkiraan ini alat bantu hitung, bukan tagihan resmi. Besaran denda yang sebenarnya mengikuti perjanjian dengan bank/penyedia layanan.'),
            style: TextStyle(fontSize: 12),
          ),
        ],
      ),
    );
  }
}
