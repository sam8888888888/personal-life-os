/// FR-110 — Catatan makan ringkas (quick log).
///
/// Isi: catat makan dengan beberapa tekanan (jenis → isi → simpan), lihat apa
/// yang sudah tercatat hari ini dan berapa catatan per hari. Aplikasi tidak
/// menghitung kalori dan tidak menilai isi makanan (PRD §7.4 & III-11).
library;

import 'package:flutter/material.dart';
import 'package:phosphor_glyphs/phosphor_glyphs.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/audit/audit_log.dart';
import '../../core/laporan/makan_ringkas.dart';
import '../../core/providers/app_providers.dart';
import '../../core/utils/tanggal_utils.dart';
import '../../core/utils/waktu.dart';
import '../../data/repository/kesehatan_repository.dart';
import '../pengetahuan/komponen_pengetahuan.dart';
import '../pengetahuan/provider_pengetahuan.dart';
import 'grafik_batang_harian.dart';
import 'kartu_bagian.dart';
import '../../core/utils/bahasa.dart';

/// Catatan makan 30 hari — lewat provider (P3-6).
final makanProvider = FutureProvider.autoDispose
    .family<List<BarisMakan>, DateTime>((ref, kini) async {
  try {
    return await ref
        .watch(kesehatanRingkasRepoProvider)
        .daftarMakan(sampai: kini, hari: 30);
  } catch (_) {
    // Sama seperti sebelumnya: gagal baca → daftar kosong, layar tetap terbuka.
    return const <BarisMakan>[];
  }
});

class MakanRingkasScreen extends ConsumerStatefulWidget {
  const MakanRingkasScreen({super.key, this.jamSekarang});

  final DateTime Function()? jamSekarang;

  @override
  ConsumerState<MakanRingkasScreen> createState() => _MakanRingkasScreenState();
}

class _MakanRingkasScreenState extends ConsumerState<MakanRingkasScreen> {
  /// "Sekarang" dihitung sekali supaya kunci provider tidak berubah tiap build.
  late final DateTime _kini = widget.jamSekarang?.call() ?? waktuSekarang();

  DateTime get _sekarang => _kini;

  /// Dibaca dari provider; dipakai dialog (di luar build).
  List<BarisMakan> get _catatan =>
      ref.read(makanProvider(_kini)).value ?? const <BarisMakan>[];

