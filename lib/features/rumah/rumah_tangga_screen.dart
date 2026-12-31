/// FR-43 — Layar Mode Rumah Tangga.
///
/// Sekali lihat: nama rumah, kode undangan (bagi yang mau ikut tanpa akun),
/// tagihan bersama beserta bagian tiap anggota, siapa sudah bayar, dan
/// pengingat yang HARUS dikirim sendiri oleh pengguna.
library;

import 'dart:async';

import 'package:drift/drift.dart' show TableUpdateQuery;
import 'package:flutter/material.dart';
import 'package:phosphor_glyphs/phosphor_glyphs.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';

import '../../core/platform/buka_tautan.dart';
import '../../core/providers/app_providers.dart';
import '../../core/providers/batch12_providers.dart';
import '../../core/rumah/rumah_tangga.dart';
import '../../core/utils/uang_utils.dart';
import '../../data/database/database.dart';
import '../../core/utils/waktu.dart';
import '../../core/utils/bahasa.dart';

class RumahTanggaScreen extends ConsumerStatefulWidget {
  const RumahTanggaScreen({super.key});

  @override
  ConsumerState<RumahTanggaScreen> createState() => _RumahTanggaScreenState();
}

class _RumahTanggaScreenState extends ConsumerState<RumahTanggaScreen> {
  List<RumahTanggaData> _rumah = const [];
  List<String> _namaKeluarga = const [];
  int? _terpilih;
  HasilRumahTangga? _hasil;
  bool _siap = false;
  String? _galat;
  StreamSubscription<void>? _pantauan;

  @override
  void initState() {
    super.initState();
    _muat();
    final db = ref.read(databaseProvider);
    _pantauan = db
        .tableUpdates(TableUpdateQuery.onAllTables(
            [db.rumahTangga, db.tagihanRumahBersama, db.bagianTagihanRumah]))
        .listen((_) {
      if (mounted) _muat();
    });
  }

  @override
  void dispose() {
    _pantauan?.cancel();
    super.dispose();
  }

