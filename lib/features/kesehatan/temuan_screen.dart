/// FR-113 — Temuan & pola dari catatan kesehatan sendiri.
///
/// Isi: menghitung pola dari angka yang SUDAH dicatat pengguna (berat, tekanan
/// darah, tidur, air, suasana hati) dan menampilkannya sebagai bahan
/// pertimbangan. Bukan diagnosis, bukan nasihat medis — setiap temuan
/// menyertakan angka pendukungnya supaya bisa diperiksa sendiri.
library;

import 'package:flutter/material.dart';
import 'package:phosphor_glyphs/phosphor_glyphs.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/laporan/temuan_kesehatan.dart';
import '../../core/utils/waktu.dart';
import '../pengetahuan/komponen_pengetahuan.dart';
import '../pengetahuan/provider_pengetahuan.dart';
import 'kartu_bagian.dart';
import 'provider_kesehatan.dart';
import '../../core/utils/bahasa.dart';

/// Hasil temuan + jumlah titik data — satu provider (P3-6).
typedef HasilTemuanKesehatan = ({List<TemuanKesehatan> temuan, int titikData});

final temuanKesehatanProvider = FutureProvider.autoDispose
    .family<HasilTemuanKesehatan, DateTime>((ref, kini) async {
  try {
    final sehat = ref.watch(kesehatanRepoProvider);
    final ringkas = ref.watch(kesehatanRingkasRepoProvider);
    final berat = await sehat.riwayatUkuran('berat', hari: 120, sampai: kini);
    final sistolik = await sehat.riwayatUkuran('sistolik', hari: 120, sampai: kini);
    final tidur = await sehat.riwayatTidur(hari: 30, sampai: kini);
    final air = await sehat.riwayatAirHarian(hari: 30, sampai: kini);
    final targetAir = await sehat.targetAirMl();
    final suasana = await ringkas.daftarSuasana(sampai: kini, hari: 60);

    final semuaTanggal = <DateTime>[
      ...berat.map((e) => e.tanggal),
      ...sistolik.map((e) => e.tanggal),
      ...tidur.map((e) => e.tanggal),
      ...air.where((e) => e.totalMl > 0).map((e) => e.tanggal),
      ...suasana.map((e) => e.waktu),
    ]..sort();

    final bahan = BahanTemuan(
      berat: [for (final b in berat) TitikAngka(b.nilai, b.tanggal)],
      sistolik: [for (final s in sistolik) TitikAngka(s.nilai, s.tanggal)],
      tidurJam: [for (final t in tidur) TitikHari(t.durasiMenit / 60, t.tanggal)],
      airMl: [
        for (final a in air)
          if (a.totalMl > 0) TitikHari(a.totalMl.toDouble(), a.tanggal),
      ],
      targetAirMl: targetAir.toDouble(),
      suasana: [for (final s in suasana) TitikHari(s.skor.toDouble(), s.waktu)],
      menitAktivitas: const <TitikHari>[],
      obatTerlewatHari: 0,
      hariTerakhirCatat: semuaTanggal.isEmpty ? null : semuaTanggal.last,
    );
    return (
      temuan: cariTemuan(bahan, acuan: kini),
      titikData: bahan.berat.length +
          bahan.sistolik.length +
          bahan.tidurJam.length +
          bahan.airMl.length +
          bahan.suasana.length,
    );
  } catch (_) {
    // Sama seperti sebelumnya: gagal baca → layar menampilkan keadaan kosong.
    return (temuan: const <TemuanKesehatan>[], titikData: 0);
  }
});

class TemuanKesehatanScreen extends ConsumerStatefulWidget {
  const TemuanKesehatanScreen({super.key, this.jamSekarang});

  final DateTime Function()? jamSekarang;

  @override
  ConsumerState<TemuanKesehatanScreen> createState() => _TemuanKesehatanScreenState();
}

class _TemuanKesehatanScreenState extends ConsumerState<TemuanKesehatanScreen> {
  late final DateTime _kini = widget.jamSekarang?.call() ?? waktuSekarang();

  Color _warna(TingkatTemuan t) => switch (t) {
        TingkatTemuan.perhatikan => const Color(0xFFB5451B),
        TingkatTemuan.catat => const Color(0xFF3D6DB5),
      };

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(temuanKesehatanProvider(_kini));
    final r = async.value;
    final temuan = r?.temuan ?? const <TemuanKesehatan>[];
    final titikData = r?.titikData ?? 0;

    return Scaffold(
      appBar: AppBar(title: Text(tr('Temuan dari catatan Anda'))),
      body: r == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(12),
              children: [
                KartuBagian(
                  judul: tr('Cara membaca halaman ini'),
                  ikon: PhosphorIconsDuotone.info,
                  anak: [
                    Text(tr('Temuan dihitung dari {p1} angka yang Anda catat sendiri (120 hari terakhir untuk berat & tekanan darah, 30 hari untuk tidur & air, 60 hari untuk suasana hati).', {'p1': titikData.toString()})),
                    const SizedBox(height: 4),
                    Text(
                      tr('Ini BUKAN diagnosis dan bukan nasihat medis. Angka pendukung selalu ditampilkan supaya Anda bisa memeriksa sendiri, dan keputusan tetap di tangan Anda.'),
                    ),
                  ],
                ),
                if (temuan.isEmpty)
                  kartuKosong('Belum ada pola yang perlu ditampilkan',
                      petunjuk: 'Makin banyak yang dicatat, makin banyak yang '
                          'bisa dihitung. Tidak ada temuan juga berarti tidak ada '
                          'yang menonjol dari catatan saat ini.')
                else
                  for (final t in temuan)
                    Card(
                      key: Key('temuan_${t.jenis}_${t.judul}'),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(t.judul,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w700)),
                                ),
                                lencana(t.tingkat == TingkatTemuan.perhatikan
                                    ? 'perlu diperhatikan'
                                    : 'sekadar catatan'),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(t.angka,
                                style: TextStyle(
                                    color: _warna(t.tingkat),
                                    fontWeight: FontWeight.w700)),
                            const SizedBox(height: 4),
                            Text(t.penjelasan),
                          ],
                        ),
                      ),
                    ),
              ],
            ),
    );
  }
}
