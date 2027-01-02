/// FR-112 — Jurnal suasana hati & stres.
///
/// Isi: catat suasana hati (skala 1–5 yang Anda pilih sendiri), energi, tingkat
/// stres, pemicu, dan catatan singkat; lihat rata-rata & arah perubahannya.
/// Aplikasi hanya melaporkan angka apa adanya — bukan menilai keadaan Anda.
library;

import 'package:flutter/material.dart';
import 'package:phosphor_glyphs/phosphor_glyphs.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/audit/audit_log.dart';
import '../../core/laporan/suasana_hati.dart';
import '../../core/providers/app_providers.dart';
import '../../core/utils/tanggal_utils.dart';
import '../../core/utils/waktu.dart';
import '../pengetahuan/komponen_pengetahuan.dart';
import '../pengetahuan/provider_pengetahuan.dart';
import 'kartu_bagian.dart';
import '../../core/utils/bahasa.dart';

/// Catatan suasana hati 60 hari — lewat provider (P3-6).
final suasanaProvider = FutureProvider.autoDispose
    .family<List<BarisSuasana>, DateTime>((ref, kini) async {
  try {
    return await ref
        .watch(kesehatanRingkasRepoProvider)
        .daftarSuasana(sampai: kini, hari: 60);
  } catch (_) {
    // Sama seperti sebelumnya: gagal baca → daftar kosong, layar tetap terbuka.
    return const <BarisSuasana>[];
  }
});

class SuasanaHatiScreen extends ConsumerStatefulWidget {
  const SuasanaHatiScreen({super.key, this.jamSekarang});

  final DateTime Function()? jamSekarang;

  @override
  ConsumerState<SuasanaHatiScreen> createState() => _SuasanaHatiScreenState();
}

class _SuasanaHatiScreenState extends ConsumerState<SuasanaHatiScreen> {
  /// "Sekarang" dihitung sekali supaya kunci provider tidak berubah tiap build.
  late final DateTime _kini = widget.jamSekarang?.call() ?? waktuSekarang();

  DateTime get _sekarang => _kini;

