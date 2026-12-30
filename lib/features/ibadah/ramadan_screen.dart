/// Layar Ramadan Mode (FR-91) — hitungan hari menuju 1 Ramadan & 1 Syawal,
/// waktu imsak/sahur dan maghrib (iftar), pengingat sahur/iftar, dan ringkasan
/// puasa bulan ini.
///
/// **Dari mana angkanya (jujur, tidak dikarang):**
/// * Tanggal Hijriah: `hijri_core` lewat [logika_ramadan.dart] + acuan &
///   koreksi hari yang Anda pilih.
/// * Imsak, Subuh, Maghrib: mesin hitung yang sama dengan layar Jadwal Sholat
///   ([penghitung_sholat.dart]), memakai kota, metode, madzhab Ashar, dan
///   koreksi ihtiyati dari [PengaturanIbadah].
/// * Imsak = Subuh − N menit (N bawaan 10, Anda bisa ubah).
/// * Ringkasan puasa: baris tabel `log_puasa` milik Anda (FR-92).
///
/// Dua kalimat kejujuran selalu ditampilkan: [labelPerhitungan] dan
/// [labelHijriahBisaBeda].
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:phosphor_glyphs/phosphor_glyphs.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ibadah/kalender_hijriah.dart';
import '../../core/ibadah/kota_indonesia.dart';
import '../../core/ibadah/model_sholat.dart';
import '../../core/ibadah/penghitung_sholat.dart';
import '../../core/utils/waktu.dart';
import '../../data/database/database.dart';
import '../../data/repository/ibadah_lanjutan_repository.dart';
import 'ibadah_lanjutan_provider.dart';
import 'komponen_ibadah_lanjutan.dart';
import 'logika_ramadan.dart';
import 'pengaturan_ibadah.dart';
import 'setelan_ibadah_lanjutan.dart';
import '../../core/theme/app_tema.dart';
import '../../core/utils/bahasa.dart';

/// Layar Ramadan (FR-91).
class RamadanScreen extends ConsumerStatefulWidget {
  const RamadanScreen({super.key});

  @override
  ConsumerState<RamadanScreen> createState() => _StateRamadan();
}

class _StateRamadan extends ConsumerState<RamadanScreen> {
  static const Duration _batas = Duration(seconds: 5);

  late final IbadahLanjutanRepository _repo;
  late final SetelanIbadahLanjutan _setelan;

  bool _memuat = true;
  bool _galat = false;

  KotaSholat _kota = daftarKotaIndonesia.first;
  MetodeHitungSholat _metode = MetodeHitungSholat.kemenag;
  int _ihtiyati = 0;
  int _imsakMenit = imsakMenitBawaan;
  bool _pengingatSahur = false;
  bool _pengingatIftar = false;
  AcuanHijriah _acuan = AcuanHijriah.ummAlQura;
  int _koreksi = 0;
  List<LogPuasaData> _puasaBulanIni = const <LogPuasaData>[];

  @override
  void initState() {
    super.initState();
    _repo = ref.read(ibadahLanjutanRepoProvider);
    _setelan = ref.read(setelanIbadahLanjutanProvider);
    unawaited(_muat());
  }

  Future<void> _muat() async {
    if (mounted) setState(() => _memuat = true);
    final DateTime hariIni = IbadahLanjutanRepository.hari(waktuSekarang());
    try {
      final PengaturanIbadah bersama = ref.read(setelanIbadahProvider);
      final KotaSholat kota = await bersama.kota().timeout(_batas);
      final MetodeHitungSholat metode = await bersama.metode().timeout(_batas);
      final int ihtiyati = await bersama.ihtiyatiMenit().timeout(_batas);
      final int imsak = await _setelan.imsakMenit().timeout(_batas);
      final bool sahur = await _setelan.pengingatSahurAktif().timeout(_batas);
      final bool iftar = await _setelan.pengingatIftarAktif().timeout(_batas);
      final AcuanHijriah acuan = await _setelan.acuanHijriah().timeout(_batas);
      final int koreksi = await _setelan.koreksiHijriah().timeout(_batas);
      final List<LogPuasaData> puasa =
          await _repo.puasaBulan(hariIni).timeout(_batas);
      if (!mounted) return;
      setState(() {
        _kota = kota;
        _metode = metode;
        _ihtiyati = ihtiyati;
        _imsakMenit = imsak;
        _pengingatSahur = sahur;
        _pengingatIftar = iftar;
        _acuan = acuan;
        _koreksi = koreksi;
        _puasaBulanIni = puasa;
        _memuat = false;
        _galat = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _memuat = false;
        _galat = true;
      });
    }
  }

  Future<void> _ubahImsak(int selisih) async {
    final int baru = (_imsakMenit + selisih)
        .clamp(imsakMenitMinimal, imsakMenitMaksimal);
    await _setelan.simpanImsakMenit(baru).timeout(_batas);
    if (!mounted) return;
    setState(() => _imsakMenit = baru);
  }

