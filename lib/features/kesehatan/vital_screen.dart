/// Gula darah, HbA1c, dan tekanan darah ber-target.
///
/// Batas aman: batas rentang DIISI PENGGUNA SENDIRI; aplikasi hanya menghitung
/// berapa bacaan yang masuk rentang itu dan rata-ratanya. Tidak ada diagnosis,
/// tidak ada saran obat, tidak ada klaim "normal/abnormal" dari aplikasi.
library;

import 'package:flutter/material.dart';
import 'package:phosphor_glyphs/phosphor_glyphs.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/audit/audit_log.dart';
import '../../core/kesehatan/vital_target.dart';
import '../../core/providers/app_providers.dart';
import '../../core/providers/kesehatan_providers.dart';
import '../../core/utils/bahasa.dart';
import '../../core/utils/tanggal_utils.dart';
import '../../core/utils/waktu.dart';
import '../../data/database/database.dart';
import '../../data/repository/vital_repository.dart';

String _jamTeks(DateTime w) =>
    '${w.day}/${w.month} ${w.hour.toString().padLeft(2, '0')}:'
    '${w.minute.toString().padLeft(2, '0')}';

class VitalScreen extends ConsumerStatefulWidget {
  const VitalScreen({super.key, this.jamSekarang});

  final DateTime Function()? jamSekarang;

  @override
  ConsumerState<VitalScreen> createState() => _VitalScreenState();
}

class _VitalScreenState extends ConsumerState<VitalScreen> {
  bool _memuat = true;
  int _tab = 0;

  List<CatatanKesehatanData> _gula = const <CatatanKesehatanData>[];
  List<CatatanKesehatanData> _tensi = const <CatatanKesehatanData>[];
  List<CatatanKesehatanData> _hba1c = const <CatatanKesehatanData>[];
  TargetVital _target = const TargetVital();

  DateTime get _sekarang => widget.jamSekarang?.call() ?? waktuSekarang();

  @override
  void initState() {
    super.initState();
    _muat();
  }

  Future<void> _muat() async {
    final repo = ref.read(repoVitalProvider);
    final gula = await repo.daftarGula();
    final tensi = await repo.daftarTensi();
    final hba1c = await repo.daftarHba1c();
    final target = await repo.bacaTarget();
    if (!mounted) return;
    setState(() {
      _gula = gula;
      _tensi = tensi;
      _hba1c = hba1c;
      _target = target;
      _memuat = false;
    });
  }