  @override
  void initState() {
    super.initState();
    // Catatan bisa berubah di layar lain — baca ulang saat layar dibuka.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.invalidate(suasanaProvider);
    });
  }

  Future<void> _catat() async {
    var skor = 3;
    int? energi;
    int? stres;
    final pemicu = TextEditingController();
    final catatan = TextEditingController();

    final setuju = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setel) => AlertDialog(
          title: Text(tr('Catat suasana hati')),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                pemilihChip(
                  kunci: 'suasana',
                  label: tr('Suasana hati hari ini'),
                  pilihan: const <String>['1', '2', '3', '4', '5'],
                  terpilih: '$skor',
                  onPilih: (p) => setel(() => skor = int.parse(p)),
                ),
                Text(labelSuasana[skor] ?? '$skor'),
                const SizedBox(height: 10),
                pemilihChip(
                  kunci: 'energi',
                  label: tr('Energi (boleh dikosongkan)'),
                  pilihan: const <String>['1', '2', '3', '4', '5'],
                  terpilih: energi == null ? '' : '$energi',
                  onPilih: (p) => setel(() => energi = int.parse(p)),
                ),
                pemilihChip(
                  kunci: 'stres',
                  label: tr('Stres (boleh dikosongkan)'),
                  pilihan: const <String>['1', '2', '3', '4', '5'],
                  terpilih: stres == null ? '' : '$stres',
                  onPilih: (p) => setel(() => stres = int.parse(p)),
                ),
                bidangTeks(
                  pengendali: pemicu,
                  label: tr('Pemicu (boleh dikosongkan)'),
                  petunjuk: 'Mis. rapat, kurang tidur, keluarga',
                ),
                bidangTeks(pengendali: catatan, label: tr('Catatan singkat'), baris: 3),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(tr('Batal')),
            ),
            FilledButton(
              key: const Key('simpan_suasana'),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(tr('Simpan')),
            ),
          ],
        ),
      ),
    );
    if (setuju != true) return;
    await ref.read(kesehatanRingkasRepoProvider).simpanSuasana(
          skor: skor,
          energi: energi,
          stres: stres,
          pemicu: pemicu.text.trim().isEmpty ? null : pemicu.text.trim(),
          catatan: catatan.text.trim().isEmpty ? null : catatan.text.trim(),
          waktu: _sekarang,
          sekarang: _sekarang,
        );
    await catatAuditAman(
      ref.read(databaseProvider),
      modul: ModulAudit.kesehatan,
      aksi: AksiAudit.buat,
      entitas: 'suasana_hati',
      ringkas: 'Suasana hati dicatat: $skor dari 5',
    );
    ref.invalidate(suasanaProvider);
    await ref.read(suasanaProvider(_kini).future);
  }

  Future<void> _hapus(BarisSuasana s) async {
    final id = s.id;
    if (id == null) return;
    if (!await konfirmasiHapus(context, 'Catatan suasana hati')) return;
    await ref.read(kesehatanRingkasRepoProvider).hapusSuasana(id);
    ref.invalidate(suasanaProvider);
    await ref.read(suasanaProvider(_kini).future);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(suasanaProvider(_kini));
    final catatan = async.value ?? const <BarisSuasana>[];
    final r = ringkasSuasana(catatan, acuan: _sekarang);
    final terbaru = [...catatan]..sort((a, b) => b.waktu.compareTo(a.waktu));

    return Scaffold(
      appBar: AppBar(title: Text(tr('Suasana hati & stres'))),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('tambah_suasana'),
        onPressed: _catat,
        icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.plus),
        label: Text(tr('Catat')),
      ),
      body: !async.hasValue
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(12),
              children: [
                KartuBagian(
                  judul: tr('Ringkasan'),
                  ikon: PhosphorIconsDuotone.chartLineUp,
                  anak: [
                    if (r.jumlahCatatan == 0)
                      const TeksBelumAdaData()
                    else ...[
                      Text(tr('Jumlah catatan: {p1}', {'p1': r.jumlahCatatan.toString()})),
                      Text(tr('Rata-rata suasana hati: {p1} dari 5', {'p1': (r.rataRata!.toStringAsFixed(1)).toString()})),
                      if (r.energiRataRata != null)
                        Text(tr('Rata-rata energi: {p1} dari 5', {'p1': (r.energiRataRata!.toStringAsFixed(1)).toString()})),
                      if (r.stresRataRata != null)
                        Text(tr('Rata-rata stres: {p1} dari 5', {'p1': (r.stresRataRata!.toStringAsFixed(1)).toString()})),
                      const SizedBox(height: 4),
                      Text(kalimatArahSuasana(r)),
                      if (r.pemicuTersering.isNotEmpty)
                        Text(tr('Pemicu yang paling sering ditulis: {p1}', {'p1': (r.pemicuTersering.join(', ')).toString()})),
                    ],
                  ],
                ),
                if (r.jumlahCatatan > 0)
                  KartuBagian(
                    judul: tr('Rata-rata per hari (14 hari)'),
                    ikon: PhosphorIconsDuotone.chartBar,
                    anak: [
                      SizedBox(
                        // 110 → 118: label + batang + label butuh ruang; pada
                        // ukuran huruf besar isi 110 melimpah 6 px ke bawah.
                        height: 118,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            for (final b in r.batang)
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 2),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      Text(
                                        b.rataRata == null
                                            ? ''
                                            : b.rataRata!.toStringAsFixed(1),
                                        style: const TextStyle(fontSize: 9),
                                      ),
                                      Container(
                                        height: b.rataRata == null
                                            ? 2
                                            : (b.rataRata! / 5) * 70,
                                        decoration: BoxDecoration(
                                          color: b.rataRata == null
                                              ? const Color(0xFFD7DCE5)
                                              : const Color(0xFF3D6DB5),
                                          borderRadius: BorderRadius.circular(3),
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(b.label,
                                          style: const TextStyle(fontSize: 10)),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      Text(
                        tr('Skala 1–5 yang Anda pilih sendiri (makin tinggi makin ringan). Kolom kosong = hari tanpa catatan.'),
                      ),
                    ],
                  ),
                if (terbaru.isEmpty)
                  kartuKosong('Belum ada catatan suasana hati',
                      petunjuk: 'Tekan "Catat" untuk menulis keadaan hari ini '
                          'pada skala 1–5.'),
                for (final s in terbaru.take(20))
                  Card(
                    key: Key('suasana_${s.id}'),
                    child: ListTile(
                      title: Text('${labelSuasana[s.skor] ?? s.skor}'
                          '${s.energi == null ? '' : ' · energi ${s.energi}'}'
                          '${s.stres == null ? '' : ' · stres ${s.stres}'}'),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${fmtTanggalPendekAman(s.waktu)} · ${fmtJam(s.waktu)}'),
                          if ((s.pemicu ?? '').isNotEmpty) Text(tr('Pemicu: {p1}', {'p1': s.pemicu.toString()})),
                          if ((s.catatan ?? '').isNotEmpty) Text(s.catatan!),
                        ],
                      ),
                      trailing: IconButton(
                        key: Key('hapus_suasana_${s.id}'),
                        icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.trash),
                        onPressed: () => _hapus(s),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
