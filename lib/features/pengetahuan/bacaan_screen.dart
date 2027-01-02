/// FR-122 — Pelacakan buku & bacaan.
///
/// Isi: daftar bacaan (buku/artikel/jurnal), halaman yang sudah dibaca, status,
/// penilaian pengguna sendiri, dan jumlah halaman yang tercatat.
library;

import 'package:flutter/material.dart';
import 'package:phosphor_glyphs/phosphor_glyphs.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/audit/audit_log.dart';
import '../../core/laporan/pengetahuan_ringkas.dart';
import '../../core/providers/app_providers.dart';
import '../../core/utils/waktu.dart';
import 'komponen_pengetahuan.dart';
import 'provider_pengetahuan.dart';
import '../../core/utils/bahasa.dart';

const List<String> jenisBacaan = <String>[
  'buku',
  'artikel',
  'jurnal',
  'audio',
  'lain',
];

const List<String> statusBacaan = <String>['antre', 'dibaca', 'selesai', 'berhenti'];

/// Daftar bacaan lewat provider (P3-6).
final bacaanProvider = FutureProvider.autoDispose
    .family<List<BarisBacaan>, DateTime>((ref, kini) async {
  try {
    return await ref.watch(pengetahuanRepoProvider).daftarBacaan();
  } catch (_) {
    // Sama seperti sebelumnya: gagal baca → daftar kosong, layar tetap terbuka.
    return const <BarisBacaan>[];
  }
});

class BacaanScreen extends ConsumerStatefulWidget {
  const BacaanScreen({super.key, this.jamSekarang});

  final DateTime Function()? jamSekarang;

  @override
  ConsumerState<BacaanScreen> createState() => _BacaanScreenState();
}

class _BacaanScreenState extends ConsumerState<BacaanScreen> {
  String _saringan = 'semua';

  /// "Sekarang" dihitung sekali supaya kunci provider tidak berubah tiap build.
  late final DateTime _kini = widget.jamSekarang?.call() ?? waktuSekarang();

  DateTime get _sekarang => _kini;

