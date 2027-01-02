/// FR-116 — Laporan kesehatan bulanan.
///
/// Isi: ringkasan satu bulan dari catatan sendiri (berat, tekanan darah, tidur,
/// air, aktivitas, suasana hati, makan), plus tombol menyalin teksnya.
/// Semua bagian menyebutkan berapa data yang jadi dasar hitungannya.
library;

import 'package:flutter/material.dart';
import 'package:phosphor_glyphs/phosphor_glyphs.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/laporan/laporan_kesehatan_bulanan.dart';
import '../../core/utils/tanggal_utils.dart';
import '../../core/utils/waktu.dart';
import '../pengetahuan/komponen_pengetahuan.dart';
import '../pengetahuan/provider_pengetahuan.dart';
import 'kartu_bagian.dart';
import 'provider_kesehatan.dart';
import '../../core/theme/app_tema.dart';
import '../../core/utils/bahasa.dart';

/// Laporan bulanan + daftar bulan tersedia — lewat provider (P3-6).
typedef HasilLaporanBulanan = ({
  List<DateTime> pilihan,
  DateTime bulan,
  LaporanKesehatanBulanan? laporan,
});

final laporanKesehatanBulananProvider = FutureProvider.autoDispose
    .family<HasilLaporanBulanan, ({DateTime kini, DateTime? bulan})>(
        (ref, p) async {
  final sehat = ref.watch(kesehatanRepoProvider);
  final ringkas = ref.watch(kesehatanRingkasRepoProvider);
  final kini = p.kini;
  try {
    final berat = await sehat.riwayatUkuran('berat', hari: 400, sampai: kini);
    final sistolik =
        await sehat.riwayatUkuran('sistolik', hari: 400, sampai: kini);
    final tidur = await sehat.riwayatTidur(hari: 400, sampai: kini);
    final air = await sehat.riwayatAirHarian(hari: 400, sampai: kini);
    final makan = await ringkas.daftarMakan(sampai: kini, hari: 400);
    final suasana = await ringkas.daftarSuasana(sampai: kini, hari: 400);
    final targetAir = await sehat.targetAirMl();

    final semuaHari = <DateTime>[
      ...berat.map((e) => e.tanggal),
      ...sistolik.map((e) => e.tanggal),
      ...tidur.map((e) => e.tanggal),
      ...air.where((e) => e.totalMl > 0).map((e) => e.tanggal),
      ...makan.map((e) => e.waktu),
      ...suasana.map((e) => e.waktu),
    ];
    final tersedia = bulanTersedia(semuaHari);
    final bulan = p.bulan == null || p.bulan!.year == 2000
        ? (tersedia.isEmpty ? DateTime(kini.year, kini.month) : tersedia.first)
        : p.bulan!;

    final dalamBulan = semuaHari
        .where((d) => d.year == bulan.year && d.month == bulan.month)
        .length;

    final laporan = susunLaporanBulanan(
      BahanLaporanBulanan(
        bulan: bulan,
        berat: [for (final b in berat) TitikBulanan(b.tanggal, b.nilai)],
        sistolik: [for (final s in sistolik) TitikBulanan(s.tanggal, s.nilai)],
        tidurJam: [
          for (final t in tidur) TitikBulanan(t.tanggal, t.durasiMenit / 60),
        ],
        airMl: [
          for (final a in air)
            if (a.totalMl > 0) TitikBulanan(a.tanggal, a.totalMl.toDouble()),
        ],
        menitAktivitas: const <TitikBulanan>[],
        suasana: [
          for (final s in suasana) TitikBulanan(s.waktu, s.skor.toDouble()),
        ],
        jumlahCatatanMakan: makan
            .where((m) => m.waktu.year == bulan.year && m.waktu.month == bulan.month)
            .length,
        jumlahCatatanKesehatan: dalamBulan,
        jumlahJanji: 0,
        jumlahHariMinumObat: 0,
        targetAirMl: targetAir.toDouble(),
      ),
    );
    return (pilihan: tersedia, bulan: bulan, laporan: laporan);
  } catch (_) {
    // Sama seperti sebelumnya: pembacaan tidak berhasil → layar kosong.
    return (
      pilihan: const <DateTime>[],
      bulan: DateTime(kini.year, kini.month),
      laporan: null,
    );
  }
});

