/// FR-152 — bagian Pengaturan untuk bahasa & kurs.
///
/// Bahasa memakai lapisan `core/utils/bahasa.dart`; kurs disimpan bersama
/// sumber & waktunya (tidak pernah menampilkan angka kurs tanpa keduanya).
library;

import 'package:flutter/material.dart';
import 'package:phosphor_glyphs/phosphor_glyphs.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/bahasa.dart';
import '../../core/providers/app_providers.dart';
import '../../core/utils/kurs.dart';
import '../../core/providers/batch10_providers.dart';
import '../../data/database/database.dart';
import '../../data/repository/kurs_repository.dart';
import '../../core/theme/app_tema.dart';

/// Kunci baris bahasa di tabel `pengaturan`.
const String kunciBahasa = 'bahasa';

Future<Bahasa> bacaBahasa(AppDatabase db) async {
  try {
    final baris = await (db.select(db.pengaturan)
          ..where((p) => p.kunci.equals(kunciBahasa)))
        .getSingleOrNull();
    return bahasaDariKode(baris?.nilai);
  } catch (_) {
    return Bahasa.indonesia;
  }
}

Future<void> simpanBahasa(AppDatabase db, Bahasa b) async {
  await db.into(db.pengaturan).insertOnConflictUpdate(
      PengaturanCompanion.insert(kunci: kunciBahasa, nilai: b.kode));
  pakaiBahasa(b);
}

final bahasaProvider = FutureProvider<Bahasa>((ref) async {
  final b = await bacaBahasa(ref.watch(databaseProvider));
  pakaiBahasa(b);
  return b;
});

/// Kartu pilihan bahasa (dipakai di layar Pengaturan).
class PilihanBahasa extends ConsumerWidget {
  const PilihanBahasa({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sekarang = ref.watch(bahasaProvider).value ?? bahasaAktif;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(tr('pengaturan.bahasa'),
          style: AppTema.judul(ukuran: 18, warna: AppTema.tinta)),
      const SizedBox(height: 6),
      Text(tr('{p1}: teks kerangka aplikasi, Pengaturan, dan seluruh layar mengikuti pilihan ini. {p2} kalimat sudah diterjemahkan ke tiga bahasa; nama diri (nama orang, nama tempat) dan angka tetap ditulis apa adanya.', {'p1': (tr('pengaturan.bahasa')).toString(), 'p2': jumlahKunciKamus.toString()}),
          style: AppTema.isi(ukuran: 12.5, warna: AppTema.tintaRedup)),
      const SizedBox(height: 12),
      DropdownButtonFormField<Bahasa>(style: AppTema.gayaIsiIsian, 
        key: const Key('pilih_bahasa'),
        isExpanded: true,
        initialValue: sekarang,
        decoration: InputDecoration(labelText: tr('pengaturan.bahasa')),
        items: Bahasa.values
            .map((b) => DropdownMenuItem(value: b, child: Text(b.label)))
            .toList(),
        onChanged: (b) async {
          if (b == null) return;
          await simpanBahasa(ref.read(databaseProvider), b);
          ref.invalidate(bahasaProvider);
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('${tr('pengaturan.bahasa')}: ${b.label}')));
          }
        },
      ),
    ]);
  }
}

/// Kartu kurs: menampilkan sumber & waktu, tombol ambil terbaru, dan isi manual.
/// Kurs tersimpan — lewat provider (P3-6).
final kursProvider =
    FutureProvider.autoDispose<Kurs?>((ref) => ref.watch(repoKursProvider).muat());

class BagianKurs extends ConsumerStatefulWidget {
  const BagianKurs({super.key});

  @override
  ConsumerState<BagianKurs> createState() => _BagianKursState();
}

class _BagianKursState extends ConsumerState<BagianKurs> {
  bool _sibuk = false;
  String? _pesan;

