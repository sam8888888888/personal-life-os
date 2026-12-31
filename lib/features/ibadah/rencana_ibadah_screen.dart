/// FR-97 — Layar "Rencana Haji & Umrah".
///
/// Isi: target dana (persen tercapai, sisa, dan berapa yang perlu disisihkan
/// per bulan) + daftar persiapan dokumen. Angka-angka dari mesin
/// `hitungProgresRencana`; aplikasi tidak menyarankan produk keuangan apa pun.
library;

import 'package:flutter/material.dart';
import 'package:phosphor_glyphs/phosphor_glyphs.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ibadah/rencana_ibadah.dart';
import '../../core/providers/batch9_providers.dart';
import '../../core/utils/tanggal_utils.dart';
import '../../core/utils/uang_utils.dart';
import '../../core/utils/waktu.dart';
import '../../core/utils/bahasa.dart';

/// Ubah ketikan rupiah ("1.500.000" / "1500000") menjadi sen.
int? bacaRupiahKeSen(String teks) {
  final angka = teks.replaceAll(RegExp(r'[^0-9]'), '');
  if (angka.isEmpty) return null;
  final nilai = int.tryParse(angka);
  if (nilai == null) return null;
  return rupiahKeSen(nilai);
}

class RencanaIbadahScreen extends ConsumerStatefulWidget {
  const RencanaIbadahScreen({super.key});

  @override
  ConsumerState<RencanaIbadahScreen> createState() =>
      _RencanaIbadahScreenState();
}

class _RencanaIbadahScreenState extends ConsumerState<RencanaIbadahScreen> {
  List<RencanaIbadahRingkas> _daftar = const [];
  String? _galat;
  bool _siap = false;

  @override
  void initState() {
    super.initState();
    muat();
  }

  Future<void> muat() async {
    try {
      final daftar = await ref.read(repoRencanaIbadahProvider).semua();
      if (!mounted) return;
      setState(() {
        _daftar = daftar;
        _siap = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _galat = 'Rencana belum bisa dibuka: $e';
        _siap = true;
      });
    }
  }

