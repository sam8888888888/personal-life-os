/// Layar Hari Ini (FR-60) + Kartu Pilar (FR-61) + Perhatian (FR-62).
///
/// Sumber angka: tabel tagihan yang sudah ada (F1/F2) + status izin pengingat
/// (F3). Pilar yang modulnya belum ada menampilkan "Belum ada data" (III-11).
library;

import 'package:flutter/material.dart';
import 'package:personal_life_os/core/utils/waktu.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_glyphs/phosphor_glyphs.dart';

import '../../core/audit/audit_log.dart';
import '../../core/theme/app_tema.dart';
import '../../core/utils/bahasa.dart';
import '../../core/theme/editorial.dart';
import '../../core/hari_ini/hari_berat.dart';
import '../../core/hari_ini/model_hari_ini.dart';
import '../../core/hari_ini/penyusun_hari_ini.dart';
import '../../data/database/database.dart';
import '../rumah/rumah_providers.dart';
import '../../core/ibadah/kalender_hijriah.dart';
import '../../core/notifikasi/perencana_pengingat.dart';
import '../../core/notifikasi/tunda_pengingat.dart';
import '../../core/profil/nama_pengguna.dart';
import '../../core/providers/akun_providers.dart';
import '../../core/providers/app_providers.dart';
import '../../core/utils/tanggal_utils.dart';
import '../../data/repository/notifikasi_riwayat_repository.dart';
import 'kartu_hari_berat.dart';
import 'kartu_pilar.dart';
import 'pemetaan_tagihan.dart';
import 'tinjauan_malam_screen.dart';
import 'warna_tingkat.dart';
import 'pilar_data_hari_ini.dart';
import '../uang/transaksi/form_transaksi_screen.dart';

class HariIniScreen extends ConsumerStatefulWidget {
  const HariIniScreen({
    super.key,
    this.jamSekarang,
    this.ambilJumlahSholatTercatat,
    this.namaPanggilan,
  });

  /// Jam yang disuntik uji. Dianggap TANGGAL SIPIL perangkat (bukan instan
  /// UTC), karena agenda menanyakan "hari apa sekarang di perangkat".
  final DateTime Function()? jamSekarang;

  /// Pembacaan catatan sholat (FR-88). null = modul belum dipasang.
  final Future<int?> Function()? ambilJumlahSholatTercatat;

  /// Nama untuk sapaan. null = dibaca dari pengaturan/akun (namaPanggilanProvider).
  final String? namaPanggilan;

  @override
  ConsumerState<HariIniScreen> createState() => _HariIniScreenState();
}

class _HariIniScreenState extends ConsumerState<HariIniScreen> {
  int? _jumlahSholat;
  bool _sudahBacaSholat = false;

  DateTime get _sekarang => widget.jamSekarang?.call() ?? waktuSekarang();

  /// Nama untuk sapaan: suntikan uji → isian Pengaturan/akun → 'Anda'.
  String get _namaSapaan =>
      widget.namaPanggilan ??
      ref.watch(namaPanggilanProvider).value ??
      namaPanggilanBawaan;

  @override
  void initState() {
    super.initState();
    _bacaCatatanSholat();
  }

  Future<void> _bacaCatatanSholat() async {
    final f = widget.ambilJumlahSholatTercatat;
    if (f == null) return;
    try {
      final n = await f();
      if (!mounted) return;
      setState(() {
        _jumlahSholat = n;
        _sudahBacaSholat = true;
      });
    } catch (_) {
      // Catatan gagal dibaca bukan alasan menampilkan galat ke pengguna.
      if (!mounted) return;
      setState(() => _sudahBacaSholat = true);
    }
  }

