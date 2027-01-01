/// FR-101 — Dasbor kesehatan (tren sederhana).
///
/// Isi: berat terakhir, tekanan darah terakhir, aktivitas 7 hari, rata-rata
/// tidur 7 hari, air hari ini, dan obat hari ini. Setiap bagian yang belum
/// punya catatan menulis "Belum ada data" — bukan angka nol.
///
/// Batas aman konten (PRD §7.4 & III-11): halaman ini hanya melaporkan angka
/// yang dicatat pengguna. Tidak ada kesimpulan "sehat/tidak sehat", tidak ada
/// ambang batas medis, dan tidak ada saran pengobatan.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_glyphs/phosphor_glyphs.dart';

import '../../core/theme/app_tema.dart';
import '../../core/theme/editorial.dart';
import '../../core/utils/waktu.dart';
import '../../data/database/database.dart';
import '../../data/repository/kesehatan_repository.dart';
import '../../data/repository/obat_repository.dart';
import 'grafik_batang_harian.dart';
import 'label_hari.dart';
import 'provider_kesehatan.dart';
import '../../core/utils/bahasa.dart';

class KesehatanHubScreen extends ConsumerStatefulWidget {
  const KesehatanHubScreen({super.key, this.jamSekarang});

  /// Sumber waktu (dipakai uji & tangkapan layar supaya tanggal tidak bergeser).
  final DateTime Function()? jamSekarang;

  @override
  ConsumerState<KesehatanHubScreen> createState() => _KesehatanHubScreenState();
}

class _KesehatanHubScreenState extends ConsumerState<KesehatanHubScreen> {
  bool _memuat = true;
  bool _adaMasalah = false;

  UkuranTubuhData? _berat;
  TekananDarah? _tekanan;
  RingkasanAktivitas? _aktivitas;
  List<BatangHarian> _batangAktivitas = const [];
  RingkasanTidur? _tidur;
  RingkasanAir? _air;
  RingkasanObatHariIni? _obat;

  DateTime get _sekarang => widget.jamSekarang?.call() ?? waktuSekarang();

  @override
  void initState() {
    super.initState();
    _muat();
  }