  @override
  void initState() {
    super.initState();
    // Catatan makan bisa berubah di layar lain — baca ulang saat layar dibuka.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.invalidate(makanProvider);
    });
  }

  Future<void> _catat(String jenis) async {
    final isi = TextEditingController();
    final porsi = TextEditingController();
    String? mutu;
    final setuju = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setel) => AlertDialog(
        title: Text(tr('Catat {p1}', {'p1': (labelMakan(jenis).toLowerCase()).toString()})),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              bidangTeks(
                pengendali: isi,
                label: tr('Apa yang dimakan'),
                petunjuk: 'Tulis apa adanya, mis. nasi + telur',
              ),
              if (isiTersering(_catatan).isNotEmpty)
                Wrap(
                  spacing: 6,
                  children: [
                    for (final s in isiTersering(_catatan))
                      ActionChip(
                        key: Key('cepat_$s'),
                        label: Text(s),
                        onPressed: () => isi.text = s,
                      ),
                  ],
                ),
              const SizedBox(height: 8),
              bidangTeks(
                pengendali: porsi,
                label: tr('Porsi (boleh dikosongkan)'),
                petunjuk: 'Mis. 1 piring, 1 gelas',
              ),
              pemilihChip(
                kunci: 'mutu',
                label: tr('Menurut Anda sendiri (boleh dikosongkan)'),
                pilihan: const <String>['baik', 'cukup', 'kurang'],
                terpilih: mutu ?? '',
                onPilih: (p) => setel(() => mutu = p),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(tr('Batal')),
          ),
          FilledButton(
            key: const Key('simpan_makan'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(tr('Simpan')),
          ),
        ],
        ),
      ),
    );
    if (setuju != true || isi.text.trim().isEmpty) return;
    await ref.read(kesehatanRingkasRepoProvider).simpanMakan(
          jenis: jenis,
          isi: isi.text.trim(),
          porsi: porsi.text.trim().isEmpty ? null : porsi.text.trim(),
          mutu: mutu,
          waktu: _sekarang,
          sekarang: _sekarang,
        );
    await catatAuditAman(
      ref.read(databaseProvider),
      modul: ModulAudit.kesehatan,
      aksi: AksiAudit.buat,
      entitas: 'catatan_makan',
      ringkas: 'Makan dicatat (${labelMakan(jenis)}): ${isi.text.trim()}',
    );
    ref.invalidate(makanProvider);
    await ref.read(makanProvider(_kini).future);
  }

  Future<void> _hapus(BarisMakan m) async {
    final id = m.id;
    if (id == null) return;
    if (!await konfirmasiHapus(context, 'Catatan "${m.isi}"')) return;
    await ref.read(kesehatanRingkasRepoProvider).hapusMakan(id);
    ref.invalidate(makanProvider);
    await ref.read(makanProvider(_kini).future);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(makanProvider(_kini));
    final catatan = async.value ?? const <BarisMakan>[];
    final ringkas = ringkasMakanHari(catatan, acuan: _sekarang);
    final batang = batangMakan(catatan, acuan: _sekarang)
        .map((b) => BatangHarian(tanggal: b.tanggal, nilai: b.jumlah))
        .toList();
    final hariIni = catatan
        .where((c) => hariMakanSama(c.waktu, _sekarang))
        .toList()
      ..sort((a, b) => a.waktu.compareTo(b.waktu));

    return Scaffold(
      appBar: AppBar(title: Text(tr('Catatan makan'))),
      body: !async.hasValue
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(12),
              children: [
                KartuBagian(
                  judul: tr('Catat cepat'),
                  ikon: PhosphorIconsDuotone.forkKnife,
                  anak: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final jenis in jenisMakan)
                          FilledButton.tonal(
                            key: Key('catat_$jenis'),
                            onPressed: () => _catat(jenis),
                            child: Text(labelMakan(jenis)),
                          ),
                      ],
                    ),
                  ],
                ),
                KartuBagian(
                  judul: tr('Hari ini'),
                  ikon: PhosphorIconsDuotone.calendarBlank,
                  anak: [
                    if (ringkas.jumlahCatatan == 0)
                      const TeksBelumAdaData()
                    else ...[
                      for (final j in ringkas.perJenis)
                        Text('${j.label}: '
                            '${j.tercatat ? j.isi.join(', ') : 'belum tercatat'}'),
                      const SizedBox(height: 6),
                      Text(tr('Jumlah catatan: {p1}', {'p1': ringkas.jumlahCatatan.toString()})),
                      if (ringkas.jamPertama != null && ringkas.jamTerakhir != null)
                        Text(tr('Catatan pertama {p1} · terakhir {p2}', {'p1': (fmtJam(ringkas.jamPertama!)).toString(), 'p2': (fmtJam(ringkas.jamTerakhir!)).toString()})),
                    ],
                  ],
                ),
                KartuBagian(
                  judul: tr('Catatan per hari (7 hari)'),
                  ikon: PhosphorIconsDuotone.chartBar,
                  anak: [
                    if (catatan.isEmpty)
                      const TeksBelumAdaData()
                    else
                      GrafikBatangHarian(batang: batang, satuan: 'catatan'),
                    const SizedBox(height: 6),
                    Text(
                      hariBerturutTercatat(catatan, acuan: _sekarang) > 0
                          ? 'Tercatat ${hariBerturutTercatat(catatan, acuan: _sekarang)} '
                              'hari berturut-turut (termasuk hari ini).'
                          : 'Belum ada catatan pada hari ini.',
                    ),
                  ],
                ),
                if (hariIni.isEmpty)
                  kartuKosong('Belum ada catatan hari ini',
                      petunjuk: 'Tekan salah satu tombol di atas untuk mencatat.'),
                for (final m in hariIni.reversed)
                  Card(
                    key: Key('makan_${m.id}'),
                    child: ListTile(
                      title: Text('${labelMakan(m.jenis)} · ${m.isi}'),
                      subtitle: Text('${fmtJam(m.waktu)}'
                          '${(m.porsi ?? '').isEmpty ? '' : ' · ${m.porsi}'}'
                          '${(m.mutu ?? '').isEmpty ? '' : ' · menurut saya: ${m.mutu}'}'),
                      trailing: IconButton(
                        key: Key('hapus_makan_${m.id}'),
                        icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.trash),
                        onPressed: () => _hapus(m),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
