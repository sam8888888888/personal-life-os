/// Gelombang 3 — layar kode pulih.
///
/// Kode pulih adalah satu-satunya jalan membuka data di HP baru kalau perangkat
/// pertama hilang. Karena itu ada dua layar:
/// * [KodePulihTampilScreen] — menampilkan kode SEKALI sesudah akun pertama dibuat,
///   dengan peringatan bahwa kode ini tidak bisa dilihat lagi dari server.
/// * [KodePulihMasukScreen] — meminta kode saat HP baru ingin membuka data.
///
/// Layar ini TIDAK memutuskan apa pun soal enkripsi: ia hanya menampilkan &
/// meminta teks. Yang memvalidasi kode tetap `kunciDariKodeRecovery` (Dart murni,
/// ada ujinya), supaya layar tidak bisa "mengklaim kode benar" sendiri.
library;

import 'package:flutter/material.dart';
import 'package:phosphor_glyphs/phosphor_glyphs.dart';
import 'package:flutter/services.dart';

import '../../core/sinkron/enkripsi_perangkat.dart';
import '../../core/utils/bahasa.dart';

/// Kunci penanda untuk uji widget.
const Key kKeyKodePulih = Key('kode_pulih_teks');
const Key kKeyKodePulihCatat = Key('kode_pulih_catat');
const Key kKeyKodePulihLanjut = Key('kode_pulih_lanjut');
const Key kKeyKodePulihIsian = Key('kode_pulih_isian');
const Key kKeyKodePulihKirim = Key('kode_pulih_kirim');
const Key kKeyKodePulihGalat = Key('kode_pulih_galat');

/// Menampilkan kode pulih sekali (hasil `HasilKunci.kodePulihBaru`).
class KodePulihTampilScreen extends StatefulWidget {
  const KodePulihTampilScreen({super.key, required this.kode, this.namaAkun});

  final String kode;
  final String? namaAkun;

  @override
  State<KodePulihTampilScreen> createState() => _KodePulihTampilScreenState();
}

class _KodePulihTampilScreenState extends State<KodePulihTampilScreen> {
  bool _sudahDicatat = false;

  @override
  Widget build(BuildContext context) {
    final kelompok = widget.kode.split('-');
    return Scaffold(
      appBar: AppBar(title: Text(tr('Kode pulih Anda'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Catat kode ini sekarang',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Kode ini satu-satunya jalan membuka data Anda kalau HP ini '
                    'hilang. Server TIDAK menyimpan kodenya — kalau hilang, data '
                    'tidak bisa dibuka lagi.',
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: Theme.of(context).colorScheme.outlineVariant,
                      ),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: SelectableText(
                      widget.kode,
                      key: kKeyKodePulih,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 16,
                        height: 1.6,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Kode terdiri dari ${kelompok.length} kelompok '
                    '(4 karakter per kelompok) dan diakhiri satu karakter pemeriksa — '
                    'salah ketik langsung ketahuan.'
                    '${widget.namaAkun == null ? '' : ' Akun: ${widget.namaAkun}.'}',
                    style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(context).colorScheme.outline,
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    key: const Key('kode_pulih_salin'),
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: widget.kode));
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(tr('Kode pulih disalin.'))),
                      );
                    },
                    icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.copy),
                    label: Text(tr('Salin kode')),
                  ),
                ],
              ),
            ),
          ),
          CheckboxListTile(
            key: kKeyKodePulihCatat,
            value: _sudahDicatat,
            onChanged: (v) => setState(() => _sudahDicatat = v ?? false),
            title: Text(tr('Saya sudah mencatat kode ini di tempat aman')),
          ),
          const SizedBox(height: 8),
          FilledButton(
            key: kKeyKodePulihLanjut,
            onPressed: _sudahDicatat ? () => Navigator.of(context).pop(true) : null,
            child: Text(tr('Lanjut')),
          ),
        ],
      ),
    );
  }
}

/// Meminta kode pulih di HP baru. Mengembalikan kode (sudah dirapikan) atau null.
class KodePulihMasukScreen extends StatefulWidget {
  const KodePulihMasukScreen({super.key, this.pesan});

  /// Penjelasan dari pemanggil (mis. "HP ini belum terdaftar").
  final String? pesan;

  @override
  State<KodePulihMasukScreen> createState() => _KodePulihMasukScreenState();
}

class _KodePulihMasukScreenState extends State<KodePulihMasukScreen> {
  final _isian = TextEditingController();
  String? _galat;

  @override
  void dispose() {
    _isian.dispose();
    super.dispose();
  }

  void _kirim() {
    final kode = _isian.text;
    if (kunciDariKodeRecovery(kode) == null) {
      setState(() => _galat = 'Kode pulih belum benar (53 karakter: 13 kelompok '
          '+ 1 karakter pemeriksa). '
          'Periksa penulisannya.');
      return;
    }
    Navigator.of(context).pop(kode);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr('Masukkan kode pulih'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Buka data di HP ini',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Text(widget.pesan ??
                      'Masukkan kode pulih yang Anda catat saat pertama kali '
                          'membuat akun.'),
                  const SizedBox(height: 16),
                  TextField(
                    key: kKeyKodePulihIsian,
                    controller: _isian,
                    autocorrect: false,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: tr('Kode pulih'),
                      hintText: tr('ABCD-EFGH-...'),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  if (_galat != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _galat!,
                      key: kKeyKodePulihGalat,
                      style: TextStyle(color: Theme.of(context).colorScheme.error),
                    ),
                  ],
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    key: kKeyKodePulihKirim,
                    onPressed: _kirim,
                    icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.key),
                    label: Text(tr('Buka data')),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