class LaporanKesehatanBulananScreen extends ConsumerStatefulWidget {
  const LaporanKesehatanBulananScreen({super.key, this.jamSekarang});

  final DateTime Function()? jamSekarang;

  @override
  ConsumerState<LaporanKesehatanBulananScreen> createState() =>
      _LaporanKesehatanBulananScreenState();
}

class _LaporanKesehatanBulananScreenState extends ConsumerState<LaporanKesehatanBulananScreen> {
  DateTime? _bulan;

  /// "Sekarang" dihitung sekali supaya kunci provider tidak berubah tiap build.
  late final DateTime _kini = widget.jamSekarang?.call() ?? waktuSekarang();

  @override
  void initState() {
    super.initState();
    // Catatan bisa berubah di layar lain — baca ulang saat layar dibuka.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.invalidate(laporanKesehatanBulananProvider);
    });
  }

  String _teksLengkap(LaporanKesehatanBulanan l) {
    final b = StringBuffer();
    b.writeln('Laporan kesehatan ${l.judulBulan}');
    b.writeln('Hari ada catatan: ${l.hariAdaCatatan} dari ${l.jumlahHari}');
    for (final bagian in l.bagian) {
      b.writeln('');
      b.writeln('${bagian.judul} (${bagian.jumlahData} data)');
      for (final baris in bagian.baris) {
        b.writeln('- $baris');
      }
    }
    b.writeln('');
    b.writeln('Catatan: laporan ini dihitung dari apa yang saya catat sendiri, '
        'bukan hasil pemeriksaan medis.');
    return b.toString();
  }

  @override
  Widget build(BuildContext context) {
    final async =
        ref.watch(laporanKesehatanBulananProvider((kini: _kini, bulan: _bulan)));
    final h = async.value;
    final pilihan = h?.pilihan ?? const <DateTime>[];
    final bulan = h?.bulan ?? DateTime(_kini.year, _kini.month);
    final l = h?.laporan;
    return Scaffold(
      appBar: AppBar(title: Text(tr('Laporan bulanan'))),
      body: !async.hasValue
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(12),
              children: [
                if (pilihan.isNotEmpty)
                  KartuBagian(
                    judul: tr('Pilih bulan'),
                    ikon: PhosphorIconsDuotone.calendarBlank,
                    anak: [
                      DropdownButtonFormField<DateTime>(style: AppTema.gayaIsiIsian, 
                        key: const Key('pilih_bulan'),
                        initialValue: bulan,
                        items: [
                          for (final b in pilihan)
                            DropdownMenuItem(
                              value: b,
                              child: Text(fmtBulanAman(b)),
                            ),
                        ],
                        onChanged: (v) {
                          if (v == null) return;
                          setState(() => _bulan = v);
                        },
                      ),
                    ],
                  ),
                if (l == null)
                  kartuKosong('Belum ada catatan',
                      petunjuk: 'Laporan dibentuk dari catatan kesehatan Anda. '
                          'Mulai catat berat, tidur, air, atau suasana hati.')
                else ...[
                  KartuBagian(
                    judul: l.judulBulan,
                    ikon: PhosphorIconsDuotone.fileText,
                    anak: [
                      Text(tr('Hari ada catatan: {p1} dari {p2} hari', {'p1': l.hariAdaCatatan.toString(), 'p2': l.jumlahHari.toString()})),
                      const SizedBox(height: 4),
                      Text(tr('Angka di bawah ini dihitung dari catatan Anda sendiri — bukan hasil pemeriksaan medis.')),
                    ],
                  ),
                  for (final bagian in l.bagian)
                    Card(
                      key: Key('bagian_${bagian.judul}'),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(bagian.judul,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700)),
                            Text(tr('{p1} data', {'p1': bagian.jumlahData.toString()})),
                            const SizedBox(height: 6),
                            for (final baris in bagian.baris) Text('• $baris'),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    key: const Key('salin_laporan_bulanan'),
                    onPressed: () async {
                      await Clipboard.setData(
                          ClipboardData(text: _teksLengkap(l)));
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(tr('Teks laporan disalin')),
                          duration: Duration(seconds: 2),
                        ),
                      );
                    },
                    icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.copy),
                    label: Text(tr('Salin teks laporan')),
                  ),
                ],
              ],
            ),
    );
  }
}