  /// FR-66 — tunda pengingat butir yang tidak mendesak.
  ///
  /// Yang bergeser hanya waktu pengingat; tanggal jatuh tempo tidak disentuh
  /// (aturan `tunda_pengingat.dart`, FR-148).
  Future<void> _tundaButir(ButirHariBerat b) async {
    if (b.jenis != 'tagihan') {
      // ponytail: tugas belum punya lembar ubah tanggal, jadi tombolnya tidak
      // pernah ditampilkan untuk tugas.
      return;
    }
    final pengingatId = idNotifikasi(b.id, slotTunda);
    try {
      final hasil = await TundaPengingatRepository(
        ref.read(databaseProvider),
        jam: () => _sekarang,
      ).terapkan(
            pengingatId: pengingatId,
            jatuhTempoAsli: b.jatuhTempo,
            pilihan: PilihanTunda.besokSembilan,
            alasan: 'ditunda dari mode hari berat',
          );
      await catatAuditAman(
        ref.read(databaseProvider),
        modul: ModulAudit.notifikasi,
        aksi: AksiAudit.tunda,
        entitas: 'pengingat',
        entitasId: '$pengingatId',
        ringkas: 'Pengingat "${b.nama}" ditunda sampai '
            '${fmtTanggalAman(hasil.waktuPengingatBaru)}. '
            'Jatuh tempo tetap ${fmtTanggalAman(b.jatuhTempo)}.',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(tr('Pengingat "{p1}" ditunda sampai {p2}. Tanggal jatuh temponya tidak berubah.', {'p1': b.nama.toString(), 'p2': (fmtTanggalAman(hasil.waktuPengingatBaru)).toString()}))));
    } on BatasTundaTerlampaui catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.pesan)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(tr('Penundaan belum bisa disimpan sekarang.'))));
    }
  }

  /// Buka modul asal butir (tagihan atau kerja).
  void _bukaButir(ButirHariBerat b) {
    context.push(b.jenis == 'tugas' ? '/kerja' : '/tagihan');
  }

  void _bukaTinjauanMalam() {
    Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => TinjauanMalamScreen(hari: _sekarang)));
  }

  /// Lembar "+ Catat": empat pintu ke fitur catat yang sudah ada.
  Future<void> _lembarCatat(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        Widget butir({
          required String kunci,
          required PhosphorDuotoneIconData ikon,
          required PasanganWarna warna,
          required String judul,
          required String keterangan,
          required Future<void> Function() buka,
        }) =>
            ListTile(
              key: Key(kunci),
              leading: KotakIkon(ikon: ikon, warna: warna, ukuran: 40, ukuranIkon: 22),
              title: Text(judul),
              subtitle: Text(keterangan),
              trailing: PhosphorDuotoneIcon(PhosphorIconsDuotone.caretRight),
              onTap: () async {
                Navigator.of(ctx).pop();
                await buka();
              },
            );
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              JudulBagian(tr('Mau catat apa?')),
              butir(
                kunci: 'catat_tagihan',
                ikon: PhosphorIconsDuotone.receipt,
                warna: WarnaMenu.hijau,
                judul: tr('Tagihan'),
                keterangan: tr('Jatuh tempo, nominal, pengingat'),
                buka: () => context.push('/tambah'),
              ),
              butir(
                kunci: 'catat_pengeluaran',
                ikon: PhosphorIconsDuotone.wallet,
                warna: WarnaMenu.oranye,
                judul: tr('Pengeluaran'),
                keterangan: tr('Catat uang keluar / masuk'),
                buka: () async => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                      builder: (_) => const FormTransaksiScreen()),
                ),
              ),
              butir(
                kunci: 'catat_tugas',
                ikon: PhosphorIconsDuotone.listChecks,
                warna: WarnaMenu.biru,
                judul: tr('Tugas'),
                keterangan: tr('Tugas harian & tenggatnya'),
                buka: () => context.push('/aksi/tugas'),
              ),
              butir(
                kunci: 'catat_catatan',
                ikon: PhosphorIconsDuotone.note,
                warna: WarnaMenu.ungu,
                judul: tr('Catatan'),
                keterangan: tr('Catatan harian bebas'),
                buka: () => context.push('/catatan-harian'),
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final tagihanAsync = ref.watch(semuaTagihanProvider);
    final izinAsync = ref.watch(statusIzinPengingatProvider);
    final izin = izinAsync.value;
    final tagihan = petaDaftarTagihan(tagihanAsync.value ?? const <TagihanData>[]);
    // FR-66 — beban hari ini (tagihan + tugas). FR-64 — saklar tinjauan malam.
    final tugasRingkas =
        ref.watch(tugasRingkasProvider).value ?? const <TugasRingkas>[];
    final hariBerat = susunHariBerat(
      tagihan: tagihan,
      tugas: tugasRingkas,
      hari: _sekarang,
    );
    final tinjauanAktif = ref.watch(tinjauanMalamAktifProvider).value ?? true;

    // FR-126 & FR-125: garansi aset yang hampir berakhir + perawatan yang
    // mendekat, keduanya muncul sebagai Perhatian (maks 5 butir).
    final garansiAset = ref.watch(garansiDekatProvider).value ?? const <AsetData>[];
    final perawatanDekat =
        ref.watch(perawatanDekatProvider).value ?? const <PerawatanData>[];

    final data = DataHariIni(
      sekarang: _sekarang,
      tagihan: tagihan,
      jumlahSholatTercatat: _jumlahSholat,
      statusIzinPengingat: izin == null ? null : (izin.siap ? 'diizinkan' : 'belum'),
      namaPanggilan: _namaSapaan,
      garansiAset: [
        for (final a in garansiAset)
          if (a.garansiSampai != null)
            RingkasGaransiAset(
                asetId: a.id, nama: a.nama, sampai: a.garansiSampai!),
      ],
      perawatanAset: [
        for (final w in perawatanDekat)
          RingkasPerawatanAset(
            perawatanId: w.id,
            nama: w.nama,
            berikutnya: w.berikutnya,
            asetId: w.asetId,
          ),
      ],
      // FR-61: kartu Kesehatan & Keluarga memakai angka modul yang sudah ada.
      pilarKesehatan: ref.watch(pilarKesehatanProvider).value,
      pilarKeluarga: ref.watch(pilarKeluargaProvider).value,
    );
    final ringkas = susunHariIni(data);
    final hijri = hijriahDariMasehi(_sekarang);
    final teksHijri = hijri?.label ?? 'Belum ada data Hijriah';
    final kalimatPerhatian = ringkas.perhatian.isEmpty
        ? 'Tidak ada yang mendesak hari ini'
        : 'Ada ${ringkas.perhatian.length} hal yang perlu diperhatikan';
    final kalimatAgenda = ringkas.jumlahAgenda > 0
        ? '${ringkas.jumlahAgenda} acara hari ini'
        : 'Belum ada acara terjadwal';

    return Scaffold(
      // FR-63a: satu tombol "+ Catat" untuk tagihan, pengeluaran, tugas, catatan.
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('tombol_catat'),
        onPressed: () => _lembarCatat(context),
        icon: PhosphorDuotoneIcon(PhosphorIconsDuotone.plus),
        label: Text(tr('Catat')),
      ),
      body: ListView(
        padding: EdgeInsets.zero,
        children: <Widget>[
          KepalaLayar(
            labelAtas: tr('SAM LIFE OS'),
            judul: sapaanWaktu(_sekarang, _namaSapaan),
            ukuranJudul: 31,
            keterangan: tr('{p1}\\n{p2} · perhitungan, bukan penetapan resmi', {'p1': (fmtTanggalAman(_sekarang)).toString(), 'p2': teksHijri.toString()}),
            ikonSamar: PhosphorIconsDuotone.sunHorizon,
            tombolKanan: _TombolBulat(
              ikon: PhosphorIconsDuotone.sunHorizon,
              tooltip: tr('Ringkasan pagi'),
              onTap: () => context.push('/briefing'),
            ),
            anak: _KartuKepala(
              jumlah: ringkas.perhatian.length,
              kalimat: kalimatPerhatian,
              agenda: kalimatAgenda,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (_sekarang.hour < 12) ...<Widget>[
                  BarisMenu(
                    judul: tr('Ringkasan pagi'),
                    keterangan:
                        tr('Agenda, tagihan 7 hari, dan waktu sholat berikutnya'),
                    ikon: PhosphorIconsDuotone.sunHorizon,
                    warna: WarnaMenu.oranye,
                    onTap: () => context.push('/briefing'),
                  ),
                  const SizedBox(height: 12),
                ],
                if (hariBerat.berat) ...<Widget>[
                  KartuHariBerat(
                    hasil: hariBerat,
                    onTunda: _tundaButir,
                    onBuka: _bukaButir,
                  ),
                  const SizedBox(height: 12),
                ],
                if (_sekarang.hour >= 17 && tinjauanAktif) ...<Widget>[
                  BarisMenu(
                    kunci: const Key('kartu_tinjauan_malam'),
                    judul: tr('Tinjauan malam'),
                    keterangan:
                        tr('Apa yang selesai, apa yang belum, dan satu pertanyaan'),
                    ikon: PhosphorIconsDuotone.moonStars,
                    warna: WarnaMenu.nila,
                    onTap: _bukaTinjauanMalam,
                  ),
                  const SizedBox(height: 12),
                ],
                const SizedBox(height: 2),
                JudulBagian(tr('Pilar hari ini')),
                _GridPilar(
                  pilar: ringkas.pilar,
                  onTap: (p) {
                    final rute = p.rute;
                    if (rute == null) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(tr('Modul ini menyusul.'))),
                      );
                      return;
                    }
                    context.push(rute);
                  },
                ),
                const SizedBox(height: 20),
                JudulBagian('Perhatian (${ringkas.perhatian.length})'),
                if (ringkas.perhatian.isEmpty)
                  const _Kosong('Tidak ada yang perlu perhatian hari ini')
                else
                  for (final b in ringkas.perhatian) _BarisPerhatian(butir: b),
                const SizedBox(height: 18),
                JudulBagian(tr('Agenda hari ini')),
                if (!ringkas.adaAgenda)
                  const _Kosong('Belum ada agenda hari ini')
                else ...<Widget>[
                  for (final b in ringkas.agenda) _BarisAgenda(butir: b),
                  if (ringkas.jumlahAgenda > ringkas.agenda.length)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: () => context.push('/kerja'),
                        child: Text(tr('Lihat semua ({p1})', {'p1': ringkas.jumlahAgenda.toString()})),
                      ),
                    ),
                ],
                if (!_sudahBacaSholat && widget.ambilJumlahSholatTercatat != null)
                  Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text(tr('Membaca catatan sholat…')),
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

