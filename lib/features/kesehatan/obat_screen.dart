/// FR-106 — Manajer obat & vitamin.
///
/// Isi: daftar obat/vitamin, dosis dalam BENTUK TEKS BEBAS dari kemasan,
/// beberapa jam minum per obat, tombol "sudah diminum" per jam (mencatat waktu
/// + keadaan diminum / ditunda / dilewati), dan riwayat 7 hari.
///
/// Batas aman konten (PRD III-11): aplikasi TIDAK menyarankan dosis, TIDAK
/// menilai kepatuhan, dan TIDAK menilai pengobatan. Yang ditulis hanya keadaan
/// catatan, mis. "3 dari 5 tercatat diminum hari ini".
library;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_glyphs/phosphor_glyphs.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/audit/audit_log.dart';
import '../../core/laporan/obat_habis.dart';
import '../../core/providers/app_providers.dart';
import '../../core/utils/waktu.dart';
import '../../data/database/database.dart';
import '../../data/repository/kesehatan_repository.dart'
    show formatJamHHmm;
import '../../data/repository/obat_repository.dart';
import 'kartu_bagian.dart';
import 'label_hari.dart';
import 'provider_kesehatan.dart';
import '../../core/utils/bahasa.dart';

/// Satuan yang biasa tertulis di kemasan (boleh ditulis sendiri).
const List<String> satuanObatUmum = ['tablet', 'kapsul', 'ml', 'tetes', 'sachet'];

class ObatScreen extends ConsumerStatefulWidget {
  const ObatScreen({super.key, this.jamSekarang});

  /// Sumber waktu (dipakai uji supaya tanggal tidak bergeser).
  final DateTime Function()? jamSekarang;

  @override
  ConsumerState<ObatScreen> createState() => _ObatScreenState();
}

class _ObatScreenState extends ConsumerState<ObatScreen> {
  final _nama = TextEditingController();
  final _dosisTeks = TextEditingController();
  final _jumlahPerMinum = TextEditingController(text: '1');
  final _satuan = TextEditingController(text: 'tablet');
  final _jamBaru = TextEditingController();
  final _catatan = TextEditingController();
  final List<String> _daftarJam = [];

  bool _memuat = true;
  RingkasanObatHariIni? _ringkasan;
  List<ObatData> _semuaObat = const [];
  Map<int, List<JadwalObatData>> _jadwal = const {};
  List<BarisRiwayatMinum> _riwayat = const [];

  DateTime get _sekarang => widget.jamSekarang?.call() ?? waktuSekarang();

  @override
  void initState() {
    super.initState();
    _muat();
  }

  @override
  void dispose() {
    _nama.dispose();
    _dosisTeks.dispose();
    _jumlahPerMinum.dispose();
    _satuan.dispose();
    _jamBaru.dispose();
    _catatan.dispose();
    super.dispose();
  }

  Future<void> _muat() async {
    final repo = ref.read(obatRepoProvider);
    final kini = _sekarang;
    final ringkasan = await repo.ringkasanHariIni(hari: kini);
    final daftar = await repo.daftarObat();
    final jadwal = <int, List<JadwalObatData>>{};
    for (final o in daftar) {
      jadwal[o.id] = await repo.jadwalObat(o.id, aktifSaja: false);
    }
    final riwayat = await repo.riwayatMinum(hari: 7, sampai: kini);
    if (!mounted) return;
    setState(() {
      _ringkasan = ringkasan;
      _semuaObat = daftar;
      _jadwal = jadwal;
      _riwayat = riwayat;
      _memuat = false;
    });
  }

