/// Impor dari Health Connect: langkah kaki, detak jantung, tidur.
///
/// Batas jelas: aplikasi HANYA MEMBACA. Tidak ada yang dikirim balik ke Health
/// Connect, tidak ada unggahan ke server — datanya masuk ke basis data lokal
/// seperti catatan yang diketik sendiri.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phosphor_glyphs/phosphor_glyphs.dart';

import '../../core/kesehatan/health_connect.dart';
import '../../core/kesehatan/impor_kesehatan.dart';
import '../../core/utils/bahasa.dart';
import '../../core/utils/waktu.dart';
import 'provider_kesehatan.dart';

class ImporKesehatanScreen extends ConsumerStatefulWidget {
  const ImporKesehatanScreen({super.key, this.jamSekarang});

  final DateTime Function()? jamSekarang;

  @override
  ConsumerState<ImporKesehatanScreen> createState() =>
      _ImporKesehatanScreenState();
}

class _ImporKesehatanScreenState extends ConsumerState<ImporKesehatanScreen> {
  bool _memuat = true;
  bool _sibuk = false;
  StatusKesehatan? _status;
  int _izin = 0;
  int _hari = 14;
  RingkasImpor? _ringkas;
  String? _galat;

  DateTime get _sekarang => widget.jamSekarang?.call() ?? waktuSekarang();

  @override
  void initState() {
    super.initState();
    _muat();
  }

  Future<void> _muat() async {
    final hc = ref.read(healthConnectProvider);
    try {
      final s = await hc.status();
      var izin = 0;
      if (s.tersedia) {
        izin = (await hc.izinDiberikan()).length;
      }
      if (!mounted) return;
      setState(() {
        _status = s;
        _izin = izin;
        _memuat = false;
      });
    } on PlatformException catch (e) {
      if (!mounted) return;
      setState(() {
        _galat = e.message ?? tr('Health Connect tidak menjawab.');
        _memuat = false;
      });
    }
  }

  Future<void> _mintaIzin() async {
    if (_sibuk) return;
    setState(() {
      _sibuk = true;
      _galat = null;
    });
    try {
      final diberi = await ref.read(healthConnectProvider).mintaIzin();
      if (!mounted) return;
      setState(() {
        _izin = diberi.length;
        _sibuk = false;
      });
    } on PlatformException catch (e) {
      if (!mounted) return;
      setState(() {
        _galat = e.message ?? tr('Layar izin Health Connect tidak bisa dibuka.');
        _sibuk = false;
      });
    }
  }

