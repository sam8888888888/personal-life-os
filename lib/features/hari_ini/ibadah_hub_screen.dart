/// Tab Ibadah (V1.5 + V2) — SATU pintu masuk modul ibadah.
///
/// Ini satu-satunya berkas hub ibadah: kartu V1 (jadwal, pelacakan, rekap,
/// kalender, pengingat) + kartu V2 (Ramadan FR-91, Puasa FR-92, Quran FR-93,
/// Dzikir FR-95, Muhasabah FR-100). Jangan membuat hub kedua di tempat lain.
///
/// Gaya: desain baru (panduan 27 Des 2026 §6 Ibadah). "Sholat berikutnya" hanya
/// tampil bila bisa dihitung dari setelan jadwal yang tersimpan — tidak pernah
/// memakai jam contoh.
library;

import 'package:flutter/material.dart';
import 'package:personal_life_os/core/utils/waktu.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_glyphs/phosphor_glyphs.dart';

import '../../core/ibadah/model_sholat.dart';
import '../../core/ibadah/penghitung_sholat.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/app_tema.dart';
import '../../core/theme/editorial.dart';
import '../ibadah/pengaturan_ibadah.dart';
import '../../core/utils/bahasa.dart';

class IbadahHubScreen extends ConsumerStatefulWidget {
  const IbadahHubScreen({super.key, this.jamSekarang});

  final DateTime Function()? jamSekarang;

  @override
  ConsumerState<IbadahHubScreen> createState() => _IbadahHubScreenState();
}

class _IbadahHubScreenState extends ConsumerState<IbadahHubScreen> {
  /// Teks jam berikutnya (mis. "11.34") + nama waktunya, atau null bila belum
  /// bisa dihitung. Tidak pernah berisi angka contoh.
  String? _jamBerikutnya;
  String? _namaBerikutnya;

  DateTime get _sekarang => widget.jamSekarang?.call() ?? waktuSekarang();

  @override
  void initState() {
    super.initState();
    _hitungBerikutnya();
  }