  Future<void> _muat() async {
    try {
      final repo = ref.read(repoRumahTanggaProvider);
      final keluarga = await ref.read(sumberNamaAnggotaKeluargaProvider)();
      final daftar = await repo.semuaRumah();
      final pilih = _terpilih ??
          (daftar.isEmpty ? null : daftar.first.id);
      HasilRumahTangga? hasil;
      final petaUid = <String, String>{};
      final petaId = <String, int>{};
      final cacheBagian = <String, List<BagianRumah>>{};
      if (pilih != null) {
        final rumah = daftar.firstWhere((r) => r.id == pilih);
        for (final t in await repo.tagihan(rumah.uid ?? '')) {
          final model = TagihanBersama(
            rumahNama: rumah.nama,
            judul: t.judul,
            totalSen: t.totalSen,
            jatuhTempo: t.jatuhTempo,
            penanggung:
                t.penanggung.trim().isEmpty ? null : t.penanggung,
            catatan: t.catatan,
          );
          final kunci = kunciTagihanBersama(model);
          if (t.uid != null) petaUid[kunci] = t.uid!;
          petaId[kunci] = t.id;
          cacheBagian[kunci] = [
            for (final b in await repo.bagian(t.uid ?? ''))
              BagianRumah(
                kunciTagihan: kunci,
                anggota: b.anggota,
                jumlahSen: b.jumlahSen,
                dibayarSen: b.dibayarSen,
                waktuBayar: b.waktuBayar,
                catatan: b.catatan,
              ),
          ];
        }
        hasil = await repo.hasil(
          pilih,
          namaAnggotaTambahan: [for (final k in keluarga) k.nama],
        );
      }
      if (!mounted) return;
      setState(() {
        _rumah = daftar;
        _namaKeluarga = [for (final k in keluarga) k.nama];
        _terpilih = pilih;
        _hasil = hasil;
        _petaUid
          ..clear()
          ..addAll(petaUid);
        _petaId
          ..clear()
          ..addAll(petaId);
        _bagianCache = cacheBagian;
        _siap = true;
        _galat = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _siap = true;
        _galat = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr('Mode Rumah Tangga'))),
      body: !_siap
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (_galat != null)
                  Card(
                    color: Theme.of(context).colorScheme.errorContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(tr('Belum bisa dimuat: {p1}', {'p1': _galat.toString()})),
                    ),
                  ),
                _kartuPenjelasan(context),
                const SizedBox(height: 12),
                if (_rumah.isEmpty)
                  _belumAdaRumah(context)
                else ...[
                  _pemilihRumah(context),
                  const SizedBox(height: 12),
                  if (_hasil != null) ..._isiRumah(context, _hasil!),
                ],
                const SizedBox(height: 20),
              ],
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _dialogRumahBaru(context),
        icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.plus),
        label: Text(tr('Rumah baru')),
      ),
    );
  }

  Widget _kartuPenjelasan(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr('Rumah tangga & tagihan bersama'),
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 6),
            Text(
              tr('Satu rumah tangga punya kode undangan — anggota bisa ikut tanpa membuat akun. Tagihan bersama dibagi ke anggota, dan aplikasi mencatat siapa yang sudah menyerahkan bagiannya.'),
            ),
            const SizedBox(height: 6),
            Text(
              tr('Aplikasi TIDAK mengirim pesan sendiri: pengingat hanya disiapkan, lalu Anda yang mengirim lewat WhatsApp/SMS.'),
              style: TextStyle(fontStyle: FontStyle.italic),
            ),
          ],
        ),
      ),
    );
  }

  Widget _belumAdaRumah(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            const PhosphorDuotoneIcon(PhosphorIconsDuotone.house, size: 40),
            const SizedBox(height: 8),
            Text(tr('Belum ada rumah tangga.'),
                style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text(tr('Buat satu dulu, lalu isi anggota dan tagihan bersamanya.')),
          ],
        ),
      ),
    );
  }

  Widget _pemilihRumah(BuildContext context) {
    return Card(
      child: Column(
        children: [
          for (final r in _rumah)
            ListTile(
              key: Key('rumah-${r.id}'),
              onTap: () {
                setState(() => _terpilih = r.id);
                _muat();
              },
              leading: PhosphorDuotoneIcon(r.id == _terpilih
                  ? PhosphorIconsDuotone.record
                  : PhosphorIconsDuotone.circle),
              title: Text(r.nama),
              subtitle: Text(tr('Kode undangan: {p1}', {'p1': (r.kodeUndangan ?? '-').toString()})),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  IconButton(
                    key: Key('ubah_rumah_${r.id}'),
                    tooltip: tr('Ubah nama rumah tangga'),
                    icon: const PhosphorDuotoneIcon(
                        PhosphorIconsDuotone.pencilSimple),
                    onPressed: () => _ubahNamaRumah(context, r),
                  ),
                  IconButton(
                    key: Key('hapus_rumah_${r.id}'),
                    tooltip: tr('Hapus rumah tangga'),
                    icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.trash),
                    onPressed: () => _konfirmasiHapusRumah(context, r),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  List<Widget> _isiRumah(BuildContext context, HasilRumahTangga hasil) {
    return [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(hasil.dasar, style: Theme.of(context).textTheme.bodyMedium),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  FilledButton.tonalIcon(
                    onPressed: () => _dialogTagihanBaru(context, hasil),
                    icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.receipt),
                    label: Text(tr('Tambah tagihan bersama')),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      if (hasil.peringatan.isNotEmpty)
        Card(
          color: Theme.of(context).colorScheme.errorContainer,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('Perlu diperiksa'),
                    style: TextStyle(fontWeight: FontWeight.bold)),
                for (final p in hasil.peringatan)
                  Text('• $p', style: const TextStyle(fontSize: 12)),
              ],
            ),
          ),
        ),
      if (hasil.belumBisa.isNotEmpty)
        Card(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('Belum bisa dihitung'),
                    style: TextStyle(fontWeight: FontWeight.bold)),
                for (final b in hasil.belumBisa)
                  Text('• $b', style: const TextStyle(fontSize: 12)),
              ],
            ),
          ),
        ),
      for (final t in hasil.tagihan)
        _kartuTagihan(
          context,
          t,
          ringkasBagianTagihan(
            tagihan: t,
            bagian: _bagianCache[kunciTagihanBersama(t)] ?? const [],
          ),
        ),
      if (hasil.anggota.isNotEmpty) _kartuRiwayat(context, hasil),
    ];
  }


  /// Bagian per judul tagihan (diisi `_muatBagian`).
  Map<String, List<BagianRumah>> _bagianCache = {};

  Widget _kartuTagihan(
      BuildContext context, TagihanBersama t, List<RingkasBagian> ringkas) {
    final total = ringkas.fold<int>(0, (a, b) => a + b.jumlahSen);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(t.judul,
                      style: Theme.of(context).textTheme.titleMedium),
                ),
                IconButton(
                  key: Key('hapus_tagihan_${_petaId[kunciTagihanBersama(t)] ?? 0}'),
                  tooltip: tr('Hapus tagihan'),
                  icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.trash),
                  onPressed: () => _hapusTagihan(context, t),
                ),
              ],
            ),
            Text(tr('Total {p1} · jatuh tempo {p2}/{p3}/{p4}', {'p1': (fmtRpDariSen(t.totalSen)).toString(), 'p2': t.jatuhTempo.day.toString(), 'p3': t.jatuhTempo.month.toString(), 'p4': t.jatuhTempo.year.toString()})),
            if (total != t.totalSen)
              Text(tr('Jumlah bagian tercatat {p1}', {'p1': (fmtRpDariSen(total)).toString()}),
                  style: const TextStyle(fontSize: 12)),
            const Divider(),
            if (ringkas.isEmpty)
              Text(tr('Bagian anggota belum diisi.'))
            else
              for (final b in ringkas)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(b.anggota),
                  subtitle: Text(
                      '${fmtRpDariSen(b.jumlahSen)} · '
                      '${b.lunas ? 'sudah lengkap' : 'sisa ${fmtRpDariSen(b.sisaSen)}'}'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: tr('Catat bayar penuh'),
                        icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.checkCircle),
                        onPressed: b.lunas
                            ? null
                            : () => _catatBayar(context, t, b),
                      ),
                      IconButton(
                        tooltip: tr('Siapkan pengingat'),
                        icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.chatCircle),
                        onPressed: () => _pengingat(context, t, b),
                      ),
                    ],
                  ),
                ),
          ],
        ),
      ),
    );
  }

  Widget _kartuRiwayat(BuildContext context, HasilRumahTangga hasil) {
    final riwayat = riwayatBayarRumah(
      tagihan: hasil.tagihan,
      bagian: [
        for (final l in _bagianCache.values) ...l,
      ],
    );
    if (riwayat.isEmpty) return const SizedBox.shrink();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr('Siapa bayar apa'),
                style: TextStyle(fontWeight: FontWeight.bold)),
            for (final r in riwayat)
              Text('• ${r.waktu.day}/${r.waktu.month} · ${r.anggota} · '
                  '${fmtRpDariSen(r.jumlahSen)} · ${r.judul}',
                  style: const TextStyle(fontSize: 12)),
          ],
        ),
      ),
    );
  }

  Future<void> _catatBayar(
      BuildContext context, TagihanBersama t, RingkasBagian b) async {
    final repo = ref.read(repoRumahTanggaProvider);
    final uid = _petaUid[kunciTagihanBersama(t)];
    if (uid == null || uid.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(tr('Tagihan ini belum punya penanda simpan.'))));
      }
      return;
    }
    await repo.catatBayar(
      tagihanUid: uid,
      anggota: b.anggota,
      jumlahSen: b.sisaSen,
    );
    await _muat();
  }

  final Map<String, String> _petaUid = {};
  final Map<String, int> _petaId = {};

  /// Siapkan pengingat: salin ke papan klip & (bila ada) buka WhatsApp.
  /// Aplikasi tidak pernah mengirim sendiri.
  Future<void> _pengingat(
      BuildContext context, TagihanBersama t, RingkasBagian b) async {
    RumahTanggaData? rumah;
    for (final r in _rumah) {
      if (r.id == _terpilih) rumah = r;
    }
    final teks = teksPengingatRumah(
      tagihan: t,
      bagian: b,
      dariNama: rumah?.nama ?? '',
    );
    await Clipboard.setData(ClipboardData(text: teks));
    // Pola sama dengan layar patungan: tautan tanpa nomor, pengguna memilih
    // sendiri kontaknya di WhatsApp. Aplikasi tidak mengirim apa pun sendiri.
    final tautan = 'https://wa.me/?text=${Uri.encodeComponent(teks)}';
    final dibuka = await bukaTautan(tautan);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(dibuka
          ? 'Pengingat disalin & WhatsApp dibuka dengan pesan siap kirim.'
          : 'Pengingat disalin. WhatsApp tidak bisa dibuka di perangkat ini.'),
    ));
  }

  Future<void> _dialogRumahBaru(BuildContext context) async {
    final kontrol = TextEditingController();
    final nama = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('Rumah tangga baru')),
        content: TextField(
          controller: kontrol,
          autofocus: true,
          decoration: InputDecoration(labelText: tr('Nama rumah tangga')),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c), child: Text(tr('Batal'))),
          FilledButton(
              onPressed: () => Navigator.pop(c, kontrol.text),
              child: Text(tr('Simpan'))),
        ],
      ),
    );
    if (nama == null || nama.trim().isEmpty) return;
    await ref.read(repoRumahTanggaProvider).tambahRumah(nama: nama);
    await _muat();
  }

  Future<void> _dialogTagihanBaru(
      BuildContext context, HasilRumahTangga hasil) async {
    final judul = TextEditingController();
    final jumlah = TextEditingController();
    var pilihAnggota = {..._namaKeluarga};
    var jatuhTempo = waktuSekarang().add(const Duration(days: 7));
    final rumahId = _terpilih;
    if (rumahId == null) return;
    final rumah = _rumah.firstWhere((r) => r.id == rumahId);
    final disimpan = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setDialog) => AlertDialog(
          title: Text(tr('Tagihan bersama')),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: judul,
                  decoration: InputDecoration(labelText: tr('Judul')),
                ),
                TextField(
                  controller: jumlah,
                  keyboardType: TextInputType.number,
                  decoration:
                      InputDecoration(labelText: tr('Total (mis. 250000)')),
                ),
                const SizedBox(height: 8),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(tr('Jatuh tempo')),
                  subtitle: Text(
                      '${jatuhTempo.day}/${jatuhTempo.month}/${jatuhTempo.year}'),
                  trailing: const PhosphorDuotoneIcon(PhosphorIconsDuotone.calendarBlank),
                  onTap: () async {
                    final pilih = await showDatePicker(
                      context: c,
                      initialDate: jatuhTempo,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2100),
                    );
                    if (pilih != null) setDialog(() => jatuhTempo = pilih);
                  },
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(tr('Dibagi rata ke:')),
                ),
                for (final nama in _namaKeluarga)
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: pilihAnggota.contains(nama),
                    title: Text(nama),
                    onChanged: (v) => setDialog(() {
                      if (v == true) {
                        pilihAnggota.add(nama);
                      } else {
                        pilihAnggota.remove(nama);
                      }
                    }),
                  ),
                if (_namaKeluarga.isEmpty)
                  Text(
                      tr('Belum ada anggota keluarga. Tambahkan dulu di menu Keluarga, atau buat tagihan lalu isi bagian manual.')),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: Text(tr('Batal'))),
            FilledButton(
                onPressed: () => Navigator.pop(c, true),
                child: Text(tr('Simpan'))),
          ],
        ),
      ),
    );
    if (disimpan != true) return;
    final total = senDariKetikan(jumlah.text);
    if (total <= 0) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(tr('Total tagihan belum benar.'))));
      }
      return;
    }
    if (judul.text.trim().isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(tr('Judul tagihan masih kosong.'))));
      }
      return;
    }
    await ref.read(repoRumahTanggaProvider).tambahTagihan(
          rumahUid: rumah.uid ?? '',
          judul: judul.text,
          totalSen: total,
          jatuhTempo: jatuhTempo,
          anggota: pilihAnggota.toList(),
        );
    await _muat();
  }

  Future<void> _konfirmasiHapusRumah(
      BuildContext context, RumahTanggaData r) async {
    final ya = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('Hapus {p1}?', {'p1': r.nama.toString()})),
        content: Text(tr('Tagihan bersama dan bagian anggotanya ikut terhapus.')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text(tr('Batal'))),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text(tr('Hapus'))),
        ],
      ),
    );
    if (ya != true) return;
    await ref.read(repoRumahTanggaProvider).hapusRumah(r.id);
    setState(() => _terpilih = null);
    await _muat();
  }

  Future<void> _ubahNamaRumah(
      BuildContext context, RumahTanggaData r) async {
    final kendali = TextEditingController(text: r.nama);
    final hasil = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('Ubah nama rumah tangga')),
        content: TextField(
          key: const Key('ubah_nama_rumah'),
          controller: kendali,
          decoration: InputDecoration(labelText: tr('Nama rumah tangga')),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text(tr('Batal'))),
          FilledButton(
              key: const Key('simpan_nama_rumah'),
              onPressed: () => Navigator.pop(c, true),
              child: Text(tr('Simpan perubahan'))),
        ],
      ),
    );
    if (hasil != true) return;
    final nama = kendali.text.trim();
    if (nama.isEmpty) return;
    await ref.read(repoRumahTanggaProvider).ubahRumah(r.id, nama: nama);
    if (!mounted) return;
    await _muat();
  }

  Future<void> _hapusTagihan(
      BuildContext context, TagihanBersama t) async {
    final id = _petaId[kunciTagihanBersama(t)];
    if (id == null) return;
    final ya = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('Hapus tagihan "{p1}"?', {'p1': t.judul}),
            key: const Key('dialog_hapus_tagihan')),
        content: Text(tr('Tagihan ini beserta bagian anggotanya ikut terhapus.')),
        actions: [
          TextButton(
              key: const Key('batal_hapus_tagihan'),
              onPressed: () => Navigator.pop(c, false),
              child: Text(tr('Batal'))),
          FilledButton(
              key: const Key('konfirmasi_hapus_tagihan'),
              onPressed: () => Navigator.pop(c, true),
              child: Text(tr('Hapus'))),
        ],
      ),
    );
    if (ya != true) return;
    await ref.read(repoRumahTanggaProvider).hapusTagihan(id);
    if (!mounted) return;
    await _muat();
  }
}