  void _pesan(String teks) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(teks)));
  }

  // ── target ──────────────────────────────────────────────────────────────
  Future<void> _aturTarget() async {
    final t = _target;
    final puasaMin = TextEditingController(text: '${t.gulaPuasaMin}');
    final puasaMaks = TextEditingController(text: '${t.gulaPuasaMaks}');
    final sesudah = TextEditingController(text: '${t.gulaSesudahMaks}');
    final sis = TextEditingController(text: '${t.sistolikMaks}');
    final dia = TextEditingController(text: '${t.diastolikMaks}');

    final bool? simpan = await showDialog<bool>(
      context: context,
      builder: (k) => AlertDialog(
        title: Text(tr('Atur target')),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(tr('Angka batas diisi Anda sendiri, bukan dari aplikasi.'),
                  style: const TextStyle(fontSize: 12)),
              TextField(
                key: const Key('target_puasa_min'),
                controller: puasaMin,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: tr('Gula puasa — batas bawah')),
              ),
              TextField(
                key: const Key('target_puasa_maks'),
                controller: puasaMaks,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: tr('Gula puasa — batas atas')),
              ),
              TextField(
                key: const Key('target_sesudah_maks'),
                controller: sesudah,
                keyboardType: TextInputType.number,
                decoration:
                    InputDecoration(labelText: tr('Gula sesudah makan — batas atas')),
              ),
              TextField(
                key: const Key('target_sistolik_maks'),
                controller: sis,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: tr('Tekanan darah — sistolik maks')),
              ),
              TextField(
                key: const Key('target_diastolik_maks'),
                controller: dia,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: tr('Tekanan darah — diastolik maks')),
              ),
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(k).pop(false),
            child: Text(tr('Batal')),
          ),
          FilledButton(
            key: const Key('simpan_target'),
            onPressed: () => Navigator.of(k).pop(true),
            child: Text(tr('Simpan perubahan')),
          ),
        ],
      ),
    );
    if (simpan != true) return;

    int? a(TextEditingController c) => int.tryParse(c.text.trim());
    final baru = TargetVital(
      gulaPuasaMin: a(puasaMin) ?? t.gulaPuasaMin,
      gulaPuasaMaks: a(puasaMaks) ?? t.gulaPuasaMaks,
      gulaSesudahMaks: a(sesudah) ?? t.gulaSesudahMaks,
      sistolikMaks: a(sis) ?? t.sistolikMaks,
      diastolikMaks: a(dia) ?? t.diastolikMaks,
    );
    try {
      await ref.read(repoVitalProvider).simpanTarget(baru);
    } on GalatVital catch (e) {
      _pesan(e.pesan);
      return;
    }
    await _muat();
  }

  // ── form gula ───────────────────────────────────────────────────────────
  Future<void> _formGula([CatatanKesehatanData? ada]) async {
    final repo = ref.read(repoVitalProvider);
    final angka = TextEditingController(
        text: ada == null ? '' : '${ada.nilai.round()}');
    final catatan = TextEditingController(text: ada?.catatan ?? '');
    String? konteks = ada?.konteks;
    DateTime waktu = ada?.waktu ?? _sekarang;

    final bool? simpan = await showDialog<bool>(
      context: context,
      builder: (k) => StatefulBuilder(
        builder: (k, ubah) => AlertDialog(
          title: Text(ada == null ? tr('Catat gula darah') : tr('Ubah gula darah')),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                TextField(
                  key: const Key('gula_nilai'),
                  controller: angka,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: tr('Gula darah (mg/dL)')),
                ),
                const SizedBox(height: 8),
                Text(tr('Konteks (boleh dilewati)'),
                    style: const TextStyle(fontSize: 12)),
                Wrap(
                  spacing: 6,
                  children: <Widget>[
                    for (final c in konteksGula)
                      ChoiceChip(
                        key: Key('gula_konteks_$c'),
                        label: Text(tr(c)),
                        selected: konteks == c,
                        onSelected: (_) =>
                            ubah(() => konteks = konteks == c ? null : c),
                      ),
                  ],
                ),
                OutlinedButton.icon(
                  key: const Key('gula_waktu'),
                  icon: const PhosphorDuotoneIcon(
                      PhosphorIconsDuotone.calendarBlank),
                  label: Text(tr('Waktu: {p1}', {'p1': _jamTeks(waktu)})),
                  onPressed: () async {
                    final pilih = await showDatePicker(
                      context: k,
                      initialDate: waktu,
                      firstDate: DateTime(_sekarang.year - 3),
                      lastDate: DateTime(_sekarang.year + 1),
                    );
                    if (pilih != null) {
                      ubah(() => waktu = DateTime(pilih.year, pilih.month,
                          pilih.day, _sekarang.hour, _sekarang.minute));
                    }
                  },
                ),
                TextField(
                  key: const Key('gula_catatan'),
                  controller: catatan,
                  decoration: InputDecoration(labelText: tr('Catatan (opsional)')),
                ),
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(k).pop(false),
              child: Text(tr('Batal')),
            ),
            FilledButton(
              key: const Key('simpan_gula'),
              onPressed: () => Navigator.of(k).pop(true),
              child: Text(tr('Simpan')),
            ),
          ],
        ),
      ),
    );
    if (simpan != true) return;

    final nilai = double.tryParse(angka.text.trim().replaceAll(',', '.'));
    if (nilai == null) {
      _pesan(tr('Angka gula darah belum diisi dengan benar.'));
      return;
    }
    try {
      if (ada == null) {
        await repo.tambahGula(
          nilai: nilai,
          waktu: waktu,
          konteks: konteks,
          catatan: catatan.text,
        );
        await catatAuditAman(
          ref.read(databaseProvider),
          modul: ModulAudit.kesehatan,
          aksi: AksiAudit.buat,
          entitas: 'gula_darah',
          ringkas: 'Gula darah dicatat (${nilai.round()} mg/dL).',
        );
      } else {
        await repo.ubah(
          ada.id,
          nilai: nilai,
          konteks: konteks ?? '',
          catatan: catatan.text,
          waktu: waktu,
        );
      }
    } on GalatVital catch (e) {
      _pesan(e.pesan);
      return;
    }
    await _muat();
  }

  // ── form tensi ──────────────────────────────────────────────────────────
  Future<void> _formTensi([CatatanKesehatanData? ada]) async {
    final repo = ref.read(repoVitalProvider);
    final atas = TextEditingController(
        text: ada == null ? '' : '${ada.nilai.round()}');
    final bawah = TextEditingController(
        text: ada?.nilaiKedua == null ? '' : '${ada!.nilaiKedua!.round()}');
    final catatan = TextEditingController(text: ada?.catatan ?? '');
    DateTime waktu = ada?.waktu ?? _sekarang;

    final bool? simpan = await showDialog<bool>(
      context: context,
      builder: (k) => StatefulBuilder(
        builder: (k, ubah) => AlertDialog(
          title: Text(ada == null
              ? tr('Catat tekanan darah')
              : tr('Ubah tekanan darah')),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                TextField(
                  key: const Key('tensi_sistolik'),
                  controller: atas,
                  keyboardType: TextInputType.number,
                  decoration:
                      InputDecoration(labelText: tr('Sistolik (angka atas)')),
                ),
                TextField(
                  key: const Key('tensi_diastolik'),
                  controller: bawah,
                  keyboardType: TextInputType.number,
                  decoration:
                      InputDecoration(labelText: tr('Diastolik (angka bawah)')),
                ),
                OutlinedButton.icon(
                  key: const Key('tensi_waktu'),
                  icon: const PhosphorDuotoneIcon(
                      PhosphorIconsDuotone.calendarBlank),
                  label: Text(tr('Waktu: {p1}', {'p1': _jamTeks(waktu)})),
                  onPressed: () async {
                    final pilih = await showDatePicker(
                      context: k,
                      initialDate: waktu,
                      firstDate: DateTime(_sekarang.year - 3),
                      lastDate: DateTime(_sekarang.year + 1),
                    );
                    if (pilih != null) {
                      ubah(() => waktu = DateTime(pilih.year, pilih.month,
                          pilih.day, _sekarang.hour, _sekarang.minute));
                    }
                  },
                ),
                TextField(
                  key: const Key('tensi_catatan'),
                  controller: catatan,
                  decoration: InputDecoration(labelText: tr('Catatan (opsional)')),
                ),
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(k).pop(false),
              child: Text(tr('Batal')),
            ),
            FilledButton(
              key: const Key('simpan_tensi'),
              onPressed: () => Navigator.of(k).pop(true),
              child: Text(tr('Simpan')),
            ),
          ],
        ),
      ),
    );
    if (simpan != true) return;

    final s = int.tryParse(atas.text.trim());
    final d = int.tryParse(bawah.text.trim());
    if (s == null || d == null) {
      _pesan(tr('Isi angka atas dan angka bawah, contoh 120 dan 80.'));
      return;
    }
    try {
      if (ada == null) {
        await repo.tambahTensi(
          sistolik: s,
          diastolik: d,
          waktu: waktu,
          catatan: catatan.text,
        );
        await catatAuditAman(
          ref.read(databaseProvider),
          modul: ModulAudit.kesehatan,
          aksi: AksiAudit.buat,
          entitas: 'tekanan_darah',
          ringkas: 'Tekanan darah dicatat ($s/$d mmHg).',
        );
      } else {
        await repo.ubah(ada.id,
            nilai: s.toDouble(),
            nilaiKedua: d.toDouble(),
            catatan: catatan.text,
            waktu: waktu);
      }
    } on GalatVital catch (e) {
      _pesan(e.pesan);
      return;
    }
    await _muat();
  }

  Future<void> _formHba1c() async {
    final angka = TextEditingController();
    final bool? simpan = await showDialog<bool>(
      context: context,
      builder: (k) => AlertDialog(
        title: Text(tr('Catat HbA1c')),
        content: TextField(
          key: const Key('hba1c_nilai'),
          controller: angka,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: tr('HbA1c (%)')),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(k).pop(false),
            child: Text(tr('Batal')),
          ),
          FilledButton(
            key: const Key('simpan_hba1c'),
            onPressed: () => Navigator.of(k).pop(true),
            child: Text(tr('Simpan')),
          ),
        ],
      ),
    );
    if (simpan != true) return;
    final nilai = double.tryParse(angka.text.trim().replaceAll(',', '.'));
    if (nilai == null) {
      _pesan(tr('HbA1c ditulis dalam persen, contoh 6.5.'));
      return;
    }
    try {
      await ref
          .read(repoVitalProvider)
          .tambahHba1c(nilai: nilai, waktu: _sekarang);
    } on GalatVital catch (e) {
      _pesan(e.pesan);
      return;
    }
    await _muat();
  }

  Future<void> _hapus(CatatanKesehatanData c) async {
    final ya = await showDialog<bool>(
      context: context,
      builder: (k) => AlertDialog(
        title: Text(tr('Hapus bacaan ini?')),
        content: Text(tr('Bacaan tanggal {p1} dihapus dan tidak ikut dihitung lagi.',
            {'p1': fmtTanggalAman(c.waktu)})),
        actions: <Widget>[
          TextButton(
            key: const Key('batal_hapus_vital'),
            onPressed: () => Navigator.of(k).pop(false),
            child: Text(tr('Batal')),
          ),
          FilledButton(
            key: const Key('konfirmasi_hapus_vital'),
            onPressed: () => Navigator.of(k).pop(true),
            child: Text(tr('Hapus')),
          ),
        ],
      ),
    );
    if (ya != true) return;
    await ref.read(repoVitalProvider).hapus(c.id);
    if (!mounted) return;
    await _muat();
  }

  // ── tampilan ────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('Gula darah & tekanan darah')),
        actions: <Widget>[
          IconButton(
            key: const Key('atur_target'),
            tooltip: tr('Atur target'),
            icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.target),
            onPressed: _aturTarget,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: Key(_tab == 0 ? 'tambah_gula' : 'tambah_tensi'),
        onPressed: () => _tab == 0 ? _formGula() : _formTensi(),
        icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.plus),
        label: Text(_tab == 0 ? tr('Catat gula darah') : tr('Catat tekanan darah')),
      ),
      body: _memuat
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
              children: <Widget>[
                SegmentedButton<int>(
                  segments: <ButtonSegment<int>>[
                    ButtonSegment<int>(
                      value: 0,
                      label: Text(tr('Gula darah'),
                          key: const Key('tab_gula')),
                    ),
                    ButtonSegment<int>(
                      value: 1,
                      label: Text(tr('Tekanan darah'),
                          key: const Key('tab_tensi')),
                    ),
                  ],
                  selected: <int>{_tab},
                  onSelectionChanged: (s) => setState(() => _tab = s.first),
                ),
                const SizedBox(height: 8),
                if (_tab == 0) ..._isiGula(tema) else ..._isiTensi(tema),
                const SizedBox(height: 8),
                Text(
                  tr('Aplikasi hanya menghitung berapa bacaan yang masuk batas target yang Anda isi sendiri. Ini bukan diagnosis dan bukan saran obat.'),
                  key: const Key('catatan_vital'),
                  style: tema.textTheme.bodySmall,
                ),
              ],
            ),
    );
  }

  List<Widget> _isiGula(ThemeData tema) {
    final t = _target;
    final nilai = <double>[for (final g in _gula) g.nilai];
    final puasa = <double>[
      for (final g in _gula)
        if (g.konteks == 'Puasa') g.nilai,
    ];
    final lain = <double>[
      for (final g in _gula)
        if (g.konteks != 'Puasa') g.nilai,
    ];
    final semuaPuasa = hitungRentang(puasa,
        min: t.gulaPuasaMin.toDouble(), maks: t.gulaPuasaMaks.toDouble());
    final semuaLain = hitungRentang(lain,
        min: 0, maks: t.gulaSesudahMaks.toDouble());
    final totalDalam = semuaPuasa.dalamRentang + semuaLain.dalamRentang;
    final total = semuaPuasa.jumlah + semuaLain.jumlah;
    final persen = total == 0 ? null : (totalDalam / total) * 100;
    final rerata = hitungRentang(nilai, min: 0, maks: 1000000).rataRata;

    return <Widget>[
      Card(
        key: const Key('ringkas_gula'),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                persen == null
                    ? tr('Belum ada bacaan gula darah')
                    : tr('Dalam rentang {p1}% ({p2} dari {p3} bacaan)', {
                        'p1': '${persen.round()}',
                        'p2': '$totalDalam',
                        'p3': '$total',
                      }),
                key: const Key('ringkas_gula_teks'),
                style: tema.textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                rerata == null
                    ? tr('Rata-rata belum bisa dihitung')
                    : tr('Rata-rata {p1} mg/dL', {'p1': '${rerata.round()}'}),
                key: const Key('rata_gula'),
              ),
              Text(
                tr('Batas: puasa {p1}–{p2} · sesudah makan ≤ {p3} mg/dL', {
                  'p1': '${t.gulaPuasaMin}',
                  'p2': '${t.gulaPuasaMaks}',
                  'p3': '${t.gulaSesudahMaks}',
                }),
                key: const Key('batas_gula'),
                style: tema.textTheme.bodySmall,
              ),
              const Divider(),
              Text(
                _hba1c.isEmpty
                    ? tr('HbA1c belum dicatat')
                    : tr('HbA1c terakhir {p1}% ({p2})', {
                        'p1': _hba1c.first.nilai.toStringAsFixed(1),
                        'p2': fmtTanggalAman(_hba1c.first.waktu),
                      }),
                key: const Key('hba1c_terakhir'),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  key: const Key('tambah_hba1c'),
                  onPressed: _formHba1c,
                  icon: const PhosphorDuotoneIcon(
                      PhosphorIconsDuotone.drop, size: 18),
                  label: Text(tr('Catat HbA1c')),
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 8),
      if (_gula.isNotEmpty) _grafik(tema, _gula.take(14).toList().reversed.toList(), true),
      const SizedBox(height: 8),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(tr('Riwayat gula darah'), style: tema.textTheme.titleMedium),
              if (_gula.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(tr('Belum ada bacaan gula darah'),
                      key: const Key('gula_kosong')),
                )
              else
                for (final g in _gula.take(30)) _baris(tema, g, true),
            ],
          ),
        ),
      ),
    ];
  }

  List<Widget> _isiTensi(ThemeData tema) {
    final t = _target;
    final dalam = _tensi
        .where((e) =>
            e.nilaiKedua != null &&
            tensiDalamRentang(e.nilai.round(), e.nilaiKedua!.round(), t))
        .length;
    final total = _tensi.where((e) => e.nilaiKedua != null).length;
    final persen = total == 0 ? null : (dalam / total) * 100;
    final semua = _tensi.where((e) => e.nilaiKedua != null).toList();
    final rataSis = semua.isEmpty
        ? null
        : semua.map((e) => e.nilai).reduce((a, b) => a + b) / semua.length;
    final rataDia = semua.isEmpty
        ? null
        : semua.map((e) => e.nilaiKedua!).reduce((a, b) => a + b) / semua.length;

    return <Widget>[
      Card(
        key: const Key('ringkas_tensi'),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                persen == null
                    ? tr('Belum ada bacaan tekanan darah')
                    : tr('Dalam rentang {p1}% ({p2} dari {p3} bacaan)', {
                        'p1': '${persen.round()}',
                        'p2': '$dalam',
                        'p3': '$total',
                      }),
                key: const Key('ringkas_tensi_teks'),
                style: tema.textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                rataSis == null
                    ? tr('Rata-rata belum bisa dihitung')
                    : tr('Rata-rata {p1}/{p2} mmHg', {
                        'p1': '${rataSis.round()}',
                        'p2': '${rataDia!.round()}',
                      }),
                key: const Key('rata_tensi'),
              ),
              Text(
                tr('Batas: sistolik ≤ {p1} · diastolik ≤ {p2} mmHg', {
                  'p1': '${t.sistolikMaks}',
                  'p2': '${t.diastolikMaks}',
                }),
                key: const Key('batas_tensi'),
                style: tema.textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 8),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(tr('Riwayat tekanan darah'), style: tema.textTheme.titleMedium),
              if (_tensi.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(tr('Belum ada bacaan tekanan darah'),
                      key: const Key('tensi_kosong')),
                )
              else
                for (final g in _tensi.take(30)) _baris(tema, g, false),
            ],
          ),
        ),
      ),
    ];
  }

  Widget _grafik(ThemeData tema, List<CatatanKesehatanData> data, bool gula) {
    final t = _target;
    final maks = data
        .map((e) => e.nilai)
        .fold<double>(1, (a, b) => a > b ? a : b);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(tr('14 bacaan terakhir'), style: tema.textTheme.titleMedium),
            const SizedBox(height: 8),
            SizedBox(
              height: 120,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  for (final e in data)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: Tooltip(
                          message: '${e.nilai.round()}',
                          child: Container(
                            key: Key('bar_${gula ? 'gula' : 'tensi'}_${e.id}'),
                            height: 110 * (e.nilai / maks).clamp(0.05, 1.0),
                            decoration: BoxDecoration(
                              color: _masuk(e, t, gula)
                                  ? tema.colorScheme.primary
                                  : tema.colorScheme.error,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  bool _masuk(CatatanKesehatanData e, TargetVital t, bool gula) {
    if (!gula) {
      if (e.nilaiKedua == null) return false;
      return tensiDalamRentang(e.nilai.round(), e.nilaiKedua!.round(), t);
    }
    final b = batasGula(e.konteks, t);
    return e.nilai >= b[0] && e.nilai <= b[1];
  }

  Widget _baris(ThemeData tema, CatatanKesehatanData c, bool gula) {
    final teks = gula
        ? '${c.nilai.round()} mg/dL'
        : '${c.nilai.round()}/${c.nilaiKedua?.round() ?? '-'} mmHg';
    return ListTile(
      key: Key('${gula ? 'gula' : 'tensi'}_${c.id}'),
      contentPadding: EdgeInsets.zero,
      dense: true,
      title: Text(teks),
      subtitle: Text(<String>[
        _jamTeks(c.waktu),
        if ((c.konteks ?? '').isNotEmpty) tr(c.konteks!),
        if ((c.catatan ?? '').isNotEmpty) c.catatan!,
      ].join(' · ')),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          IconButton(
            key: Key('${gula ? 'ubah_gula' : 'ubah_tensi'}_${c.id}'),
            tooltip: tr('Ubah'),
            icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.pencilSimple),
            onPressed: () => gula ? _formGula(c) : _formTensi(c),
          ),
          IconButton(
            key: Key('${gula ? 'hapus_gula' : 'hapus_tensi'}_${c.id}'),
            tooltip: tr('Hapus'),
            icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.trash),
            onPressed: () => _hapus(c),
          ),
        ],
      ),
    );
  }
}