  void _pesan(String teks) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(teks)));
  }

  Future<void> _tambah() async {
    final nama = TextEditingController();
    final target = TextEditingController();
    final terkumpul = TextEditingController(text: '0');
    var jenis = JenisRencanaIbadah.haji;
    final kini = waktuSekarang();
    final tanggal = TextEditingController(
        text: DateTime(kini.year + 2, kini.month, kini.day)
            .toIso8601String()
            .substring(0, 10));

    final simpan = await showDialog<bool>(
      context: context,
      builder: (konteks) => StatefulBuilder(
        builder: (konteks, setDialog) => AlertDialog(
          title: Text(tr('Rencana baru')),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  children: [
                    for (final j in JenisRencanaIbadah.values)
                      ChoiceChip(
                        key: Key('ibadah_jenis_${j.nilaiDb}'),
                        label: Text(j.label),
                        selected: jenis == j,
                        onSelected: (_) => setDialog(() => jenis = j),
                      ),
                  ],
                ),
                TextField(
                  key: const Key('ibadah_nama'),
                  controller: nama,
                  decoration: InputDecoration(labelText: tr('Nama rencana')),
                ),
                TextField(
                  key: const Key('ibadah_target'),
                  controller: target,
                  keyboardType: TextInputType.number,
                  decoration:
                      InputDecoration(labelText: tr('Target dana (Rp)')),
                ),
                TextField(
                  key: const Key('ibadah_terkumpul'),
                  controller: terkumpul,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                      labelText: tr('Sudah terkumpul (Rp)')),
                ),
                TextField(
                  key: const Key('ibadah_tanggal'),
                  controller: tanggal,
                  decoration: InputDecoration(
                      labelText: tr('Target berangkat (YYYY-MM-DD)')),
                ),
                const SizedBox(height: 8),
                Text(tr('Aplikasi tidak menyarankan produk keuangan apa pun — target & setoran diisi Anda sendiri.'),
                    style: TextStyle(fontSize: 12)),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(konteks).pop(false),
              child: Text(tr('Batal')),
            ),
            FilledButton(
              key: const Key('ibadah_simpan'),
              onPressed: () => Navigator.of(konteks).pop(true),
              child: Text(tr('Simpan')),
            ),
          ],
        ),
      ),
    );
    if (simpan != true) return;

    final targetSen = bacaRupiahKeSen(target.text);
    final terkumpulSen = bacaRupiahKeSen(terkumpul.text) ?? 0;
    final tanggalTarget = DateTime.tryParse(tanggal.text.trim());
    if (nama.text.trim().isEmpty) {
      _pesan('Nama rencana belum diisi.');
      return;
    }
    if (targetSen == null || targetSen <= 0) {
      _pesan('Target dana belum diisi dengan benar (contoh: 45.000.000).');
      return;
    }
    if (tanggalTarget == null) {
      _pesan('Tanggal target harus berbentuk YYYY-MM-DD.');
      return;
    }

    try {
      await ref.read(repoRencanaIbadahProvider).tambahRencana(
            jenis: jenis,
            nama: nama.text,
            targetSen: targetSen,
            terkumpulSen: terkumpulSen,
            targetTanggal: tanggalTarget,
          );
      _pesan('Rencana tersimpan.');
      await muat();
    } catch (e) {
      _pesan('Gagal menyimpan: $e');
    }
  }

  Future<void> _tambahDana(RencanaIbadahRingkas r) async {
    final jumlah = TextEditingController();
    final simpan = await showDialog<bool>(
      context: context,
      builder: (konteks) => AlertDialog(
        title: Text(tr('Setoran dana — {p1}', {'p1': r.nama.toString()})),
        content: TextField(
          key: const Key('ibadah_setoran'),
          controller: jumlah,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(labelText: tr('Setoran (Rp)')),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(konteks).pop(false),
            child: Text(tr('Batal')),
          ),
          FilledButton(
            key: const Key('ibadah_setoran_simpan'),
            onPressed: () => Navigator.of(konteks).pop(true),
            child: Text(tr('Tambah')),
          ),
        ],
      ),
    );
    if (simpan != true || r.id == null) return;
    final sen = bacaRupiahKeSen(jumlah.text);
    if (sen == null || sen <= 0) {
      _pesan('Setoran harus lebih dari nol.');
      return;
    }
    try {
      await ref.read(repoRencanaIbadahProvider).tambahDana(r.id!, sen);
      await muat();
    } catch (e) {
      _pesan('Gagal menambah dana: $e');
    }
  }

  Future<void> _tambahButir(RencanaIbadahRingkas r) async {
    final nama = TextEditingController();
    final simpan = await showDialog<bool>(
      context: context,
      builder: (konteks) => AlertDialog(
        title: Text(tr('Persiapan baru — {p1}', {'p1': r.nama.toString()})),
        content: TextField(
          key: const Key('ibadah_butir_nama'),
          controller: nama,
          decoration: InputDecoration(labelText: tr('Nama dokumen/berkas')),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(konteks).pop(false),
            child: Text(tr('Batal')),
          ),
          FilledButton(
            key: const Key('ibadah_butir_simpan'),
            onPressed: () => Navigator.of(konteks).pop(true),
            child: Text(tr('Tambah')),
          ),
        ],
      ),
    );
    if (simpan != true || r.id == null) return;
    if (nama.text.trim().isEmpty) {
      _pesan('Nama butir belum diisi.');
      return;
    }
    try {
      await ref.read(repoRencanaIbadahProvider).tambahPersiapan(r.id!, nama.text);
      await muat();
    } catch (e) {
      _pesan('Gagal menambah butir: $e');
    }
  }

  Future<void> _ubahButirHapus(RencanaIbadahRingkas r, String nama) async {
    if (r.id == null) return;
    final idButir = await _idButir(r, nama);
    if (idButir == null) return;
    await ref.read(repoRencanaIbadahProvider).hapusPersiapan(idButir);
    await muat();
  }

  Future<void> _ubah(RencanaIbadahRingkas r) async {
    if (r.id == null) return;
    final nama = TextEditingController(text: r.nama);
    final target = TextEditingController(text: '${r.targetSen ~/ 100}');
    final terkumpul =
        TextEditingController(text: '${r.terkumpulSen ~/ 100}');
    final tanggal = TextEditingController(
        text: r.targetTanggal.toIso8601String().substring(0, 10));

    final simpan = await showDialog<bool>(
      context: context,
      builder: (konteks) => AlertDialog(
        title: Text(tr('Ubah rencana')),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                key: const Key('ibadah_ubah_nama'),
                controller: nama,
                decoration: InputDecoration(labelText: tr('Nama rencana')),
              ),
              TextField(
                key: const Key('ibadah_ubah_target'),
                controller: target,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: tr('Target dana (Rp)')),
              ),
              TextField(
                key: const Key('ibadah_ubah_terkumpul'),
                controller: terkumpul,
                keyboardType: TextInputType.number,
                decoration:
                    InputDecoration(labelText: tr('Sudah terkumpul (Rp)')),
              ),
              TextField(
                key: const Key('ibadah_ubah_tanggal'),
                controller: tanggal,
                decoration: InputDecoration(
                    labelText: tr('Target berangkat (YYYY-MM-DD)')),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(konteks).pop(false),
            child: Text(tr('Batal')),
          ),
          FilledButton(
            key: const Key('ibadah_ubah_simpan'),
            onPressed: () => Navigator.of(konteks).pop(true),
            child: Text(tr('Simpan perubahan')),
          ),
        ],
      ),
    );
    if (simpan != true) return;

    final targetSen = bacaRupiahKeSen(target.text);
    final terkumpulSen = bacaRupiahKeSen(terkumpul.text) ?? 0;
    final tanggalTarget = DateTime.tryParse(tanggal.text.trim());
    if (nama.text.trim().isEmpty) {
      _pesan('Nama rencana belum diisi.');
      return;
    }
    if (targetSen == null || targetSen <= 0) {
      _pesan('Target dana belum diisi dengan benar (contoh: 45.000.000).');
      return;
    }
    if (tanggalTarget == null) {
      _pesan('Tanggal target harus berbentuk YYYY-MM-DD.');
      return;
    }
    try {
      await ref.read(repoRencanaIbadahProvider).ubahRencana(
            r.id!,
            nama: nama.text,
            targetSen: targetSen,
            terkumpulSen: terkumpulSen,
            targetTanggal: tanggalTarget,
          );
      await muat();
    } catch (e) {
      _pesan('Gagal mengubah: $e');
    }
  }

  Future<void> _hapus(RencanaIbadahRingkas r) async {
    if (r.id == null) return;
    final ya = await showDialog<bool>(
      context: context,
      builder: (konteks) => AlertDialog(
        title: Text(tr('Hapus {p1}?', {'p1': r.nama.toString()})),
        content: Text(tr('Rencana beserta daftar persiapannya dihapus. Catatan lain (tagihan, tabungan) tidak ikut terhapus.')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(konteks).pop(false),
            child: Text(tr('Batal')),
          ),
          FilledButton(
            key: const Key('ibadah_hapus_ya'),
            onPressed: () => Navigator.of(konteks).pop(true),
            child: Text(tr('Hapus')),
          ),
        ],
      ),
    );
    if (ya != true) return;
    try {
      await ref.read(repoRencanaIbadahProvider).hapusRencana(r.id!);
      await muat();
    } catch (e) {
      _pesan('Gagal menghapus: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_siap) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final kini = waktuSekarang();
    return Scaffold(
      appBar: AppBar(title: Text(tr('Rencana Haji & Umrah'))),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('ibadah_tambah'),
        onPressed: _tambah,
        icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.plus),
        label: Text(tr('Rencana')),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 88),
        children: [
          Card(
            child: ListTile(
              leading: PhosphorDuotoneIcon(PhosphorIconsDuotone.mosque),
              title: Text(tr('Target dana & persiapan')),
              subtitle: Text(tr('Aplikasi hanya menghitung: persen tercapai, sisa, dan perkiraan sisihan per bulan. Tidak ada saran produk keuangan, dan tidak ada nomor dokumen yang disimpan.')),
            ),
          ),
          if (_galat != null)
            Card(
              key: const Key('ibadah_galat'),
              child: ListTile(title: Text(_galat!)),
            ),
          if (_daftar.isEmpty)
            Card(
              key: Key('ibadah_kosong'),
              child: ListTile(
                leading: PhosphorDuotoneIcon(PhosphorIconsDuotone.piggyBank),
                title: Text(tr('Belum ada rencana')),
                subtitle: Text(tr('Tekan tombol "Rencana" di bawah untuk mulai.')),
              ),
            ),
          for (final r in _daftar) _kartu(r, kini),
        ],
      ),
    );
  }

  Widget _kartu(RencanaIbadahRingkas r, DateTime kini) {
    final progres = hitungProgresRencana(r, sekarang: kini);
    final kunci = r.id ?? r.nama.hashCode;
    return Card(
      key: Key('ibadah_rencana_$kunci'),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('${r.nama} · ${r.jenis.label}',
                      style: Theme.of(context).textTheme.titleSmall),
                ),
                IconButton(
                  key: Key('ibadah_ubah_$kunci'),
                  tooltip: tr('Ubah rencana'),
                  onPressed: () => _ubah(r),
                  icon: const PhosphorDuotoneIcon(
                      PhosphorIconsDuotone.pencilSimple),
                ),
                IconButton(
                  key: Key('ibadah_hapus_$kunci'),
                  tooltip: tr('Hapus rencana'),
                  onPressed: () => _hapus(r),
                  icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.trash),
                ),
              ],
            ),
            const SizedBox(height: 4),
            LinearProgressIndicator(
              key: Key('ibadah_progres_$kunci'),
              value: progres.persen.clamp(0.0, 1.0),
            ),
            const SizedBox(height: 6),
            Text(progres.ringkas, key: Key('ibadah_ringkas_$kunci')),
            if (progres.setoranPerBulanSen != null)
              Text(
                tr('Perlu sekitar {p1} per bulan selama {p2} bulan ({p3}).', {'p1': (fmtRpDariSen(progres.setoranPerBulanSen!)).toString(), 'p2': progres.bulanTersisa.toString(), 'p3': progres.status.toString()}),
                key: Key('ibadah_setoran_$kunci'),
              ),
            if (progres.peringatan != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(progres.peringatan!,
                    key: Key('ibadah_peringatan_$kunci'),
                    style: TextStyle(
                        color: Theme.of(context).colorScheme.error, fontSize: 12)),
              ),
            const SizedBox(height: 6),
            Text(tr('dasar: {p1}', {'p1': progres.dasar.toString()}),
                key: Key('ibadah_dasar_$kunci'),
                style: Theme.of(context).textTheme.bodySmall),
            const Divider(height: 20),
            Row(
              children: [
                Text(tr('Persiapan {p1}/{p2}', {'p1': r.persiapanSelesai.toString(), 'p2': r.jumlahPersiapan.toString()}),
                    style: Theme.of(context).textTheme.titleSmall),
                const Spacer(),
                TextButton(
                  key: Key('ibadah_butir_tambah_$kunci'),
                  onPressed: () => _tambahButir(r),
                  child: Text(tr('+ Butir')),
                ),
              ],
            ),
            for (var i = 0; i < r.persiapan.length; i++)
              CheckboxListTile(
                key: Key('ibadah_butir_${kunci}_$i'),
                secondary: IconButton(
                  key: Key('ibadah_butir_hapus_${kunci}_$i'),
                  tooltip: tr('Hapus butir'),
                  icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.trash),
                  onPressed: r.id == null
                      ? null
                      : () => _ubahButirHapus(r, r.persiapan[i].nama),
                ),
                // ignore: use_build_context_synchronously
                // (dialog/await memakai `ref`, bukan BuildContext).
                dense: true,
                value: r.persiapan[i].selesai,
                title: Text(r.persiapan[i].nama),
                subtitle: r.persiapan[i].tanggalTarget == null
                    ? null
                    : Text(tr('target: {p1}', {'p1': (fmtTanggalAman(r.persiapan[i].tanggalTarget!)).toString()})),
                onChanged: r.id == null
                    ? null
                    : (nilai) async {
                        try {
                          final idButir = await _idButir(r, r.persiapan[i].nama);
                          if (idButir == null) return;
                          await ref
                              .read(repoRencanaIbadahProvider)
                              .tandaiPersiapan(idButir, nilai ?? false);
                          await muat();
                        } catch (e) {
                          _pesan('Gagal menandai: $e');
                        }
                      },
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: Key('ibadah_dana_$kunci'),
                onPressed: () => _tambahDana(r),
                icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.creditCard),
                label: Text(tr('Tambah dana')),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Cari id butir berdasarkan nama pada rencana [r] (dipakai checkbox).
  Future<int?> _idButir(RencanaIbadahRingkas r, String nama) async {
    if (r.id == null) return null;
    final semua = await ref.read(repoRencanaIbadahProvider).butirMentah(r.id!);
    for (final b in semua) {
      if (b.nama == nama) return b.id;
    }
    return null;
  }
}