  void _pesan(String teks) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(teks)));
  }

  void _tambahJam() {
    final jam = ObatRepository.normalisasiJam(_jamBaru.text);
    if (jam == null) {
      _pesan('Jam minum ditulis HH:mm, contoh 08:00.');
      return;
    }
    if (_daftarJam.contains(jam)) {
      _pesan('Jam $jam sudah ada di daftar.');
      return;
    }
    setState(() {
      _daftarJam.add(jam);
      _jamBaru.clear();
    });
  }

  Future<void> _simpanObat() async {
    final nama = _nama.text.trim();
    if (nama.isEmpty) {
      _pesan('Isi nama obat atau vitamin lebih dulu.');
      return;
    }
    final jumlah = int.tryParse(_jumlahPerMinum.text.trim());
    if (jumlah == null) {
      _pesan('Jumlah per minum diisi angka, contoh 1.');
      return;
    }
    try {
      await ref.read(obatRepoProvider).tambahObat(
            nama: nama,
            dosisTeks: _dosisTeks.text,
            jumlahPerMinum: jumlah,
            satuan: _satuan.text,
            catatan: _catatan.text,
            jamMinum: _daftarJam,
          );
      await catatAuditAman(
        ref.read(databaseProvider),
        modul: ModulAudit.kesehatan,
        aksi: AksiAudit.buat,
        entitas: 'obat',
        ringkas: 'Obat "$nama" disimpan '
            '(${_daftarJam.isEmpty ? 'tanpa jam minum' : '${_daftarJam.length} jam minum'}).',
      );
    } on ArgumentError catch (e) {
      _pesan('Catatan belum bisa disimpan: ${e.message}');
      return;
    }
    _nama.clear();
    _dosisTeks.clear();
    _jumlahPerMinum.text = '1';
    _catatan.clear();
    setState(_daftarJam.clear);
    await _muat();
    _pesan('Obat tersimpan.');
  }

  Future<void> _catat(JadwalMinumHariIni j, StatusMinum status) async {
    await ref.read(obatRepoProvider).catatMinum(
          obatId: j.obatId,
          jadwalId: j.jadwal?.id,
          waktuRencana: j.waktuRencana,
          status: status,
        );
    await catatAuditAman(
      ref.read(databaseProvider),
      modul: ModulAudit.kesehatan,
      aksi: AksiAudit.tandai,
      entitas: 'minum_obat',
      entitasId: '${j.obatId}',
      ringkas: '${j.obat.nama} ${j.jam}: '
          '${status.label.toLowerCase()} dicatat.',
    );
    await _muat();
    _pesan('${j.obat.nama} ${j.jam}: tercatat ${status.label.toLowerCase()}.');
  }

  Future<void> _hapusObat(ObatData o) async {
    await ref.read(obatRepoProvider).hapusObat(o.id);
    await catatAuditAman(
      ref.read(databaseProvider),
      modul: ModulAudit.kesehatan,
      aksi: AksiAudit.hapus,
      entitas: 'obat',
      entitasId: '${o.id}',
      ringkas: 'Obat "${o.nama}" dihapus.',
    );
    await _muat();
    _pesan('Catatan obat dihapus.');
  }

  /// Ubah nama, dosis, jumlah, satuan, dan catatan obat.
  Future<void> _ubahObat(ObatData o) async {
    final nama = TextEditingController(text: o.nama);
    final dosis = TextEditingController(text: o.dosisTeks ?? '');
    final jumlah = TextEditingController(text: '${o.jumlahPerMinum}');
    final satuan = TextEditingController(text: o.satuan);
    final catatan = TextEditingController(text: o.catatan ?? '');
    final bool? hasil = await showDialog<bool>(
      context: context,
      builder: (konteks) => AlertDialog(
        title: Text(tr('Ubah obat')),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                key: const Key('ubah_nama_obat'),
                controller: nama,
                decoration: InputDecoration(labelText: tr('Nama obat')),
              ),
              TextField(
                key: const Key('ubah_dosis_obat'),
                controller: dosis,
                decoration: InputDecoration(labelText: tr('Dosis')),
              ),
              TextField(
                key: const Key('ubah_jumlah_obat'),
                controller: jumlah,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: tr('Jumlah per minum')),
              ),
              TextField(
                key: const Key('ubah_satuan_obat'),
                controller: satuan,
                decoration: InputDecoration(labelText: tr('Satuan')),
              ),
              TextField(
                key: const Key('ubah_catatan_obat'),
                controller: catatan,
                decoration: InputDecoration(labelText: tr('Catatan')),
              ),
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(konteks).pop(false),
            child: Text(tr('Batal')),
          ),
          FilledButton(
            key: const Key('simpan_ubah_obat'),
            onPressed: () => Navigator.of(konteks).pop(true),
            child: Text(tr('Simpan perubahan')),
          ),
        ],
      ),
    );
    if (hasil != true) return;
    final namaBaru = nama.text.trim();
    final angka = int.tryParse(jumlah.text.trim());
    if (namaBaru.isEmpty) {
      _pesan('Nama obat tidak boleh kosong.');
      return;
    }
    if (angka == null) {
      _pesan('Jumlah per minum diisi angka, contoh 1.');
      return;
    }
    try {
      await ref.read(obatRepoProvider).ubahObat(
            o.id,
            nama: namaBaru,
            dosisTeks: dosis.text,
            jumlahPerMinum: angka,
            satuan: satuan.text,
            catatan: catatan.text,
          );
      await catatAuditAman(
        ref.read(databaseProvider),
        modul: ModulAudit.kesehatan,
        aksi: AksiAudit.ubah,
        entitas: 'obat',
        entitasId: '${o.id}',
        ringkas: 'Obat "$namaBaru" diubah.',
      );
    } on ArgumentError catch (e) {
      _pesan('Perubahan belum bisa disimpan: ${e.message}');
      return;
    }
    await _muat();
    _pesan(tr('Obat diperbarui.'));
  }

  /// Kelola jam minum satu obat: tambah, matikan/nyalakan, hapus.
  Future<void> _aturJam(ObatData o) async {
    final repo = ref.read(obatRepoProvider);
    final kendali = TextEditingController();
    List<JadwalObatData> jadwal = await repo.jadwalObat(o.id, aktifSaja: false);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (konteks) => StatefulBuilder(
        builder: (konteks, ubah) {
          Future<void> segarkan() async {
            final baru = await repo.jadwalObat(o.id, aktifSaja: false);
            ubah(() => jadwal = baru);
            await _muat();
          }

          return AlertDialog(
            title: Text(tr('Atur jam minum')),
            content: SizedBox(
              width: 320,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  if (jadwal.isEmpty)
                    Text(tr('Belum ada jam minum'), key: const Key('jam_kosong'))
                  else
                    for (final j in jadwal)
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(j.jam, key: Key('jam_teks_${j.id}')),
                          ),
                          Switch(
                            key: Key('jam_aktif_${j.id}'),
                            value: j.aktif,
                            onChanged: (v) async {
                              await repo.aturJadwalAktif(j.id, v);
                              await segarkan();
                            },
                          ),
                          IconButton(
                            key: Key('hapus_jam_${j.id}'),
                            icon: const PhosphorDuotoneIcon(
                                PhosphorIconsDuotone.trash),
                            tooltip: tr('Hapus jam'),
                            onPressed: () async {
                              await repo.hapusJadwal(j.id);
                              await segarkan();
                            },
                          ),
                        ],
                      ),
                  const SizedBox(height: 8),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: TextField(
                          key: const Key('jam_baru_obat'),
                          controller: kendali,
                          decoration: InputDecoration(
                            labelText: tr('Jam minum'),
                            hintText: '08:00',
                          ),
                        ),
                      ),
                      IconButton(
                        key: const Key('tambah_jam_obat'),
                        icon: const PhosphorDuotoneIcon(
                            PhosphorIconsDuotone.plus),
                        tooltip: tr('Tambah jam'),
                        onPressed: () async {
                          final jam =
                              ObatRepository.normalisasiJam(kendali.text);
                          if (jam == null) {
                            _pesan(tr('Jam minum ditulis HH:mm, contoh 08:00.'));
                            return;
                          }
                          await repo.tambahJadwal(o.id, jam);
                          kendali.clear();
                          await segarkan();
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
            actions: <Widget>[
              FilledButton(
                key: const Key('tutup_atur_jam'),
                onPressed: () => Navigator.of(konteks).pop(),
                child: Text(tr('Selesai')),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _gantiAktif(ObatData o, bool aktif) async {
    await ref.read(obatRepoProvider).ubahObat(o.id, aktif: aktif);
    await catatAuditAman(
      ref.read(databaseProvider),
      modul: ModulAudit.kesehatan,
      aksi: AksiAudit.ubah,
      entitas: 'obat',
      entitasId: '${o.id}',
      ringkas: 'Obat "${o.nama}" ${aktif ? 'diaktifkan' : 'dinonaktifkan'}.',
    );
    await _muat();
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final ringkasan = _ringkasan;

    return Scaffold(
      appBar: AppBar(
        title: Text(tr('Obat & vitamin')),
        actions: <Widget>[
          IconButton(
            key: const Key('buka_rekap_obat_dari_obat'),
            tooltip: tr('Rekap jadwal minum obat'),
            icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.chartBar),
            onPressed: () => context.push('/kesehatan/rekap-obat'),
          ),
        ],
      ),
      body: _memuat
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
              children: [
                KartuBagian(
                  judul: tr('Hari ini'),
                  ikon: PhosphorIconsDuotone.calendarBlank,
                  anak: [
                    if (ringkasan == null || !ringkasan.adaJadwal)
                      const TeksBelumAdaData()
                    else ...[
                      Text(
                        ringkasan.kalimatTercatat,
                        key: const Key('kalimat_tercatat_hari_ini'),
                        style: tema.textTheme.bodyLarge,
                      ),
                      if (ringkasan.jumlahDitunda > 0 ||
                          ringkasan.jumlahDilewati > 0)
                        Text(
                          tr('Ditunda {p1} · dilewati {p2}', {'p1': ringkasan.jumlahDitunda.toString(), 'p2': ringkasan.jumlahDilewati.toString()}),
                          key: const Key('angka_ditunda_dilewati'),
                          style: tema.textTheme.bodySmall,
                        ),
                      const SizedBox(height: 8),
                      for (final j in ringkasan.jadwal) _barisJadwal(j),
                    ],
                  ],
                ),
                KartuBagian(
                  judul: tr('Tambah obat / vitamin'),
                  ikon: PhosphorIconsDuotone.plusCircle,
                  anak: [
                    TextField(
                      key: const Key('input_nama_obat'),
                      controller: _nama,
                      decoration: InputDecoration(
                        labelText: tr('Nama obat atau vitamin'),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      key: const Key('input_dosis_teks'),
                      controller: _dosisTeks,
                      decoration: InputDecoration(
                        labelText: tr('Dosis sesuai kemasan (teks bebas)'),
                        hintText: tr('Contoh: 1 tablet, sesuai tulisan di kemasan'),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            key: const Key('input_jumlah_per_minum'),
                            controller: _jumlahPerMinum,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: tr('Jumlah per minum'),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            key: const Key('input_satuan_obat'),
                            controller: _satuan,
                            decoration: InputDecoration(
                              labelText: tr('Satuan'),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      children: [
                        for (final s in satuanObatUmum)
                          PilihanCepat(
                            kunci: Key('pilih_satuan_$s'),
                            label: s,
                            terpilih: _satuan.text.trim() == s,
                            onPilih: () => setState(() => _satuan.text = s),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            key: const Key('input_jam_minum'),
                            controller: _jamBaru,
                            decoration: InputDecoration(
                              labelText: tr('Jam minum (HH:mm)'),
                              hintText: tr('Contoh: 08:00'),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton(
                          key: const Key('tambah_jam_minum'),
                          onPressed: _tambahJam,
                          child: Text(tr('Tambah jam')),
                        ),
                      ],
                    ),
                    if (_daftarJam.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        children: [
                          for (final jam in _daftarJam)
                            InputChip(
                              key: Key('jam_dipilih_$jam'),
                              label: Text(jam),
                              onDeleted: () =>
                                  setState(() => _daftarJam.remove(jam)),
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 8),
                    TextField(
                      key: const Key('input_catatan_obat'),
                      controller: _catatan,
                      decoration: InputDecoration(
                        labelText: tr('Catatan (boleh kosong)'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      key: const Key('simpan_obat'),
                      onPressed: _simpanObat,
                      child: Text(tr('Simpan obat')),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      tr('Dosis disimpan apa adanya dari kemasan. Aplikasi tidak menghitung dan tidak menyarankan dosis.'),
                      key: const Key('catatan_dosis'),
                      style: tema.textTheme.bodySmall,
                    ),
                  ],
                ),
                KartuBagian(
                  judul: tr('Daftar obat'),
                  ikon: PhosphorIconsDuotone.pill,
                  anak: [
                    if (_semuaObat.isEmpty)
                      const TeksBelumAdaData()
                    else
                      ..._semuaObat.map((o) => _barisObat(o)),
                  ],
                ),
                KartuBagian(
                  judul: tr('Riwayat 7 hari'),
                  ikon: PhosphorIconsDuotone.clockCounterClockwise,
                  anak: [
                    if (_riwayat.isEmpty)
                      const TeksBelumAdaData()
                    else
                      ..._riwayat.map(
                        (b) => ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            b.namaObat,
                            key: Key('riwayat_obat_${b.catatan.id}'),
                          ),
                          subtitle: Text(
                            tr('{p1} · jam {p2} · tercatat {p3}{p4}', {'p1': (labelTanggalSedang(b.catatan.waktuRencana)).toString(), 'p2': (formatJamHHmm(b.catatan.waktuRencana)).toString(), 'p3': (b.status.label.toLowerCase()).toString(), 'p4': (b.catatan.waktuMinum == null ? '' : ' pukul ${formatJamHHmm(b.catatan.waktuMinum!)}').toString()}),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
    );
  }

  Widget _barisJadwal(JadwalMinumHariIni j) {
    final tema = Theme.of(context);
    final sudah = j.status;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${j.obat.nama} · ${j.jam}',
            key: Key('jadwal_${j.obatId}_${j.jam}'),
            style: tema.textTheme.bodyLarge,
          ),
          Text(
            sudah == null
                ? 'Belum dicatat'
                : '${sudah.label}'
                    '${j.waktuMinum == null ? '' : ' pukul ${formatJamHHmm(j.waktuMinum!)}'}',
            key: Key('status_${j.obatId}_${j.jam}'),
            style: tema.textTheme.bodySmall,
          ),
          Wrap(
            spacing: 6,
            children: [
              FilledButton.tonal(
                key: Key('minum_${j.obatId}_${j.jam}'),
                onPressed: () => _catat(j, StatusMinum.diminum),
                child: Text(tr('Sudah diminum')),
              ),
              OutlinedButton(
                key: Key('tunda_${j.obatId}_${j.jam}'),
                onPressed: () => _catat(j, StatusMinum.ditunda),
                child: Text(tr('Ditunda')),
              ),
              OutlinedButton(
                key: Key('lewati_${j.obatId}_${j.jam}'),
                onPressed: () => _catat(j, StatusMinum.dilewati),
                child: Text(tr('Dilewati')),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// FR-107: isi/ubah sisa obat. Sisa disimpan apa adanya + waktu diperbarui.
  Future<void> _dialogSisa(ObatData o, int dosisHari) async {
    final kendali = TextEditingController(text: o.sisa?.toString() ?? '');
    final hasil = await showDialog<String>(
      context: context,
      builder: (konteks) => AlertDialog(
        title: Text(tr('Sisa {p1}', {'p1': o.nama.toString()})),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr('Satuan: {p1} · dosis per hari: {p2}', {'p1': o.satuan.toString(), 'p2': (dosisHari == 0 ? 'belum ada jadwal' : '$dosisHari ${o.satuan}').toString()})),
            const SizedBox(height: 8),
            TextField(
              key: const Key('input_sisa_obat'),
              controller: kendali,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: tr('Sisa sekarang'),
                isDense: true,
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(konteks).pop(),
            child: Text(tr('Batal')),
          ),
          FilledButton(
            key: const Key('simpan_sisa_obat'),
            onPressed: () => Navigator.of(konteks).pop(kendali.text.trim()),
            child: Text(tr('Simpan')),
          ),
        ],
      ),
    );
    if (hasil == null) return;
    final angka = hasil.trim().isEmpty ? null : int.tryParse(hasil.trim());
    if (angka == null && hasil.trim().isNotEmpty) {
      _pesan('Sisa obat harus berupa angka.');
      return;
    }
    await ref.read(obatRepoProvider).ubahSisa(o.id, angka);
    await _muat();
  }

  Widget _barisObat(ObatData o) {
    final jadwal = _jadwal[o.id] ?? const <JadwalObatData>[];
    final dosis = o.dosisTeks?.trim();
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(o.nama, key: Key('nama_obat_${o.id}')),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tr('{p1} · {p2} {p3} per minum', {'p1': (dosis == null || dosis.isEmpty ? 'Dosis belum diisi' : dosis).toString(), 'p2': o.jumlahPerMinum.toString(), 'p3': o.satuan.toString()}),
            key: Key('dosis_obat_${o.id}'),
          ),
          Text(
            jadwal.isEmpty
                ? 'Belum ada jam minum'
                : 'Jam minum: ${jadwal.map((j) => j.jam).join(', ')}'
                    '${jadwal.every((j) => j.aktif) ? '' : ' (sebagian tidak aktif)'}',
            key: Key('jadwal_obat_${o.id}'),
          ),
          TextButton.icon(
            key: Key('atur_jam_${o.id}'),
            onPressed: () => _aturJam(o),
            icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.clock, size: 18),
            label: Text(tr('Atur jam minum')),
          ),
          // FR-107: perkiraan habis dihitung dari sisa ÷ dosis per hari.
          Builder(builder: (_) {
            final dosisHari = dosisPerHari(
              o.jumlahPerMinum,
              jadwal.where((j) => j.aktif).length,
            );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  kalimatSisa(
                    namaObat: o.nama,
                    sisa: o.sisa,
                    dosisPerHari: dosisHari,
                    satuan: o.satuan,
                    sekarang: widget.jamSekarang?.call() ?? waktuSekarang(),
                  ),
                  key: Key('sisa_obat_${o.id}'),
                ),
                TextButton.icon(
                  key: Key('isi_sisa_${o.id}'),
                  onPressed: () => _dialogSisa(o, dosisHari),
                  icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.package, size: 18),
                  label: Text(o.sisa == null
                      ? 'Isi sisa obat'
                      : 'Ubah sisa (${o.sisa} ${o.satuan})'),
                ),
              ],
            );
          }),
        ],
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            key: Key('ubah_obat_${o.id}'),
            icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.pencilSimple),
            tooltip: tr('Ubah obat'),
            onPressed: () => _ubahObat(o),
          ),
          Switch(
            key: Key('saklar_obat_${o.id}'),
            value: o.aktif,
            onChanged: (v) => _gantiAktif(o, v),
          ),
          IconButton(
            key: Key('hapus_obat_${o.id}'),
            icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.trash),
            tooltip: tr('Hapus obat'),
            onPressed: () => _hapusObat(o),
          ),
        ],
      ),
    );
  }
}