  Future<void> _muat() async {
    final kesehatan = ref.read(kesehatanRepoProvider);
    final obat = ref.read(obatRepoProvider);
    final kini = _sekarang;
    try {
      final berat = await kesehatan.ukuranTerbaru(JenisUkuran.berat);
      final tekanan = await kesehatan.tekananDarahTerakhir();
      final aktivitas = await kesehatan.ringkasanAktivitas(acuan: kini);
      final batang = await kesehatan.batangAktivitas(hari: 7, sampai: kini);
      final tidur = await kesehatan.ringkasanTidur(acuan: kini);
      final air = await kesehatan.ringkasanAir(acuan: kini);
      final obatHariIni = await obat.ringkasanHariIni(hari: kini);
      if (!mounted) return;
      setState(() {
        _berat = berat;
        _tekanan = tekanan;
        _aktivitas = aktivitas;
        _batangAktivitas = batang;
        _tidur = tidur;
        _air = air;
        _obat = obatHariIni;
        _memuat = false;
        _adaMasalah = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _memuat = false;
        _adaMasalah = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final aktivitas = _aktivitas;
    final tidur = _tidur;
    final air = _air;
    final obat = _obat;

    return Scaffold(
      appBar: AppBar(title: Text(tr('Kesehatan'))),
      body: _memuat
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
              children: [
                if (_adaMasalah)
                  Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        tr('Catatan belum bisa dibaca dari penyimpanan. Silakan buka kembali halaman ini.'),
                        style: tema.textTheme.bodyMedium,
                      ),
                    ),
                  ),
                KartuUtama(
                  label: tr('Hari ini'),
                  judul: _kalimatRingkas(),
                  anak: _anakRingkas(),
                ),
                const SizedBox(height: 18),
                Padding(
                  padding: const EdgeInsets.fromLTRB(2, 0, 2, 8),
                  child: Text(tr('Angka terakhir'),
                      style: tema.textTheme.labelSmall),
                ),
                _kartu(
                  kunci: 'kartu_berat',
                  ikon: PhosphorIconsDuotone.scales,
                  judul: tr('Berat terakhir'),
                  isi: _berat == null
                      ? 'Belum ada data'
                      : '${formatAngkaDesimal(_berat!.nilai)} ${_berat!.satuan}'
                          ' · ${labelTanggalSedang(_berat!.tanggal)}',
                ),
                _kartu(
                  kunci: 'kartu_tekanan_darah',
                  ikon: PhosphorIconsDuotone.heart,
                  judul: tr('Tekanan darah terakhir'),
                  isi: _tekanan == null
                      ? 'Belum ada data'
                      : '${_tekanan!.teks}'
                          ' · ${labelTanggalSedang(_tekanan!.tanggal)}',
                ),
                _kartu(
                  kunci: 'kartu_aktivitas',
                  ikon: PhosphorIconsDuotone.personSimpleRun,
                  judul: tr('Aktivitas 7 hari'),
                  isi: (aktivitas == null || !aktivitas.adaCatatan)
                      ? 'Belum ada data'
                      : 'Total ${aktivitas.menit7Hari} menit dalam 7 hari '
                          'terakhir · hari ini ${aktivitas.menitHariIni} menit',
                  tambahan: (aktivitas != null && aktivitas.adaCatatan)
                      ? Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: GrafikBatangHarian(
                            key: const Key('grafik_aktivitas_7_hari'),
                            batang: _batangAktivitas,
                            satuan: 'menit',
                          ),
                        )
                      : null,
                ),
                _kartu(
                  kunci: 'kartu_tidur',
                  ikon: PhosphorIconsDuotone.moon,
                  judul: tr('Rata-rata tidur 7 hari'),
                  isi: (tidur == null || tidur.rataRata7HariMenit == null)
                      ? 'Belum ada data'
                      : 'Rata-rata ${formatDurasiMenit(tidur.rataRata7HariMenit!)}'
                          ' dari ${tidur.jumlahMalam7Hari} malam tercatat',
                ),
                _kartu(
                  kunci: 'kartu_air',
                  ikon: PhosphorIconsDuotone.drop,
                  judul: tr('Air hari ini'),
                  isi: (air == null || !air.adaCatatan)
                      ? 'Belum ada data'
                      : '${formatMl(air.totalMl)} dari target '
                          '${formatMl(air.targetMl)}',
                ),
                _kartu(
                  kunci: 'kartu_obat',
                  ikon: PhosphorIconsDuotone.pill,
                  judul: tr('Obat hari ini'),
                  isi: (obat == null || !obat.adaJadwal)
                      ? 'Belum ada data'
                      : obat.kalimatTercatat,
                ),
                const SizedBox(height: 16),
                Text(tr('Buka pencatat'), style: tema.textTheme.titleSmall),
                const SizedBox(height: 8),
                Card(
                  margin: EdgeInsets.zero,
                  child: Column(
                    children: [
                      _pintu(
                        kunci: 'buka_aktivitas',
                        ikon: PhosphorIconsDuotone.personSimpleRun,
                        judul: tr('Aktivitas'),
                        keterangan: tr('Catat jenis, durasi & intensitas'),
                        tujuan: '/kesehatan/aktivitas',
                      ),
                      const Divider(height: 1),
                      _pintu(
                        kunci: 'buka_tidur',
                        ikon: PhosphorIconsDuotone.moon,
                        judul: tr('Tidur'),
                        keterangan: tr('Jam tidur, jam bangun & kualitas'),
                        tujuan: '/kesehatan/tidur',
                      ),
                      const Divider(height: 1),
                      _pintu(
                        kunci: 'buka_energi',
                        ikon: PhosphorIconsDuotone.lightning,
                        judul: tr('Energi & jam produktif'),
                        keterangan: tr(
                            'Energi & fokus 1–5 harian, plus jam produktif pribadi setelah 14 hari'),
                        tujuan: '/kesehatan/energi',
                      ),
                      const Divider(height: 1),
                      _pintu(
                        kunci: 'buka_ukuran_tubuh',
                        ikon: PhosphorIconsDuotone.scales,
                        judul: tr('Berat & ukuran tubuh'),
                        keterangan: tr('IMT, lingkar perut, lemak & target'),
                        tujuan: '/kesehatan/ukuran-tubuh',
                      ),
                      const Divider(height: 1),
                      _pintu(
                        kunci: 'buka_jurnal_angka',
                        ikon: PhosphorIconsDuotone.heartbeat,
                        judul: tr('Jurnal kesehatan (angka)'),
                        keterangan:
                            tr('Tekanan darah, gula darah, suhu & tren 30 hari'),
                        tujuan: '/kesehatan/jurnal-angka',
                      ),
                      const Divider(height: 1),
                      _pintu(
                        kunci: 'buka_janji_dokter',
                        ikon: PhosphorIconsDuotone.calendarCheck,
                        judul: tr('Janji dokter & kontrol'),
                        keterangan:
                            tr('Janji, tes lab & pengingat 7 hari/1 hari/2 jam'),
                        tujuan: '/kesehatan/janji',
                      ),
                      const Divider(height: 1),
                      _pintu(
                        kunci: 'buka_jadwal_obat',
                        ikon: PhosphorIconsDuotone.alarm,
                        judul: tr('Pengingat obat & suplemen'),
                        keterangan: tr(
                            'Jadwal jam minum + catatan kepatuhan (opsional, perlu izin)'),
                        tujuan: '/kesehatan/obat/jadwal',
                      ),
                      const Divider(height: 1),
                      _pintu(
                        kunci: 'buka_obat',
                        ikon: PhosphorIconsDuotone.pill,
                        judul: tr('Obat & vitamin'),
                        keterangan: tr('Jadwal minum & penanda minum'),
                        tujuan: '/kesehatan/obat',
                      ),
                      const Divider(height: 1),
                      _pintu(
                        kunci: 'buka_air',
                        ikon: PhosphorIconsDuotone.drop,
                        judul: tr('Air'),
                        keterangan: tr('Catat gelas & target harian'),
                        tujuan: '/kesehatan/air',
                      ),
                      const Divider(height: 1),
                      _pintu(
                        kunci: 'buka_makan',
                        ikon: PhosphorIconsDuotone.forkKnife,
                        judul: tr('Catatan makan'),
                        keterangan: tr('Catat cepat, daftar sederhana'),
                        tujuan: '/kesehatan/makan',
                      ),
                      const Divider(height: 1),
                      _pintu(
                        kunci: 'buka_suasana',
                        ikon: PhosphorIconsDuotone.smiley,
                        judul: tr('Suasana hati & stres'),
                        keterangan: tr('Suasana hati, energi & stres 1–5'),
                        tujuan: '/kesehatan/suasana',
                      ),
                      const Divider(height: 1),
                      _pintu(
                        kunci: 'buka_temuan',
                        ikon: PhosphorIconsDuotone.chartLineUp,
                        judul: tr('Temuan dari catatan Anda'),
                        keterangan: tr('Pola dari angka yang Anda catat sendiri'),
                        tujuan: '/kesehatan/temuan',
                      ),
                      const Divider(height: 1),
                      _pintu(
                        kunci: 'buka_laporan_bulanan',
                        ikon: PhosphorIconsDuotone.fileText,
                        judul: tr('Laporan bulanan'),
                        keterangan: tr('Perubahan berat, tidur, air & suasana'),
                        tujuan: '/kesehatan/laporan-bulanan',
                      ),
                      const Divider(height: 1),
                      _pintu(
                        kunci: 'buka_catatan_medis',
                        ikon: PhosphorIconsDuotone.firstAidKit,
                        judul: tr('Brankas catatan medis'),
                        keterangan:
                            tr('Hasil lab, resep, imunisasi & tagihan medis'),
                        tujuan: '/kesehatan/catatan-medis',
                      ),
                      const Divider(height: 1),
                      _pintu(
                        kunci: 'buka_peringatan_dini',
                        ikon: PhosphorIconsDuotone.bellRinging,
                        judul: tr('Peringatan dini'),
                        keterangan: tr('Pola yang melewati ambang sendiri'),
                        tujuan: '/kesehatan/peringatan-dini',
                      ),
                      const Divider(height: 1),
                      _pintu(
                        kunci: 'buka_kunjungan',
                        ikon: PhosphorIconsDuotone.fileText,
                        judul: tr('Mode kunjungan dokter'),
                        keterangan: tr('Ringkasan 30 hari, 1 halaman PDF'),
                        tujuan: '/kesehatan/kunjungan',
                      ),
                      const Divider(height: 1),
                      // SDD v19 Gelombang 2 — empat pintu kesehatan baru.
                      _pintu(
                        kunci: 'buka_lab',
                        ikon: PhosphorIconsDuotone.flask,
                        judul: tr('Hasil laboratorium'),
                        keterangan: tr('Panel lab, analit, dan tren nilainya'),
                        tujuan: '/kesehatan/lab',
                      ),
                      const Divider(height: 1),
                      _pintu(
                        kunci: 'buka_gejala',
                        ikon: PhosphorIconsDuotone.bandaids,
                        judul: tr('Catatan gejala'),
                        keterangan: tr('Gejala + frekuensinya dari waktu ke waktu'),
                        tujuan: '/kesehatan/gejala',
                      ),
                      const Divider(height: 1),
                      _pintu(
                        kunci: 'buka_siklus',
                        ikon: PhosphorIconsDuotone.drop,
                        judul: tr('Siklus haid'),
                        keterangan: tr('Kalender haid, catatan, dan perkiraan berikutnya'),
                        tujuan: '/kesehatan/siklus',
                      ),
                      const Divider(height: 1),
                      _pintu(
                        kunci: 'buka_vital',
                        ikon: PhosphorIconsDuotone.heartbeat,
                        judul: tr('Gula darah & tekanan darah'),
                        keterangan: tr('Bacaan, target sendiri, dan persen dalam rentang'),
                        tujuan: '/kesehatan/vital',
                      ),
                      const Divider(height: 1),
                      _pintu(
                        kunci: 'buka_impor_health',
                        ikon: PhosphorIconsDuotone.watch,
                        judul: tr('Impor dari Health Connect'),
                        keterangan: tr('Langkah kaki, detak jantung, dan tidur dari HP'),
                        tujuan: '/kesehatan/impor-health',
                      ),
                      const Divider(height: 1),
                      _pintu(
                        kunci: 'buka_rekap_obat',
                        ikon: PhosphorIconsDuotone.chartBar,
                        judul: tr('Rekap jadwal minum obat'),
                        keterangan: tr('Berapa jadwal yang tercatat diminum, ditunda, atau dilewati'),
                        tujuan: '/kesehatan/rekap-obat',
                      ),
                      const Divider(height: 1),
                      _pintu(
                        kunci: 'buka_kalori',
                        ikon: PhosphorIconsDuotone.fire,
                        judul: tr('Kalori: makan, bakar, tidur'),
                        keterangan: tr('Perkiraan kalori terbakar dan kalori makanan'),
                        tujuan: '/kesehatan/kalori',
                      ),
                      const Divider(height: 1),
                      _pintu(
                        kunci: 'buka_imunisasi',
                        ikon: PhosphorIconsDuotone.syringe,
                        judul: tr('Imunisasi'),
                        keterangan: tr('Rekaman vaksin per anggota keluarga'),
                        tujuan: '/kesehatan/imunisasi',
                      ),
                      const Divider(height: 1),
                      _pintu(
                        kunci: 'buka_tumbuh_kembang',
                        ikon: PhosphorIconsDuotone.ruler,
                        judul: tr('Tumbuh kembang'),
                        keterangan: tr('Berat, tinggi, lingkar kepala anak'),
                        tujuan: '/kesehatan/tumbuh-kembang',
                      ),
                      const Divider(height: 1),
                      _pintu(
                        kunci: 'buka_profil_kesehatan_hub',
                        ikon: PhosphorIconsDuotone.siren,
                        judul: tr('Profil kesehatan & kartu darurat'),
                        keterangan: tr('Golongan darah, alergi, kontak darurat'),
                        tujuan: '/kesehatan/profil-kesehatan',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(
                    tr('Halaman ini hanya menampilkan angka yang Anda catat sendiri beserta perubahannya.'),
                    style: tema.textTheme.bodySmall,
                  ),
                ),
              ],
            ),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('segarkan_kesehatan'),
        onPressed: _muat,
        icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.arrowsClockwise),
        label: Text(tr('Segarkan')),
      ),
    );
  }

  /// Berapa dari enam angka terpantau yang punya catatan terbaru. Dipakai
  /// sebagai kalimat pembuka supaya pengguna tahu keadaan sebelum menggulir.
  static const _jumlahBagian = 6;

  String _kalimatRingkas() {
    var ada = 0;
    if (_berat != null) ada++;
    if (_tekanan != null) ada++;
    if (_aktivitas?.adaCatatan ?? false) ada++;
    if (_tidur?.rataRata7HariMenit != null) ada++;
    if (_air?.adaCatatan ?? false) ada++;
    if (_obat?.adaJadwal ?? false) ada++;
    if (ada == 0) {
      return 'Belum ada catatan yang bisa diringkas';
    }
    return '$ada dari $_jumlahBagian angka terpantau sudah punya catatan terbaru';
  }

  /// Bilah air hari ini — hanya muncul kalau target air memang diisi.
  Widget? _anakRingkas() {
    final air = _air;
    if (air == null || !air.adaCatatan || air.targetMl <= 0) return null;
    final tema = Theme.of(context);
    final rasio = air.totalMl / air.targetMl;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BilahProgres(rasio, tinggi: 6),
        const SizedBox(height: 7),
        Text(
          tr('{p1}% target air hari ini', {'p1': ((rasio * 100).round()).toString()}),
          style: tema.textTheme.bodySmall?.copyWith(
            color: tema.colorScheme.onPrimaryContainer.withValues(alpha: 0.82),
          ),
        ),
      ],
    );
  }

  Widget _kartu({
    required String kunci,
    required PhosphorDuotoneIconData ikon,
    required String judul,
    required String isi,
    Widget? tambahan,
  }) {
    final tema = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: KartuEditorial(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                KotakIkon(ikon: ikon, warna: WarnaMenu.hijau, ukuran: 34, ukuranIkon: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    judul,
                    style: tema.textTheme.labelMedium
                        ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              isi,
              key: Key(kunci),
              style: tema.textTheme.titleSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            ?tambahan,
          ],
        ),
      ),
    );
  }

  Widget _pintu({
    required String kunci,
    required PhosphorDuotoneIconData ikon,
    required String judul,
    required String keterangan,
    required String tujuan,
  }) =>
      ListTile(
        key: Key(kunci),
        leading: KotakIkon(ikon: ikon, warna: WarnaMenu.teal, ukuran: 40, ukuranIkon: 22),
        title: Text(judul),
        subtitle: Text(keterangan),
        trailing: const PhosphorDuotoneIcon(PhosphorIconsDuotone.caretRight),
        onTap: () => context.push(tujuan),
      );
}
