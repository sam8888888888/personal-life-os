/// Hub modul Pengetahuan (FR-118…FR-123).
///
/// Pintu masuk: ringkasan singkat tiap bagian + tombol menuju layarnya.
/// Semua angka di sini berasal dari catatan pengguna sendiri.
library;

import 'package:flutter/material.dart';
import 'package:phosphor_glyphs/phosphor_glyphs.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/laporan/pengetahuan_ringkas.dart';
import '../../core/laporan/ulangan_berkala.dart';
import '../../core/utils/waktu.dart';
import '../kesehatan/kartu_bagian.dart';
import 'provider_pengetahuan.dart';
import '../../core/utils/bahasa.dart';

/// Semua angka ringkas pengetahuan — satu provider (P3-6).
typedef RingkasanPengetahuan = ({
  RingkasCatatan? catatan,
  RingkasKeputusan? keputusan,
  RingkasUlangan? ulangan,
  RingkasBacaan? bacaan,
  RingkasPembelajaran? belajar,
  int jumlahTautan,
});

final ringkasanPengetahuanProvider = FutureProvider.autoDispose
    .family<RingkasanPengetahuan, DateTime>((ref, kini) async {
  final repo = ref.watch(pengetahuanRepoProvider);
  try {
    final catatan = await repo.daftarCatatan(termasukArsip: true);
    final keputusan = await repo.daftarKeputusan();
    final kartu = await repo.daftarKartu();
    final bacaan = await repo.daftarBacaan();
    final belajar = await repo.daftarPembelajaran();
    final tautan = await repo.daftarTautan();
    return (
      catatan: ringkasCatatan(catatan),
      keputusan: ringkasKeputusan(keputusan, acuan: kini),
      ulangan: ringkasUlangan(kartu, acuan: kini),
      bacaan: ringkasBacaan(bacaan, acuan: kini),
      belajar: ringkasPembelajaran(belajar, acuan: kini),
      jumlahTautan: tautan.length,
    );
  } catch (_) {
    // Sama seperti sebelumnya: gagal baca → angka nol, layar tetap terbuka.
    return (
      catatan: null,
      keputusan: null,
      ulangan: null,
      bacaan: null,
      belajar: null,
      jumlahTautan: 0,
    );
  }
});

class PengetahuanHubScreen extends ConsumerStatefulWidget {
  const PengetahuanHubScreen({super.key, this.jamSekarang});

  final DateTime Function()? jamSekarang;

  @override
  ConsumerState<PengetahuanHubScreen> createState() =>
      _PengetahuanHubScreenState();
}

class _PengetahuanHubScreenState extends ConsumerState<PengetahuanHubScreen> {
  /// "Sekarang" dihitung sekali supaya kunci provider tidak berubah tiap build.
  late final DateTime _kini = widget.jamSekarang?.call() ?? waktuSekarang();

  Widget _tombol(BuildContext c, String judul, String keterangan, String rute) => Card(
        child: ListTile(
          key: Key('pengetahuan_$rute'),
          title: Text(judul, style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(keterangan),
          trailing: const PhosphorDuotoneIcon(PhosphorIconsDuotone.caretRight),
          onTap: () => c.push(rute),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(ringkasanPengetahuanProvider(_kini));
    final r = async.value;
    final catatan = r?.catatan;
    final keputusan = r?.keputusan;
    final ulangan = r?.ulangan;
    final bacaan = r?.bacaan;
    final belajar = r?.belajar;
    final jumlahTautan = r?.jumlahTautan ?? 0;

    return Scaffold(
      appBar: AppBar(title: Text(tr('Pengetahuan'))),
      body: r == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(12),
              children: [
                KartuBagian(
                  judul: tr('Catatan & ide'),
                  ikon: PhosphorIconsDuotone.note,
                  anak: [Text(tr('{p1} catatan · {p2} disematkan · {p3} diarsipkan', {'p1': (catatan?.total ?? 0).toString(), 'p2': (catatan?.jumlahDisematkan ?? 0).toString(), 'p3': (catatan?.jumlahDiarsipkan ?? 0).toString()}))],
                ),
                KartuBagian(
                  judul: tr('Jurnal keputusan'),
                  ikon: PhosphorIconsDuotone.treeStructure,
                  anak: [Text(tr('{p1} keputusan · {p2} siap ditinjau', {'p1': (keputusan?.total ?? 0).toString(), 'p2': (keputusan?.menungguTinjauan ?? 0).toString()}))],
                ),
                KartuBagian(
                  judul: tr('Kartu ulangan'),
                  ikon: PhosphorIconsDuotone.swatches,
                  anak: [Text(tr('{p1} kartu · {p2} siap diulang hari ini', {'p1': (ulangan?.total ?? 0).toString(), 'p2': (ulangan?.jatuhTempo ?? 0).toString()}))],
                ),
                KartuBagian(
                  judul: tr('Buku & bacaan'),
                  ikon: PhosphorIconsDuotone.bookOpen,
                  anak: [Text(tr('{p1} sedang dibaca · {p2} selesai tahun ini', {'p1': (bacaan?.sedangDibaca.length ?? 0).toString(), 'p2': (bacaan?.selesaiTahunIni ?? 0).toString()}))],
                ),
                KartuBagian(
                  judul: tr('Pembelajaran'),
                  ikon: PhosphorIconsDuotone.graduationCap,
                  anak: [
                    Text(tr('{p1} menit 7 hari terakhir · topik terbanyak: {p2}', {'p1': (belajar?.menitRentang ?? 0).toString(), 'p2': (belajar?.topikTeratas ?? 'belum ada').toString()})),
                  ],
                ),
                KartuBagian(
                  judul: tr('Penghubung pengetahuan'),
                  ikon: PhosphorIconsDuotone.shareNetwork,
                  anak: [Text(tr('{p1} tautan antar butir', {'p1': jumlahTautan.toString()}))],
                ),
                const SizedBox(height: 8),
                _tombol(context, 'Catatan & ide',
                    'Tulis gagasan, rencana, kutipan, pelajaran', '/pengetahuan/catatan'),
                _tombol(context, 'Jurnal keputusan',
                    'Catat keputusan & tinjau hasilnya', '/pengetahuan/keputusan'),
                _tombol(context, 'Kartu ulangan',
                    'Pengulangan berkala dengan jadwal dari jawaban Anda',
                    '/pengetahuan/ulangan'),
                _tombol(context, 'Buku & bacaan',
                    'Halaman terbaca, status, dan penilaian sendiri',
                    '/pengetahuan/bacaan'),
                _tombol(context, 'Pembelajaran',
                    'Topik, sumber, dan menit belajar', '/pengetahuan/pembelajaran'),
                _tombol(context, 'Penghubung pengetahuan',
                    'Tautkan catatan ↔ keputusan ↔ bacaan ↔ kartu',
                    '/pengetahuan/tautan'),
              ],
            ),
    );
  }
}