  @override
  void initState() {
    super.initState();
    // Kurs bisa berubah di layar lain — baca ulang saat bagian ini dibuka.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.invalidate(kursProvider);
    });
  }

  Future<void> _ambil() async {
    setState(() {
      _sibuk = true;
      _pesan = null;
    });
    try {
      final k = await ref.read(repoKursProvider).ambilDariJaringan();
      if (!mounted) return;
      ref.invalidate(kursProvider);
      await ref.read(kursProvider.future);
      if (!mounted) return;
      setState(() {
        _sibuk = false;
        _pesan = 'Kurs diperbarui: ${k.teksSumber}';
      });
    } on KursGagal catch (e) {
      if (!mounted) return;
      setState(() {
        _sibuk = false;
        _pesan = '${e.pesan} Kurs lama tetap dipakai.';
      });
    }
  }

  Future<void> _manual() async {
    final nilai = TextEditingController();
    final kode = 'USD';
    final hasil = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('${tr('kurs.manual')} ($kode)'),
        content: TextField(
          key: const Key('kurs_nilai_manual'),
          controller: nilai,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
              labelText: tr('Berapa Rupiah untuk 1 USD'), hintText: '16250'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false), child: Text(tr('umum.batal'))),
          FilledButton(
              onPressed: () => Navigator.pop(c, true), child: Text(tr('umum.simpan'))),
        ],
      ),
    );
    if (hasil != true) return;
    try {
      final v = double.tryParse(nilai.text.trim().replaceAll('.', ''));
      final k = await ref.read(repoKursProvider).isiManual(kode, v ?? 0);
      if (!mounted) return;
      ref.invalidate(kursProvider);
      await ref.read(kursProvider.future);
      if (!mounted) return;
      setState(() => _pesan = 'Kurs manual disimpan: ${k.teksSumber}');
    } on KursGagal catch (e) {
      if (!mounted) return;
      setState(() => _pesan = e.pesan);
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = ref.watch(kursProvider).value;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(tr('pengaturan.kurs'),
          style: AppTema.judul(ukuran: 18, warna: AppTema.tinta)),
      const SizedBox(height: 6),
      Text(tr('Dipakai untuk menampilkan nilai Rupiah dalam Ringgit/USD. Setiap angka kurs selalu menyebut sumber dan waktu pembaruannya.'),
          style: AppTema.isi(ukuran: 12.5, warna: AppTema.tintaRedup)),
      const SizedBox(height: 12),
      if (k == null)
        Text(tr('Belum ada kurs tersimpan di perangkat ini.'),
            key: Key('kurs_kosong'))
      else
        Column(key: const Key('kurs_teks'), crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tr('1 USD = {p1} · 1 MYR = {p2}', {'p1': (k.nilai('USD')?.round() ?? '—').toString(), 'p2': (k.nilai('MYR')?.round() ?? '—').toString()})),
          Text(k.teksSumber, style: const TextStyle(fontSize: 12)),
        ]),
      const SizedBox(height: 8),
      // Tombol dibagi rata (Expanded): layar uji berukuran sempit, dan
      // tombol bertema bisa meminta lebar tak terhingga bila diberi
      // constraint bebas di dalam Row.
      Row(children: [
        Expanded(
          child: FilledButton.icon(
            key: const Key('kurs_ambil'),
            onPressed: _sibuk ? null : _ambil,
            icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.arrowsClockwise),
            label: Text(tr('kurs.ambil')),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: OutlinedButton.icon(
            key: const Key('kurs_manual_tombol'),
            onPressed: _sibuk ? null : _manual,
            icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.pencilSimple),
            label: Text(tr('kurs.manual')),
          ),
        ),
      ]),
      if (_sibuk)
        const Padding(
          padding: EdgeInsets.only(top: 8),
          child: LinearProgressIndicator(),
        ),
      if (_pesan != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(_pesan!, key: const Key('kurs_pesan')),
        ),
    ]);
  }
}
