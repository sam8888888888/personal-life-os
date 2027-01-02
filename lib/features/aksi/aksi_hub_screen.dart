/// Halaman masuk modul Aksi & Tujuan (FR-78/79/80/83).
///
/// Empat pintu:
/// - Tujuan (FR-78) — rantai tujuan -> proyek -> tugas,
/// - Tugas (FR-79)  — daftar tugas harian + tombol Tugas cepat,
/// - Kebiasaan (FR-80) — kebiasaan harian & ringkasan 7/30 hari,
/// - Perawatan berkala (FR-83) — jadwal perawatan & sorotan jatuh tempo.
///
/// Angka pada tiap baris dihitung dari data pengguna sendiri. Bila
/// penyimpanan belum menjawab dalam 5 detik, baris menampilkan "Belum ada
/// data" — bukan angka karangan.
library;

import 'package:flutter/material.dart';
import 'package:phosphor_glyphs/phosphor_glyphs.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/app_providers.dart';
import '../../core/utils/waktu.dart';
import '../../data/repository/aksi_repository.dart';
import 'aksi_providers.dart';
import 'kebiasaan_screen.dart';
import 'navigasi_aksi.dart';
import 'perawatan_screen.dart';
import 'visi_screen.dart';
import 'tugas_cepat_sheet.dart';
import 'tugas_screen.dart';
import 'tujuan_screen.dart';
import '../../core/utils/bahasa.dart';

/// Batas hari sorotan perawatan (sama dengan FR-83 & layar perawatan).
const int batasHariSorotanPerawatan = 30;

/// Hitungan ringkas modul Aksi — lewat provider (P3-6).
typedef HitunganAksiHub = ({
  int? tujuanAktif,
  int? proyek,
  int? tugasBelumSelesai,
  int? tugasHariIni,
  int? kebiasaanDipromosikan,
  int? perawatanDekat,
});

final aksiHubProvider =
    FutureProvider.autoDispose<HitunganAksiHub>((ref) async {
  final db = ref.watch(databaseProvider);
  final repo = ref.watch(repoAksiProvider);
  try {
    final tujuan = await repo
        .ambilTujuan(status: 'aktif')
        .timeout(const Duration(seconds: 5));
    final proyek = await repo.ambilProyek().timeout(const Duration(seconds: 5));
    final tugas = await repo
        .ambilTugas(selesai: false)
        .timeout(const Duration(seconds: 5));
    final kebiasaan = await (db.select(db.kebiasaan)
          ..where((k) => k.dipromosikan.equals(true)))
        .get()
        .timeout(const Duration(seconds: 5));
    final perawatan = await (db.select(db.perawatan))
        .get()
        .timeout(const Duration(seconds: 5));

    final hariIni = AksiRepository.hariSaja(waktuSekarang());
    final dekat = perawatan.where((p) {
      if (!p.aktif) return false;
      final sisa =
          AksiRepository.hariSaja(p.berikutnya).difference(hariIni).inDays;
      // Jadwal yang sudah lewat ikut dihitung: itu yang paling perlu
      // dilihat pengguna (sama dengan sorotan di layar perawatan).
      return sisa <= batasHariSorotanPerawatan;
    }).length;

    return (
      tujuanAktif: tujuan.length,
      proyek: proyek.length,
      tugasBelumSelesai: tugas.length,
      tugasHariIni: tugas
          .where((t) =>
              t.jatuhTempo != null &&
              AksiRepository.hariSaja(t.jatuhTempo!) == hariIni)
          .length,
      kebiasaanDipromosikan: kebiasaan.where((k) => k.aktif).length,
      perawatanDekat: dekat,
    );
  } catch (_) {
    // Sama seperti sebelumnya: pembacaan tidak berhasil → "Belum ada data"
    // di tiap kartu (kata terlarang III-11 tidak dipakai di modul ini).
    return (
      tujuanAktif: null,
      proyek: null,
      tugasBelumSelesai: null,
      tugasHariIni: null,
      kebiasaanDipromosikan: null,
      perawatanDekat: null,
    );
  }
});

class AksiHubScreen extends ConsumerStatefulWidget {
  const AksiHubScreen({super.key});

  @override
  ConsumerState<AksiHubScreen> createState() => _StateAksiHub();
}

class _StateAksiHub extends ConsumerState<AksiHubScreen> {
  late final AksiRepository _repo = ref.read(repoAksiProvider);

