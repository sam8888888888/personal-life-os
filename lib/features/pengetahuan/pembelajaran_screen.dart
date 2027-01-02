/// FR-120 — Pelacakan pembelajaran.
///
/// Isi: catat topik yang dipelajari, sumber, dan menitnya; lihat menit per hari
/// serta topik yang paling banyak dicatat. Aplikasi tidak menilai hasil belajar.
library;

import 'package:flutter/material.dart';
import 'package:phosphor_glyphs/phosphor_glyphs.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/audit/audit_log.dart';
import '../../core/laporan/pengetahuan_ringkas.dart';
import '../../core/providers/app_providers.dart';
import '../../core/utils/tanggal_utils.dart';
import '../../core/utils/waktu.dart';
import 'komponen_pengetahuan.dart';
import 'provider_pengetahuan.dart';
import '../../core/utils/bahasa.dart';

/// Daftar pembelajaran lewat provider (P3-6).
final pembelajaranProvider = FutureProvider.autoDispose
    .family<List<BarisPembelajaran>, DateTime>((ref, kini) async {
  try {
    return await ref.watch(pengetahuanRepoProvider).daftarPembelajaran();
  } catch (_) {
    // Sama seperti sebelumnya: gagal baca → daftar kosong, layar tetap terbuka.
    return const <BarisPembelajaran>[];
  }
});

class PembelajaranScreen extends ConsumerStatefulWidget {
  const PembelajaranScreen({super.key, this.jamSekarang});

  final DateTime Function()? jamSekarang;

  @override
  ConsumerState<PembelajaranScreen> createState() => _PembelajaranScreenState();
}

class _PembelajaranScreenState extends ConsumerState<PembelajaranScreen> {
  /// "Sekarang" dihitung sekali supaya kunci provider tidak berubah tiap build.
  late final DateTime _kini = widget.jamSekarang?.call() ?? waktuSekarang();

  DateTime get _sekarang => _kini;

  @override
  void initState() {
    super.initState();
    // Catatan bisa berubah di layar lain — baca ulang saat layar dibuka.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.invalidate(pembelajaranProvider);
    });
  }

  Future<void> _form() async {
    final topik = TextEditingController();
    final sumber = TextEditingController();
    final menit = TextEditingController(text: '30');
    final catatan = TextEditingController();
    var status = 'belajar';

    final setuju = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setel) => AlertDialog(
          title: Text(tr('Catat belajar')),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                bidangTeks(pengendali: topik, label: tr('Topik')),
                bidangTeks(
                  pengendali: sumber,
                  label: tr('Sumber (boleh dikosongkan)'),
                  petunjuk: 'Mis. buku, kursus, video',
                ),
                bidangTeks(
                  pengendali: menit,
                  label: tr('Menit'),
                  jenisPapanKetik: TextInputType.number,
                ),
                pemilihChip(
                  kunci: 'tahap',
                  label: tr('Tahap'),
                  pilihan: const <String>['belajar', 'latihan', 'selesai'],
                  terpilih: status,
                  onPilih: (p) => setel(() => status = p),
                ),
                bidangTeks(pengendali: catatan, label: tr('Catatan'), baris: 2),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(tr('Batal')),
            ),
            FilledButton(
              key: const Key('simpan_pembelajaran'),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(tr('Simpan')),
            ),
          ],
        ),
      ),
    );
    if (setuju != true || topik.text.trim().isEmpty) return;

    await ref.read(pengetahuanRepoProvider).simpanPembelajaran(
          topik: topik.text.trim(),
          sumber: sumber.text.trim().isEmpty ? null : sumber.text.trim(),
          menit: int.tryParse(menit.text.trim()) ?? 0,
          status: status,
          catatan: catatan.text.trim().isEmpty ? null : catatan.text.trim(),
          tanggal: _sekarang,
          sekarang: _sekarang,
        );
    await catatAuditAman(
      ref.read(databaseProvider),
      modul: ModulAudit.pengetahuan,
      aksi: AksiAudit.buat,
      entitas: 'pembelajaran',
      ringkas: 'Belajar dicatat: ${topik.text.trim()}',
    );
    ref.invalidate(pembelajaranProvider);
    await ref.read(pembelajaranProvider(_kini).future);
  }

  Future<void> _hapus(BarisPembelajaran b) async {
    final id = b.id;
    if (id == null) return;
    if (!await konfirmasiHapus(context, 'Catatan belajar "${b.topik}"')) return;
    await ref.read(pengetahuanRepoProvider).hapusPembelajaran(id);
    ref.invalidate(pembelajaranProvider);
    await ref.read(pembelajaranProvider(_kini).future);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(pembelajaranProvider(_kini));
    final baris = async.value ?? const <BarisPembelajaran>[];
    final ringkas = ringkasPembelajaran(baris, acuan: _sekarang);
    final batang = batangPembelajaran(baris, acuan: _sekarang);
    final tertinggi = batang.fold<int>(1, (a, b) => b.menit > a ? b.menit : a);
    final urut = [...baris]..sort((a, b) => b.tanggal.compareTo(a.tanggal));

    return Scaffold(
      appBar: AppBar(title: Text(tr('Pembelajaran'))),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('tambah_pembelajaran'),
        onPressed: _form,
        icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.plus),
        label: Text(tr('Catat belajar')),
      ),
      body: !async.hasValue
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(12),
              children: [
                kartuRingkas('Ringkasan', [
                  barisKunciNilai('Menit 7 hari terakhir', '${ringkas.menitRentang}'),
                  barisKunciNilai('Total menit', '${ringkas.totalMenit}'),
                  barisKunciNilai('Hari ada catatan (7 hari)',
                      '${ringkas.hariAktif}'),
                  barisKunciNilai('Topik terbanyak',
                      ringkas.topikTeratas ?? 'Belum ada data'),
                ]),
                const SizedBox(height: 8),
                kartuRingkas('Menit per hari (14 hari)', [
                  if (baris.isEmpty)
                    Text(tr('Belum ada catatan.'))
                  else
                    SizedBox(
                      // 90 → 100: batang + label butuh ruang; pada ukuran
                      // huruf besar isi 90 melimpah 6 px ke bawah.
                      height: 100,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          for (final b in batang)
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 2),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    Container(
                                      height: b.menit == 0
                                          ? 2
                                          : 2 + (b.menit / tertinggi) * 60,
                                      decoration: BoxDecoration(
                                        color: b.menit == 0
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
                ]),
                const SizedBox(height: 8),
                if (ringkas.perTopik.isNotEmpty)
                  kartuRingkas('Menit per topik', [
                    for (final e in (ringkas.perTopik.entries.toList()
                      ..sort((a, b) => b.value.compareTo(a.value))))
                      barisKunciNilai(e.key, '${e.value} menit'),
                  ]),
                const SizedBox(height: 8),
                if (urut.isEmpty)
                  kartuKosong('Belum ada catatan belajar',
                      petunjuk: 'Tekan "Catat belajar" untuk mencatat topik, '
                          'sumber, dan menitnya.'),
                for (final b in urut)
                  Card(
                    key: Key('pembelajaran_${b.id}'),
                    child: ListTile(
                      title: Text(b.topik,
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(tr('{p1} menit · {p2}{p3} · {p4}', {'p1': b.menit.toString(), 'p2': b.status.toString(), 'p3': ((b.sumber ?? '').isEmpty ? '' : ' · ${b.sumber}').toString(), 'p4': (fmtTanggalPendekAman(b.tanggal)).toString()})),
                      trailing: IconButton(
                        key: Key('hapus_pembelajaran_${b.id}'),
                        icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.trash),
                        onPressed: () => _hapus(b),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