  Future<void> _impor() async {
    if (_sibuk) return;
    setState(() {
      _sibuk = true;
      _galat = null;
      _ringkas = null;
    });
    try {
      final hc = ref.read(healthConnectProvider);
      final sampai = _sekarang;
      final sejak = sampai.subtract(Duration(days: _hari - 1));
      final hasil = await hc.baca(sejak: sejak, sampai: sampai);
      if (!hasil.tersedia) {
        if (!mounted) return;
        setState(() {
          _galat = tr('Health Connect belum siap di HP ini.');
          _sibuk = false;
        });
        return;
      }
      final ringkas = await ref.read(imporKesehatanProvider).simpan(hasil);
      if (!mounted) return;
      setState(() {
        _ringkas = ringkas;
        _sibuk = false;
      });
    } on PlatformException catch (e) {
      if (!mounted) return;
      setState(() {
        _galat = e.code == 'izin_kurang'
            ? tr('Izin Health Connect belum diberikan. Tekan "Izinkan akses" dulu.')
            : (e.message ?? tr('Health Connect tidak menjawab.'));
        _sibuk = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final s = _status;
    final siap = s?.tersedia == true;

    return Scaffold(
      appBar: AppBar(title: Text(tr('Impor dari Health Connect'))),
      body: _memuat
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 32),
              children: <Widget>[
                Card(
                  key: const Key('status_hc'),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            PhosphorDuotoneIcon(
                              siap
                                  ? PhosphorIconsDuotone.checkCircle
                                  : PhosphorIconsDuotone.warningCircle,
                              size: 22,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                siap
                                    ? tr('Health Connect siap dipakai.')
                                    : (s?.kode == hcPerluPerbarui
                                        ? tr('Health Connect perlu diperbarui dulu.')
                                        : tr('Health Connect tidak ada di HP ini.')),
                                key: const Key('status_hc_teks'),
                                style: tema.textTheme.titleSmall,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        if (siap)
                          Text(
                            tr('Izin diberikan: {p1} dari 3 (langkah, detak jantung, tidur)', {
                              'p1': '$_izin',
                            }),
                            key: const Key('jumlah_izin'),
                          ),
                        if (!siap)
                          Text(
                            tr('HP perlu Health Connect (bawaan Android 14 ke atas, atau dipasang dari Play Store). Tanpa itu menu ini tidak bisa membaca apa pun.'),
                            style: tema.textTheme.bodySmall,
                          ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: <Widget>[
                            FilledButton.icon(
                              key: const Key('minta_izin'),
                              onPressed: siap && !_sibuk ? _mintaIzin : null,
                              icon: const PhosphorDuotoneIcon(
                                  PhosphorIconsDuotone.shieldCheck, size: 18),
                              label: Text(tr('Izinkan akses')),
                            ),
                            OutlinedButton.icon(
                              key: const Key('impor_sekarang'),
                              onPressed: siap && !_sibuk ? _impor : null,
                              icon: const PhosphorDuotoneIcon(
                                  PhosphorIconsDuotone.downloadSimple, size: 18),
                              label: Text(tr('Impor sekarang')),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(tr('Berapa hari ke belakang'), style: tema.textTheme.titleSmall),
                const SizedBox(height: 6),
                SegmentedButton<int>(
                  segments: <ButtonSegment<int>>[
                    for (final h in const <int>[7, 14, 30])
                      ButtonSegment<int>(
                        value: h,
                        label: Text(tr('{p1} hari', {'p1': '$h'}),
                            key: Key('hari_$h')),
                      ),
                  ],
                  selected: <int>{_hari},
                  onSelectionChanged: (p) => setState(() => _hari = p.first),
                ),
                const SizedBox(height: 12),
                if (_galat != null)
                  Card(
                    key: const Key('galat_hc'),
                    color: tema.colorScheme.errorContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(_galat!, key: const Key('galat_hc_teks')),
                    ),
                  ),
                if (_ringkas != null) _kartuRingkas(tema, _ringkas!),
                const SizedBox(height: 8),
                Text(
                  tr('Aplikasi hanya membaca dari Health Connect dan tidak menulis apa pun ke sana. Data masuk ke catatan di HP ini, sama seperti bila diketik sendiri.'),
                  key: const Key('catatan_impor'),
                  style: tema.textTheme.bodySmall,
                ),
              ],
            ),
    );
  }

  Widget _kartuRingkas(ThemeData tema, RingkasImpor r) {
    final baris = <String>[
      if (r.langkahBaru + r.langkahDiperbarui > 0)
        tr('Langkah kaki: {p1} hari baru, {p2} hari diperbarui', {
          'p1': '${r.langkahBaru}',
          'p2': '${r.langkahDiperbarui}',
        }),
      if (r.detakBaru + r.detakDiperbarui > 0)
        tr('Detak jantung: {p1} hari baru, {p2} hari diperbarui', {
          'p1': '${r.detakBaru}',
          'p2': '${r.detakDiperbarui}',
        }),
      if (r.tidurBaru + r.tidurDiperbarui > 0)
        tr('Tidur: {p1} malam baru, {p2} malam diperbarui', {
          'p1': '${r.tidurBaru}',
          'p2': '${r.tidurDiperbarui}',
        }),
      if (r.tidurDilewati > 0)
        tr('{p1} malam dilewati karena sudah Anda catat sendiri.', {
          'p1': '${r.tidurDilewati}',
        }),
    ];
    return Card(
      key: const Key('ringkas_impor'),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              r.adaPerubahan
                  ? tr('Hasil impor')
                  : tr('Tidak ada data baru untuk disimpan'),
              key: const Key('ringkas_impor_judul'),
              style: tema.textTheme.titleSmall,
            ),
            const SizedBox(height: 4),
            for (final b in baris)
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text(b, key: const Key('ringkas_impor_baris')),
              ),
          ],
        ),
      ),
    );
  }
}