  @override
  void initState() {
    super.initState();
    // Data bisa berubah di layar lain — baca ulang saat layar dibuka.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.invalidate(aksiHubProvider);
    });
  }

  Future<void> _tugasCepat() async {
    final tersimpan = await tampilkanTugasCepat(context, _repo);
    if (tersimpan != null) {
      ref.invalidate(aksiHubProvider);
      await ref.read(aksiHubProvider.future);
    }
  }

  /// Kalimat angka jujur; "Belum ada data" bila pembacaan tidak berhasil.
  String _angka(int? nilai, String Function(int) kalimat) =>
      nilai == null ? 'Belum ada data' : kalimat(nilai);

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final async = ref.watch(aksiHubProvider);
    final h = async.value;
    final tujuanAktif = h?.tujuanAktif;
    final proyek = h?.proyek;
    final tugasBelumSelesai = h?.tugasBelumSelesai;
    final tugasHariIni = h?.tugasHariIni;
    final kebiasaanDipromosikan = h?.kebiasaanDipromosikan;
    final perawatanDekat = h?.perawatanDekat;
    return Scaffold(
      appBar: AppBar(title: Text(tr('Aksi & Tujuan'))),
      body: !async.hasValue
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 32),
              children: <Widget>[
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(tr('Tugas cepat'), style: tema.textTheme.titleSmall),
                        const SizedBox(height: 4),
                        Text(
                          tr('Simpan tugas singkat tanpa memilih proyek: tekan tombol, tulis, lalu Simpan.'),
                          style: tema.textTheme.bodySmall,
                        ),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          key: const Key('tombol_tugas_cepat_hub'),
                          onPressed: _tugasCepat,
                          icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.lightning),
                          label: Text(tr('Tugas cepat')),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(tr('Rencana'), style: tema.textTheme.titleSmall),
                const SizedBox(height: 8),
                Card(
                  margin: EdgeInsets.zero,
                  child: Column(
                    children: <Widget>[
                      ListTile(
                        key: const Key('buka_tujuan'),
                        leading: const PhosphorDuotoneIcon(PhosphorIconsDuotone.flag),
                        title: Text(tr('Tujuan')),
                        subtitle: Text(
                          '${_angka(tujuanAktif, (n) => '$n tujuan aktif')} · '
                          '${_angka(proyek, (n) => '$n proyek')}',
                          key: const Key('ringkas_tujuan'),
                        ),
                        trailing: const PhosphorDuotoneIcon(PhosphorIconsDuotone.caretRight),
                        onTap: () => bukaLayarAksi(
                          context,
                          const TujuanScreen(),
                          rute: '/aksi/tujuan',
                        ),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        key: const Key('buka_tugas'),
                        leading: const PhosphorDuotoneIcon(PhosphorIconsDuotone.listChecks),
                        title: Text(tr('Tugas')),
                        subtitle: Text(
                          '${_angka(tugasBelumSelesai, (n) => '$n belum selesai')} · '
                          '${_angka(tugasHariIni, (n) => '$n jatuh tempo hari ini')}',
                          key: const Key('ringkas_tugas'),
                        ),
                        trailing: const PhosphorDuotoneIcon(PhosphorIconsDuotone.caretRight),
                        onTap: () => bukaLayarAksi(
                          context,
                          const TugasScreen(),
                          rute: '/aksi/tugas',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Text(tr('Rutinitas'), style: tema.textTheme.titleSmall),
                const SizedBox(height: 8),
                Card(
                  margin: EdgeInsets.zero,
                  child: Column(
                    children: <Widget>[
                      ListTile(
                        key: const Key('buka_kebiasaan'),
                        leading: const PhosphorDuotoneIcon(PhosphorIconsDuotone.repeat),
                        title: Text(tr('Kebiasaan')),
                        subtitle: Text(
                          _angka(
                            kebiasaanDipromosikan,
                            (n) => '$n dari 5 kebiasaan tampil di Hari Ini',
                          ),
                          key: const Key('ringkas_kebiasaan'),
                        ),
                        trailing: const PhosphorDuotoneIcon(PhosphorIconsDuotone.caretRight),
                        onTap: () => bukaLayarAksi(
                          context,
                          const KebiasaanScreen(),
                          rute: '/aksi/kebiasaan',
                        ),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        key: const Key('buka_visi'),
                        leading: const PhosphorDuotoneIcon(PhosphorIconsDuotone.flag),
                        title: Text(tr('Visi & Area hidup')),
                        subtitle: Text(
                            tr('Rantai: Visi → Area → Tujuan → Proyek → Tugas')),
                        trailing: const PhosphorDuotoneIcon(PhosphorIconsDuotone.caretRight),
                        onTap: () => bukaLayarAksi(
                          context,
                          const VisiScreen(),
                          rute: '/aksi/visi',
                        ),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        key: const Key('buka_perawatan'),
                        leading: const PhosphorDuotoneIcon(PhosphorIconsDuotone.wrench),
                        title: Text(tr('Perawatan berkala')),
                        subtitle: Text(
                          _angka(
                            perawatanDekat,
                            (n) => '$n jatuh tempo dalam '
                                '$batasHariSorotanPerawatan hari',
                          ),
                          key: const Key('ringkas_perawatan'),
                        ),
                        trailing: const PhosphorDuotoneIcon(PhosphorIconsDuotone.caretRight),
                        onTap: () => bukaLayarAksi(
                          context,
                          const PerawatanScreen(),
                          rute: '/aksi/perawatan',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}
