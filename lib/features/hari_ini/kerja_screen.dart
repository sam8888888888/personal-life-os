/// Tab Kerja (V1.5 tipis) — agenda 7 hari ke depan + keadaan kosong jujur.
///
/// Sumber agenda V1.5 = tabel tagihan/dokumen yang sudah ada (FR-65). Modul
/// Tugas & Goal (FR-78/79, V2) sudah tersedia di layar Aksi & Tujuan, jadi
/// bagian bawah tab ini menampilkan tugas yang belum selesai beserta pintunya.
///
/// Gaya: desain baru (panduan 27 Des 2026 §6 Kerja) — kepala biru, kotak ikon
/// 40 untuk baris agenda.
library;

import 'package:flutter/material.dart';
import 'package:personal_life_os/core/utils/waktu.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_glyphs/phosphor_glyphs.dart';

import '../../core/hari_ini/penyusun_hari_ini.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/app_tema.dart';
import '../../core/theme/editorial.dart';
import '../../core/utils/tanggal_utils.dart';
import '../../data/database/database.dart';
import '../../data/repository/aksi_repository.dart';
import '../aksi/aksi_providers.dart';
import 'pemetaan_tagihan.dart';
import 'warna_tingkat.dart';
import '../../core/utils/bahasa.dart';

class KerjaScreen extends ConsumerStatefulWidget {
  const KerjaScreen({super.key, this.jamSekarang});

  /// Jam uji; dianggap tanggal sipil perangkat.
  final DateTime Function()? jamSekarang;

  @override
  ConsumerState<KerjaScreen> createState() => _KerjaScreenState();
}

class _KerjaScreenState extends ConsumerState<KerjaScreen> {
  DateTime get _sekarang => widget.jamSekarang?.call() ?? waktuSekarang();

  /// Tugas yang belum selesai (FR-78/79). Dibaca sekali, bukan tiap build.
  late final Future<List<BarisTugas>> _tugas = ref
      .read(repoAksiProvider)
      .ambilTugas(selesai: false)
      .timeout(const Duration(seconds: 5));

  int? _jumlahTugas;

  @override
  void initState() {
    super.initState();
    _tugas.then((List<BarisTugas> d) {
      if (!mounted) return;
      setState(() => _jumlahTugas = d.length);
    }).catchError((Object _) {
      // Gagal membaca tugas tidak mengubah kepala; daftar tetap menampilkan galat.
    });
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final tagihan = petaDaftarTagihan(
        ref.watch(semuaTagihanProvider).value ?? const <TagihanData>[]);
    final butir = tagihanTujuhHari(tagihan, _sekarang);

    final ringkas = _jumlahTugas == null
        ? '${butir.length} agenda dalam 7 hari'
        : '${butir.length} agenda dalam 7 hari · '
            '$_jumlahTugas tugas belum selesai';

    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: <Widget>[
          KepalaLayar(
            judul: tr('Kerja'),
            ukuranJudul: 32,
            keterangan: ringkas,
            warna: WarnaMenu.biru,
            ikonSamar: PhosphorIconsDuotone.briefcase,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                JudulBagian(tr('Agenda 7 hari ke depan')),
                Text(
                  tr('Sumber agenda saat ini: tagihan & dokumen Anda.'),
                  style: AppTema.isi(ukuran: 11.5, warna: AppTema.tintaRedup),
                ),
                const SizedBox(height: 10),
                if (butir.isEmpty)
                  const _Kosong('Belum ada agenda 7 hari ke depan')
                else
                  for (final b in butir)
                    Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap:
                            b.rute == null ? null : () => context.push(b.rute!),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            children: <Widget>[
                              KotakIkon(
                                ikon: ikonButirDuo(b.jenis),
                                warna: pasanganTingkat(b.tingkat),
                                ukuran: 40,
                                ukuranIkon: 22,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      b.judul,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTema.isi(
                                          ukuran: 14,
                                          tebal: FontWeight.w700,
                                          warna: AppTema.tinta),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      b.waktu == null
                                          ? b.alasan
                                          : '${fmtTanggalAman(b.waktu!)} · ${b.alasan}',
                                      maxLines: 2,
                                      style: AppTema.isi(
                                          ukuran: 11.5,
                                          warna: AppTema.tintaRedup),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 6),
                              IkonDuo(PhosphorIconsDuotone.caretRight,
                                  ukuran: 16,
                                  warna: tema.colorScheme.onSurfaceVariant,
                                  opasitasKedua: 0.25),
                            ],
                          ),
                        ),
                      ),
                    ),
                const SizedBox(height: 8),
                JudulBagian(tr('Tugas & Goal')),
                FutureBuilder<List<BarisTugas>>(
                  future: _tugas,
                  builder: (context, snap) {
                    if (snap.connectionState != ConnectionState.done) {
                      return const _Kosong('Membaca tugas…');
                    }
                    if (snap.hasError) {
                      return _Kosong('Tugas belum bisa dibaca: ${snap.error}');
                    }
                    final daftar = snap.data ?? const <BarisTugas>[];
                    if (daftar.isEmpty) {
                      return const _Kosong(
                          'Belum ada tugas tersimpan. Buka Aksi & Tujuan untuk '
                          'menambah tugas atau tujuan.');
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        _Kosong('${daftar.length} tugas belum selesai'),
                        for (final t in daftar.take(4))
                          Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: Row(
                              children: <Widget>[
                                KotakIkon(
                                  ikon: PhosphorIconsDuotone.checkCircle,
                                  warna: WarnaMenu.oranye,
                                  ukuran: 40,
                                  ukuranIkon: 22,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        t.nama,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTema.isi(
                                            ukuran: 14,
                                            tebal: FontWeight.w700),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(t.prioritas,
                                          style: AppTema.isi(
                                              ukuran: 11.5,
                                              warna: AppTema.tintaRedup)),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 16),
                BarisMenu(
                  kunci: const Key('buka_aksi_kerja'),
                  judul: tr('Buka Aksi & Tujuan'),
                  keterangan: tr('Tugas, tujuan, kebiasaan & perawatan'),
                  ikon: PhosphorIconsDuotone.target,
                  warna: WarnaMenu.nila,
                  onTap: () => context.push('/aksi'),
                ),
                const SizedBox(height: 112),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Kosong extends StatelessWidget {
  const _Kosong(this.teks);

  final String teks;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: tema.colorScheme.outlineVariant),
      ),
      child: Text(teks,
          style: AppTema.isi(ukuran: 12.5, warna: AppTema.tintaRedup)),
    );
  }
}