  @override
  void initState() {
    super.initState();
    // Bacaan bisa berubah di layar lain — baca ulang saat layar dibuka.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.invalidate(bacaanProvider);
    });
  }

  List<BarisBacaan> _terlihat(List<BarisBacaan> semua) =>
      _saringan == 'semua'
          ? semua
          : semua.where((b) => b.status == _saringan).toList();

  Future<void> _form({BarisBacaan? ada}) async {
    final judul = TextEditingController(text: ada?.judul ?? '');
    final penulis = TextEditingController(text: ada?.penulis ?? '');
    final total = TextEditingController(
        text: ada?.halamanTotal == null ? '' : '${ada!.halamanTotal}');
    final halaman = TextEditingController(text: '${ada?.halamanKini ?? 0}');
    final nilai = TextEditingController(
        text: ada?.nilai == null ? '' : '${ada!.nilai}');
    var jenis = ada?.jenis ?? jenisBacaan.first;
    var status = ada?.status ?? 'antre';

    final setuju = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setel) => AlertDialog(
          title: Text(ada == null ? 'Bacaan baru' : 'Ubah bacaan'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                bidangTeks(pengendali: judul, label: tr('Judul')),
                bidangTeks(pengendali: penulis, label: tr('Penulis (boleh kosong)')),
                pemilihChip(
                  kunci: 'jenis_bacaan',
                  label: tr('Jenis'),
                  pilihan: jenisBacaan,
                  terpilih: jenis,
                  onPilih: (p) => setel(() => jenis = p),
                ),
                bidangTeks(
                  pengendali: total,
                  label: tr('Jumlah halaman (boleh dikosongkan)'),
                  jenisPapanKetik: TextInputType.number,
                ),
                bidangTeks(
                  pengendali: halaman,
                  label: tr('Sudah dibaca sampai halaman'),
                  jenisPapanKetik: TextInputType.number,
                ),
                pemilihChip(
                  kunci: 'status_bacaan',
                  label: tr('Status'),
                  pilihan: statusBacaan,
                  terpilih: status,
                  onPilih: (p) => setel(() => status = p),
                ),
                bidangTeks(
                  pengendali: nilai,
                  label: tr('Penilaian sendiri 0–5 (boleh kosong)'),
                  jenisPapanKetik: TextInputType.number,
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
              key: const Key('simpan_bacaan'),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(tr('Simpan')),
            ),
          ],
        ),
      ),
    );
    if (setuju != true || judul.text.trim().isEmpty) return;

    await ref.read(pengetahuanRepoProvider).simpanBacaan(
          id: ada?.id,
          judul: judul.text.trim(),
          penulis: penulis.text.trim().isEmpty ? null : penulis.text.trim(),
          jenis: jenis,
          halamanTotal: int.tryParse(total.text.trim()),
          halamanKini: int.tryParse(halaman.text.trim()) ?? 0,
          status: status,
          nilai: int.tryParse(nilai.text.trim()),
          sekarang: _sekarang,
        );
    await catatAuditAman(
      ref.read(databaseProvider),
      modul: ModulAudit.pengetahuan,
      aksi: ada == null ? AksiAudit.buat : AksiAudit.ubah,
      entitas: 'bacaan',
      ringkas: '${ada == null ? 'Bacaan ditambah' : 'Bacaan diubah'}: '
          '${judul.text.trim()}',
    );
    ref.invalidate(bacaanProvider);
    await ref.read(bacaanProvider(_kini).future);
  }

  Future<void> _tambahHalaman(BarisBacaan b, int tambahan) async {
    await ref
        .read(pengetahuanRepoProvider)
        .majukanHalaman(b.id, b.halamanKini + tambahan);
    ref.invalidate(bacaanProvider);
    await ref.read(bacaanProvider(_kini).future);
  }

  Future<void> _hapus(BarisBacaan b) async {
    if (!await konfirmasiHapus(context, 'Bacaan "${b.judul}"')) return;
    await ref.read(pengetahuanRepoProvider).hapusBacaan(b.id);
    ref.invalidate(bacaanProvider);
    await ref.read(bacaanProvider(_kini).future);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(bacaanProvider(_kini));
    final bacaan = async.value ?? const <BarisBacaan>[];
    final ringkas = ringkasBacaan(bacaan, acuan: _sekarang);
    final lihat = _terlihat(bacaan);
    return Scaffold(
      appBar: AppBar(title: Text(tr('Buku & bacaan'))),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('tambah_bacaan'),
        onPressed: () => _form(),
        icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.plus),
        label: Text(tr('Bacaan baru')),
      ),
      body: !async.hasValue
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(12),
              children: [
                kartuRingkas('Ringkasan bacaan', [
                  barisKunciNilai('Jumlah bacaan', '${ringkas.total}'),
                  barisKunciNilai('Sedang dibaca', '${ringkas.sedangDibaca.length}'),
                  barisKunciNilai('Menunggu (antre)', '${ringkas.antre}'),
                  barisKunciNilai('Selesai', '${ringkas.selesai}'),
                  barisKunciNilai('Selesai ${_sekarang.year}',
                      '${ringkas.selesaiTahunIni}'),
                  barisKunciNilai('Halaman tercatat', '${ringkas.halamanDibaca}'),
                  barisKunciNilai(
                    'Penilaian sendiri rata-rata',
                    ringkas.rataNilai == null
                        ? 'Belum ada data'
                        : ringkas.rataNilai!.toStringAsFixed(1),
                  ),
                ]),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final s in <String>['semua', ...statusBacaan])
                      ChoiceChip(
                        key: Key('saring_bacaan_$s'),
                        label: Text(s),
                        selected: _saringan == s,
                        onSelected: (_) => setState(() => _saringan = s),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                if (lihat.isEmpty)
                  kartuKosong(
                    bacaan.isEmpty ? 'Belum ada bacaan' : 'Tidak ada pada saringan ini',
                    petunjuk: 'Tekan "Bacaan baru" untuk mencatat buku/artikel '
                        'dan halaman yang sudah dibaca.',
                  ),
                for (final b in lihat)
                  Card(
                    key: Key('bacaan_${b.id}'),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(b.judul,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700)),
                              ),
                              Text(b.status),
                            ],
                          ),
                          if ((b.penulis ?? '').isNotEmpty) Text(b.penulis!),
                          const SizedBox(height: 6),
                          if (b.progres != null) ...[
                            LinearProgressIndicator(value: b.progres),
                            const SizedBox(height: 4),
                            Text(tr('{p1} / {p2} halaman ({p3} %)', {'p1': b.halamanKini.toString(), 'p2': b.halamanTotal.toString(), 'p3': ((b.progres! * 100).round()).toString()})),
                          ] else
                            Text(tr('Halaman tercatat: {p1}', {'p1': b.halamanKini.toString()})),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              OutlinedButton(
                                key: Key('tambah10_bacaan_${b.id}'),
                                onPressed: () => _tambahHalaman(b, 10),
                                child: Text(tr('+10 halaman')),
                              ),
                              OutlinedButton(
                                key: Key('ubah_bacaan_${b.id}'),
                                onPressed: () => _form(ada: b),
                                child: Text(tr('Ubah')),
                              ),
                              OutlinedButton(
                                key: Key('hapus_bacaan_${b.id}'),
                                onPressed: () => _hapus(b),
                                child: Text(tr('Hapus')),
                              ),
                              if ((b.nilai ?? 0) > 0) lencana('penilaian ${b.nilai}/5'),
                              if (b.jumlahTautan > 0)
                                lencana('${b.jumlahTautan} tautan'),
                            ],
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