  Future<void> _ubahKoreksi(int selisih) async {
    final int baru =
        (_koreksi + selisih).clamp(-koreksiHijriahMaksimal, koreksiHijriahMaksimal);
    await _setelan.simpanKoreksiHijriah(baru).timeout(_batas);
    if (!mounted) return;
    setState(() => _koreksi = baru);
  }

  Future<void> _ubahAcuan(AcuanHijriah acuan) async {
    await _setelan.simpanAcuanHijriah(acuan).timeout(_batas);
    if (!mounted) return;
    setState(() => _acuan = acuan);
  }

  Future<void> _ubahSaklar({required bool sahur, required bool aktif}) async {
    if (sahur) {
      await _setelan.simpanPengingatSahur(aktif).timeout(_batas);
      if (!mounted) return;
      setState(() => _pengingatSahur = aktif);
    } else {
      await _setelan.simpanPengingatIftar(aktif).timeout(_batas);
      if (!mounted) return;
      setState(() => _pengingatIftar = aktif);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData tema = Theme.of(context);
    final DateTime hariIni = IbadahLanjutanRepository.hari(waktuSekarang());
    final RencanaRamadan rencana =
        hitungRamadan(hariIni, acuan: _acuan, koreksiHari: _koreksi);
    final JadwalSholatHarian jadwal = hitungJadwal(
      kota: _kota,
      tanggal: hariIni,
      metode: _metode,
      asharHanafi: false,
      koreksiMenit: _ihtiyati == 0
          ? const <WaktuSholat, int>{}
          : <WaktuSholat, int>{
              for (final WaktuSholat w in WaktuSholat.wajibSaja) w: _ihtiyati,
            },
    );
    final WaktuSahurIftar waktu =
        waktuSahurIftar(jadwal, imsakMenit: _imsakMenit);
    final RingkasanPuasa ringkas = hitungRingkasanPuasa(_puasaBulanIni);
    LogPuasaData? catatanHariIni;
    for (final LogPuasaData b in _puasaBulanIni) {
      if (IbadahLanjutanRepository.hari(b.tanggal) == hariIni) {
        catatanHariIni = b;
        break;
      }
    }

    return Scaffold(
      appBar: AppBar(title: Text(tr('Ramadan'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
        children: <Widget>[
          KartuBagian(
            judul: tr('Hitungan hari'),
            ikon: PhosphorIconsDuotone.moonStars,
            isi: _memuat
                ? Text(tr('Menghitung...'))
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      if (rencana.sedangRamadan) ...<Widget>[
                        Text(
                          tr('Hari ke-{p1} Ramadan {p2} H', {'p1': rencana.hariKeRamadan.toString(), 'p2': rencana.tahunHijriahRamadan.toString()}),
                          key: const Key('status_ramadan'),
                          style: tema.textTheme.titleMedium,
                        ),
                        BarisRingkasan(
                            label: tr('Sisa hari puasa (perhitungan)'),
                            nilai: '${rencana.sisaHariPuasa} hari'),
                      ] else if (rencana.hariMenujuRamadan != null)
                        Text(
                          tr('{p1} hari menuju 1 Ramadan {p2} H', {'p1': rencana.hariMenujuRamadan.toString(), 'p2': rencana.tahunHijriahRamadan.toString()}),
                          key: const Key('status_ramadan'),
                          style: tema.textTheme.titleMedium,
                        ),
                      if (rencana.hariIdulFitri)
                        Text(tr('Hari ini 1 Syawal menurut perhitungan'),
                            key: Key('status_syawal'))
                      else if (rencana.hariMenujuSyawal != null)
                        BarisRingkasan(
                            label: tr('Menuju 1 Syawal'),
                            nilai: '${rencana.hariMenujuSyawal} hari'),
                      if (rencana.tanggalAwalRamadan != null)
                        BarisRingkasan(
                            label: tr('Perkiraan 1 Ramadan (Masehi)'),
                            nilai: teksTanggal(rencana.tanggalAwalRamadan!)),
                      if (rencana.tanggalIdulFitri != null)
                        BarisRingkasan(
                            label: tr('Perkiraan 1 Syawal (Masehi)'),
                            nilai: teksTanggal(rencana.tanggalIdulFitri!)),
                      if (rencana.hijriahHariIni != null)
                        BarisRingkasan(
                            label: tr('Tanggal Hijriah hari ini'),
                            nilai: rencana.hijriahHariIni!.label),
                      const Divider(height: 20),
                      Row(
                        children: <Widget>[
                          Expanded(child: Text(tr('Acuan Hijriah'))),
                          SizedBox(
                            width: 190,
                            child: DropdownButtonFormField<AcuanHijriah>(style: AppTema.gayaIsiIsian, 
                              isExpanded: true,
                              key: const Key('acuan_hijriah'),
                              initialValue: _acuan,
                              items: <DropdownMenuItem<AcuanHijriah>>[
                                for (final AcuanHijriah a in AcuanHijriah.values)
                                  DropdownMenuItem<AcuanHijriah>(
                                      value: a, child: Text(a.label)),
                              ],
                              onChanged: (AcuanHijriah? a) {
                                if (a != null) unawaited(_ubahAcuan(a));
                              },
                            ),
                          ),
                        ],
                      ),
                      Row(
                        children: <Widget>[
                          Expanded(child: Text(tr('Koreksi hari Hijriah'))),
                          IconButton(
                            key: const Key('koreksi_mundur'),
                            onPressed: _koreksi <= -koreksiHijriahMaksimal
                                ? null
                                : () => _ubahKoreksi(-1),
                            icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.minus),
                          ),
                          Text('${_koreksi > 0 ? '+' : ''}$_koreksi'),
                          IconButton(
                            key: const Key('koreksi_maju'),
                            onPressed: _koreksi >= koreksiHijriahMaksimal
                                ? null
                                : () => _ubahKoreksi(1),
                            icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.plus),
                          ),
                        ],
                      ),
                      const CatatanJujur(teks: '$labelPerhitungan. $labelHijriahBisaBeda.'),
                    ],
                  ),
          ),
          KartuBagian(
            judul: tr('Imsak & iftar hari ini'),
            ikon: PhosphorIconsDuotone.sunHorizon,
            isi: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                BarisRingkasan(
                    label: tr('Imsak (perhitungan)'),
                    nilai: teksJam(waktu.imsak),
                    tebal: true),
                BarisRingkasan(label: tr('Subuh'), nilai: teksJam(waktu.subuh)),
                BarisRingkasan(
                    label: tr('Maghrib (waktu iftar)'), nilai: teksJam(waktu.maghrib)),
                const SizedBox(height: 8),
                Row(
                  children: <Widget>[
                    Expanded(
                        child: Text(tr('Imsak dihitung N menit sebelum Subuh'))),
                    IconButton(
                      key: const Key('imsak_kurang'),
                      onPressed: () => _ubahImsak(-1),
                      icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.minus),
                    ),
                    Text(tr('{p1} menit', {'p1': _imsakMenit.toString()})),
                    IconButton(
                      key: const Key('imsak_tambah'),
                      onPressed: () => _ubahImsak(1),
                      icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.plus),
                    ),
                  ],
                ),
                BarisRingkasan(
                    label: tr('Rumus yang dipakai'),
                    nilai: '${teksJam(waktu.subuh)} − $_imsakMenit menit '
                        '= ${teksJam(waktu.imsak)}'),
                const CatatanJujur(
                    teks: 'Waktu di atas dihitung untuk kota dan metode pada '
                        'setelan Anda. Jadwal sholat lengkap ada di layar '
                        'Jadwal Sholat.'),
                const CatatanJujur(teks: '$labelPerhitungan.'),
                if (!_galat)
                  CatatanJujur(
                      teks: 'Dihitung untuk ${waktu.namaKota} '
                          '(${waktu.labelZona}) · metode ${waktu.namaMetode} · '
                          'koreksi ihtiyati $_ihtiyati menit.'),
              ],
            ),
          ),
          KartuBagian(
            judul: tr('Pengingat sahur & iftar'),
            ikon: PhosphorIconsDuotone.bellSimple,
            isi: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                SwitchListTile(
                  key: const Key('saklar_sahur'),
                  contentPadding: EdgeInsets.zero,
                  title: Text(tr('Pengingat sahur')),
                  subtitle: Text(tr('Bawaan mati — nyalakan bila Anda mau.')),
                  value: _pengingatSahur,
                  onChanged: (bool v) => _ubahSaklar(sahur: true, aktif: v),
                ),
                SwitchListTile(
                  key: const Key('saklar_iftar'),
                  contentPadding: EdgeInsets.zero,
                  title: Text(tr('Pengingat iftar (maghrib)')),
                  subtitle: Text(tr('Bawaan mati — nyalakan bila Anda mau.')),
                  value: _pengingatIftar,
                  onChanged: (bool v) => _ubahSaklar(sahur: false, aktif: v),
                ),
                const CatatanJujur(
                    teks: 'Layar ini menyimpan pilihan Anda. Penjadwalan '
                        'notifikasi dikerjakan lapisan pengingat aplikasi, dan '
                        'jumlah pengingat dibatasi supaya tidak mengganggu.'),
              ],
            ),
          ),
          KartuBagian(
            judul: tr('Ringkasan puasa bulan ini'),
            ikon: PhosphorIconsDuotone.calendarCheck,
            isi: ringkas.kosong
                ? BarisKosong(
                    keterangan: tr('Catat lewat layar Puasa.'))
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      BarisRingkasan(
                          label: tr('Catatan berstatus puasa'),
                          nilai: '${ringkas.puasa} hari'),
                      BarisRingkasan(
                          label: tr('Catatan berstatus tidak puasa'),
                          nilai: '${ringkas.tidak} hari'),
                      BarisRingkasan(
                          label: catatanHariIni == null
                              ? 'Catatan hari ini'
                              : 'Catatan hari ini (${JenisPuasa.dariDb(catatanHariIni.jenis).label})',
                          nilai: catatanHariIni == null
                              ? 'Belum ada data'
                              : StatusPuasa.dariDb(catatanHariIni.status).label),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