  Future<void> _hitungBerikutnya() async {
    try {
      final s = PengaturanIbadah.dariRepository(ref.read(pengaturanRepoProvider));
      final kota = await s.kota().timeout(const Duration(seconds: 5));
      final metode = await s.metode().timeout(const Duration(seconds: 5));
      final hanafi = await s.asharHanafi().timeout(const Duration(seconds: 5));
      final ihtiyati =
          await s.ihtiyatiMenit().timeout(const Duration(seconds: 5));
      final jadwal = hitungRentang(
        kota: kota,
        tanggalMulai: _sekarang,
        jumlahHari: 2,
        metode: metode,
        asharHanafi: hanafi,
        koreksiMenit: <WaktuSholat, int>{
          for (final w in WaktuSholat.values) w: ihtiyati,
        },
      );
      final berikut = cariWaktuBerikutnya(jadwal: jadwal, sekarang: _sekarang);
      if (berikut == null || !mounted) return;
      final dinding = berikut.instan.add(Duration(hours: kota.zona.offsetJam));
      final jam = '${dinding.hour.toString().padLeft(2, '0')}.'
          '${dinding.minute.toString().padLeft(2, '0')}';
      setState(() {
        _jamBerikutnya = jam;
        _namaBerikutnya = berikut.waktu.label;
      });
    } catch (_) {
      // Tanpa data: bagian "Sholat berikutnya" disembunyikan (panduan §6).
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: <Widget>[
          KepalaLayar(
            judul: tr('Ibadah'),
            keterangan: _jamBerikutnya == null
                ? null
                : 'Sholat berikutnya',
            ikonSamar: PhosphorIconsDuotone.mosque,
            anak: _jamBerikutnya == null
                ? null
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: <Widget>[
                      Text(_jamBerikutnya!,
                          style: AppTema.judul(
                              ukuran: 53, warna: Colors.white)),
                      const SizedBox(width: 12),
                      Flexible(
                        child: Text(
                          _namaBerikutnya ?? '',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTema.isi(
                            ukuran: 15,
                            tebal: FontWeight.w600,
                            warna: AppTema.emasDiZamrud,
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _KisiPintas(
                  kotak: <Widget>[
                    KotakPintas(
                      kunci: const Key('buka_quran'),
                      judul: tr('Quran'),
                      ikon: PhosphorIconsDuotone.bookOpen,
                      warna: WarnaMenu.hijau,
                      onTap: () => context.push('/ibadah/quran'),
                    ),
                    KotakPintas(
                      kunci: const Key('buka_zakat'),
                      judul: tr('Zakat & sedekah'),
                      ikon: PhosphorIconsDuotone.handHeart,
                      warna: WarnaMenu.oranye,
                      onTap: () => context.push('/ibadah/zakat'),
                    ),
                    KotakPintas(
                      kunci: const Key('buka_kiblat'),
                      judul: tr('Arah kiblat & masjid terdekat'),
                      ikon: PhosphorIconsDuotone.compass,
                      warna: WarnaMenu.ungu,
                      onTap: () => context.push('/ibadah/kiblat'),
                    ),
                    KotakPintas(
                      judul: tr('Kalender Hijriah'),
                      ikon: PhosphorIconsDuotone.moonStars,
                      warna: WarnaMenu.biru,
                      onTap: () => context.push('/ibadah/kalender-hijriah'),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: tema.colorScheme.outlineVariant),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: <Widget>[
                      BarisMenu(
                        judul: tr('Jadwal sholat'),
                        keterangan:
                            tr('48 kota · metode Kemenag/MWL · koreksi menit'),
                        ikon: PhosphorIconsDuotone.clock,
                        warna: WarnaMenu.teal,
                        latarKartu: false,
                        onTap: () => context.push('/ibadah/jadwal-sholat'),
                      ),
                      BarisMenu(
                        judul: tr('Pelacakan 5 waktu'),
                        keterangan: tr('Catatan pribadi, tanpa penilaian'),
                        ikon: PhosphorIconsDuotone.checkCircle,
                        warna: WarnaMenu.hijau,
                        latarKartu: false,
                        onTap: () => context.push('/ibadah/pelacakan'),
                      ),
                      BarisMenu(
                        judul: tr('Riwayat & konsistensi'),
                        keterangan:
                            tr('Rekap 7/30 hari, memakai kata "tercatat"'),
                        ikon: PhosphorIconsDuotone.chartBar,
                        warna: WarnaMenu.biru,
                        latarKartu: false,
                        onTap: () => context.push('/ibadah/rekap'),
                      ),
                      BarisMenu(
                        kunci: const Key('buka_pengingat_ibadah'),
                        judul: tr('Ringkasan pagi & pengingat sholat'),
                        keterangan:
                            tr('Satu ringkasan sehari · pengingat 5 waktu'),
                        ikon: PhosphorIconsDuotone.bellRinging,
                        warna: WarnaMenu.oranye,
                        latarKartu: false,
                        onTap: () => context.push('/ibadah/pengingat'),
                      ),
                      BarisMenu(
                        kunci: const Key('buka_ramadan'),
                        judul: tr('Ramadan'),
                        keterangan:
                            tr('Imsak, iftar, hitungan hari · menurut hitungan aplikasi'),
                        ikon: PhosphorIconsDuotone.moon,
                        warna: WarnaMenu.ungu,
                        latarKartu: false,
                        onTap: () => context.push('/ibadah/ramadan'),
                      ),
                      BarisMenu(
                        kunci: const Key('buka_puasa'),
                        judul: tr('Puasa'),
                        keterangan:
                            tr('Ramadan, Senin-Kamis, Ayyamul Bidh, qadha · tanpa penilaian'),
                        ikon: PhosphorIconsDuotone.calendarCheck,
                        warna: WarnaMenu.pink,
                        latarKartu: false,
                        onTap: () => context.push('/ibadah/puasa'),
                      ),
                      BarisMenu(
                        kunci: const Key('buka_hifz'),
                        judul: tr('Hafalan (hifz)'),
                        keterangan:
                            tr('Per juz/surah · baru, murajaah, perlu diulang'),
                        ikon: PhosphorIconsDuotone.brain,
                        warna: WarnaMenu.nila,
                        latarKartu: false,
                        onTap: () => context.push('/ibadah/hifz'),
                      ),
                      BarisMenu(
                        kunci: const Key('buka_rencana_ibadah'),
                        judul: tr('Rencana Haji & Umrah'),
                        keterangan: tr('Target dana + daftar persiapan dokumen'),
                        ikon: PhosphorIconsDuotone.airplaneTilt,
                        warna: WarnaMenu.emas,
                        latarKartu: false,
                        onTap: () => context.push('/ibadah/rencana'),
                      ),
                      BarisMenu(
                        kunci: const Key('buka_dzikir'),
                        judul: tr('Dzikir & doa'),
                        keterangan:
                            tr('Penghitung per sesi · target diatur sendiri'),
                        ikon: PhosphorIconsDuotone.sparkle,
                        warna: WarnaMenu.teal,
                        latarKartu: false,
                        onTap: () => context.push('/ibadah/dzikir'),
                      ),
                      BarisMenu(
                        kunci: const Key('buka_muhasabah'),
                        judul: tr('Muhasabah malam'),
                        keterangan:
                            tr('Enam daftar refleksi + tulisan bebas · tanpa penilaian'),
                        ikon: PhosphorIconsDuotone.moonStars,
                        warna: WarnaMenu.grafit,
                        latarKartu: false,
                        garisBawah: false,
                        onTap: () => context.push('/ibadah/muhasabah'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  tr('Waktu sholat dihitung dari koordinat kota, bukan jadwal resmi Kementerian Agama. Awal bulan Hijriah bisa berbeda dari penetapan pemerintah; karena itu tersedia pilihan acuan dan koreksi hari. Seluruh catatan ibadah disimpan di perangkat Anda.'),
                  style: AppTema.isi(ukuran: 11.5, warna: AppTema.tintaRedup),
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

class _KisiPintas extends StatelessWidget {
  const _KisiPintas({required this.kotak});

  final List<Widget> kotak;

  @override
  Widget build(BuildContext context) {
    final baris = <Widget>[];
    for (var i = 0; i < kotak.length; i += 2) {
      final kanan = i + 1 < kotak.length ? kotak[i + 1] : null;
      baris.add(Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(child: kotak[i]),
              const SizedBox(width: 12),
              Expanded(child: kanan ?? const SizedBox.shrink()),
            ],
          ),
        ),
      ));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: baris,
    );
  }
}