class _TombolBulat extends StatelessWidget {
  const _TombolBulat({
    required this.ikon,
    required this.tooltip,
    required this.onTap,
  });

  final PhosphorDuotoneIconData ikon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: Material(
          color: Colors.white.withValues(alpha: 0.14),
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: 44,
              height: 44,
              child: Center(child: IkonDuo(ikon, ukuran: 22)),
            ),
          ),
        ),
      );
}

/// Kartu di dalam kepala zamrud: angka besar + kalimat perhatian.
class _KartuKepala extends StatelessWidget {
  const _KartuKepala({
    required this.jumlah,
    required this.kalimat,
    required this.agenda,
  });

  final int jumlah;
  final String kalimat;
  final String agenda;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
        decoration: BoxDecoration(
          color: AppTema.zamrudKartu,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppTema.zamrudGaris.withValues(alpha: 0.55)),
        ),
        child: Row(
          children: <Widget>[
            // III-11: tanpa perhatian tulis "—", bukan angka 0.
            Text(jumlah > 0 ? '$jumlah' : '—',
                style: AppTema.judul(ukuran: 45, warna: Colors.white)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    tr('HARI INI'),
                    style: AppTema.isi(
                      ukuran: 10.5,
                      tebal: FontWeight.w700,
                      warna: AppTema.emasDiZamrud,
                    ).copyWith(letterSpacing: 1.6),
                  ),
                  const SizedBox(height: 2),
                  Text(kalimat,
                      style: AppTema.isi(
                          ukuran: 13,
                          tebal: FontWeight.w600,
                          warna: Colors.white)),
                  const SizedBox(height: 2),
                  Text(
                    agenda,
                    style: AppTema.isi(
                      ukuran: 11.5,
                      warna: Colors.white.withValues(alpha: 0.82),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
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

/// Dua kolom, tinggi baris disamakan supaya sisi kiri & kanan rata.
class _GridPilar extends StatelessWidget {
  const _GridPilar({required this.pilar, required this.onTap});

  static const _jarak = 12.0;

  final List<NilaiPilar> pilar;
  final void Function(NilaiPilar) onTap;

  @override
  Widget build(BuildContext context) {
    final baris = <Widget>[];
    for (var i = 0; i < pilar.length; i += 2) {
      final kiri = pilar[i];
      final kanan = i + 1 < pilar.length ? pilar[i + 1] : null;
      baris.add(
        Padding(
          padding: EdgeInsets.only(bottom: i + 2 < pilar.length ? _jarak : 0),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Expanded(
                  child: KartuPilar(nilai: kiri, onTap: () => onTap(kiri)),
                ),
                const SizedBox(width: _jarak),
                Expanded(
                  child: kanan == null
                      ? const SizedBox.shrink()
                      : KartuPilar(nilai: kanan, onTap: () => onTap(kanan)),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: baris,
    );
  }
}

class _BarisAgenda extends StatelessWidget {
  const _BarisAgenda({required this.butir});

  final ButirAgenda butir;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: butir.rute == null ? null : () => context.push(butir.rute!),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              KotakIkon(
                ikon: ikonButirDuo(butir.jenis),
                warna: pasanganTingkat(butir.tingkat),
                ukuran: 36,
                ukuranIkon: 20,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      butir.judul,
                      style: AppTema.isi(
                          ukuran: 14,
                          tebal: FontWeight.w700,
                          warna: AppTema.tinta),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(butir.alasan,
                        style: AppTema.isi(
                            ukuran: 11.5, warna: AppTema.tintaRedup),
                        maxLines: 2),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BarisPerhatian extends StatelessWidget {
  const _BarisPerhatian({required this.butir});

  final ButirPerhatian butir;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final warnaStatus = warnaTingkat(butir.tingkat, tema);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                KotakIkon(
                  ikon: ikonPerhatianDuo(butir.jenis),
                  warna: pasanganTingkat(butir.tingkat),
                  ukuran: 36,
                  ukuranIkon: 20,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    butir.judul,
                    style: AppTema.isi(
                        ukuran: 14,
                        tebal: FontWeight.w700,
                        warna: AppTema.tinta),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(butir.alasan,
                style: AppTema.isi(ukuran: 12, warna: warnaStatus),
                maxLines: 3),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed:
                    butir.rute == null ? null : () => context.push(butir.rute!),
                child: Text(butir.labelTombol),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
