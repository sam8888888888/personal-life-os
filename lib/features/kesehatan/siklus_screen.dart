/// Siklus haid — kalender, catat, ubah, hapus, dan perkiraan haid berikutnya.
///
/// Batas aman: aplikasi HANYA menghitung selisih hari dari catatan pengguna.
/// Tidak ada diagnosis, tidak ada saran obat, dan perkiraan ini bukan alat
/// kontrasepsi — ditulis jelas di layar.
library;

import 'package:flutter/material.dart';
import 'package:phosphor_glyphs/phosphor_glyphs.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/audit/audit_log.dart';
import '../../core/kesehatan/siklus_haid.dart';
import '../../core/providers/app_providers.dart';
import '../../core/providers/kesehatan_providers.dart';
import '../../core/utils/bahasa.dart';
import '../../core/utils/tanggal_utils.dart';
import '../../core/utils/waktu.dart';
import '../../data/database/database.dart';
import '../../data/repository/siklus_repository.dart';

class SiklusScreen extends ConsumerStatefulWidget {
  const SiklusScreen({super.key, this.jamSekarang});

  /// Sumber waktu (dipakai uji supaya tanggal tidak bergeser).
  final DateTime Function()? jamSekarang;

  @override
  ConsumerState<SiklusScreen> createState() => _SiklusScreenState();
}

class _SiklusScreenState extends ConsumerState<SiklusScreen> {
  bool _memuat = true;
  String? _galat;
  List<CatatanSiklusData> _daftar = const <CatatanSiklusData>[];
  late DateTime _bulan;

  DateTime get _sekarang => widget.jamSekarang?.call() ?? waktuSekarang();

  @override
  void initState() {
    super.initState();
    final k = _sekarang;
    _bulan = DateTime(k.year, k.month, 1);
    _muat();
  }

  Future<void> _muat() async {
    try {
      final List<CatatanSiklusData> d = await ref.read(repoSiklusProvider).daftar();
      if (!mounted) return;
      setState(() {
        _daftar = d;
        _memuat = false;
        _galat = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _memuat = false;
        _galat = e.toString();
      });
    }
  }

  List<RiwayatSiklus> get _riwayat => <RiwayatSiklus>[
        for (final c in _daftar) RiwayatSiklus(mulai: c.mulai, selesai: c.selesai),
      ];

  String _labelAliran(String kunci) => tr(kunci);

  String _labelGejala(String kunci) => tr(kunci);

  // ── dialog catat / ubah ────────────────────────────────────────────────
  Future<void> _form([CatatanSiklusData? ada]) async {
    final kini = _sekarang;
    DateTime mulai = ada?.mulai ?? hariSaja(kini);
    DateTime? selesai = ada?.selesai;
    String? aliran = ada?.aliran;
    final List<String> gejala = <String>[
      ...SiklusRepository.pecahGejala(ada?.gejala),
    ];
    final kendaliCatatan =
        TextEditingController(text: ada?.catatan ?? '');

    final bool? simpan = await showDialog<bool>(
      context: context,
      builder: (konteks) => StatefulBuilder(
        builder: (konteks, ubah) => AlertDialog(
          title: Text(ada == null ? tr('Catat haid') : tr('Ubah catatan haid')),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                OutlinedButton.icon(
                  key: const Key('siklus_mulai'),
                  icon: const PhosphorDuotoneIcon(
                      PhosphorIconsDuotone.calendarBlank),
                  label: Text(tr('Hari pertama: {p1}',
                      {'p1': fmtTanggalAman(mulai)})),
                  onPressed: () async {
                    final pilih = await showDatePicker(
                      context: konteks,
                      initialDate: mulai,
                      firstDate: DateTime(kini.year - 5),
                      lastDate: DateTime(kini.year + 1),
                    );
                    if (pilih != null) ubah(() => mulai = hariSaja(pilih));
                  },
                ),
                OutlinedButton.icon(
                  key: const Key('siklus_selesai'),
                  icon: const PhosphorDuotoneIcon(
                      PhosphorIconsDuotone.calendarCheck),
                  label: Text(selesai == null
                      ? tr('Hari terakhir: belum dicatat')
                      : tr('Hari terakhir: {p1}',
                          {'p1': fmtTanggalAman(selesai!)})),
                  onPressed: () async {
                    final pilih = await showDatePicker(
                      context: konteks,
                      initialDate: selesai ?? mulai,
                      firstDate: mulai,
                      lastDate: DateTime(kini.year + 1),
                    );
                    if (pilih != null) ubah(() => selesai = hariSaja(pilih));
                  },
                ),
                if (selesai != null)
                  TextButton(
                    key: const Key('siklus_hapus_selesai'),
                    onPressed: () => ubah(() => selesai = null),
                    child: Text(tr('Hapus tanggal selesai')),
                  ),
                const SizedBox(height: 8),
                Text(tr('Banyaknya darah (boleh dilewati)'),
                    style: const TextStyle(fontSize: 12)),
                Wrap(
                  spacing: 6,
                  children: <Widget>[
                    for (final a in aliranSiklus)
                      ChoiceChip(
                        key: Key('siklus_aliran_$a'),
                        label: Text(_labelAliran(a)),
                        selected: aliran == a,
                        onSelected: (_) =>
                            ubah(() => aliran = aliran == a ? null : a),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(tr('Gejala (boleh dilewati)'),
                    style: const TextStyle(fontSize: 12)),
                Wrap(
                  spacing: 6,
                  children: <Widget>[
                    for (final g in gejalaSiklusUmum)
                      FilterChip(
                        key: Key('siklus_gejala_$g'),
                        label: Text(_labelGejala(g)),
                        selected: gejala.contains(g),
                        onSelected: (v) => ubah(
                            () => v ? gejala.add(g) : gejala.remove(g)),
                      ),
                  ],
                ),
                TextField(
                  key: const Key('siklus_catatan'),
                  controller: kendaliCatatan,
                  decoration: InputDecoration(labelText: tr('Catatan (opsional)')),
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
              key: const Key('simpan_siklus'),
              onPressed: () => Navigator.of(konteks).pop(true),
              child: Text(tr('Simpan')),
            ),
          ],
        ),
      ),
    );
    if (simpan != true) return;

    final repo = ref.read(repoSiklusProvider);
    try {
      if (ada == null) {
        await repo.tambah(
          mulai: mulai,
          selesai: selesai,
          aliran: aliran,
          gejala: gejala,
          catatan: kendaliCatatan.text,
        );
        await catatAuditAman(
          ref.read(databaseProvider),
          modul: ModulAudit.kesehatan,
          aksi: AksiAudit.buat,
          entitas: 'siklus_haid',
          ringkas: 'Catatan haid dibuat (${fmtTanggalAman(mulai)}).',
        );
      } else {
        await repo.ubah(
          ada.id,
          mulai: mulai,
          selesai: selesai,
          hapusSelesai: selesai == null,
          aliran: aliran ?? '',
          gejala: gejala,
          catatan: kendaliCatatan.text,
        );
        await catatAuditAman(
          ref.read(databaseProvider),
          modul: ModulAudit.kesehatan,
          aksi: AksiAudit.ubah,
          entitas: 'siklus_haid',
          entitasId: '${ada.id}',
          ringkas: 'Catatan haid diubah (${fmtTanggalAman(mulai)}).',
        );
      }
    } on GalatSiklus catch (e) {
      _pesan(e.pesan);
      return;
    }
    await _muat();
  }

  Future<void> _hapus(CatatanSiklusData c) async {
    final ya = await showDialog<bool>(
      context: context,
      builder: (k) => AlertDialog(
        title: Text(tr('Hapus catatan haid {p1}?',
            {'p1': fmtTanggalAman(c.mulai)})),
        content: Text(tr(
            'Catatan hari itu dihapus. Perkiraan siklus berikutnya dihitung ulang dari sisa catatan.')),
        actions: <Widget>[
          TextButton(
            key: const Key('batal_hapus_siklus'),
            onPressed: () => Navigator.of(k).pop(false),
            child: Text(tr('Batal')),
          ),
          FilledButton(
            key: const Key('konfirmasi_hapus_siklus'),
            onPressed: () => Navigator.of(k).pop(true),
            child: Text(tr('Hapus')),
          ),
        ],
      ),
    );
    if (ya != true) return;
    await ref.read(repoSiklusProvider).hapus(c.id);
    if (!mounted) return;
    await _muat();
  }

  void _pesan(String teks) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(teks)));
  }

  // ── tampilan ───────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(tr('Siklus haid'))),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('tambah_siklus'),
        onPressed: () => _form(),
        icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.plus),
        label: Text(tr('Catat haid')),
      ),
      body: _memuat
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
              children: <Widget>[
                if (_galat != null)
                  Card(
                    color: tema.colorScheme.errorContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(_galat!),
                    ),
                  ),
                _kartuRingkasan(tema),
                const SizedBox(height: 8),
                _kartuKalender(tema),
                const SizedBox(height: 8),
                _kartuRiwayat(tema),
                const SizedBox(height: 8),
                Text(
                  tr('Perkiraan di layar ini dihitung dari selisih hari catatan Anda sendiri. Ini bukan diagnosis, bukan saran obat, dan bukan alat penentu kehamilan.'),
                  key: const Key('catatan_siklus'),
                  style: tema.textTheme.bodySmall,
                ),
              ],
            ),
    );
  }

  Widget _kartuRingkasan(ThemeData tema) {
    final r = hitungRingkasSiklus(_riwayat, sekarang: _sekarang);
    final sisa = r.sisaHari(_sekarang);
    return Card(
      key: const Key('ringkas_siklus'),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (r.sedangHaid && r.hariKe != null)
              Text(
                tr('Sedang haid — hari ke-{p1}', {'p1': '${r.hariKe}'}),
                key: const Key('status_siklus'),
                style: tema.textTheme.titleMedium,
              )
            else if (r.berikutnya != null)
              Text(
                tr('Perkiraan haid berikutnya {p1} ({p2} hari lagi)',
                    {
                      'p1': fmtTanggalAman(r.berikutnya!),
                      'p2': '${sisa ?? 0}',
                    }),
                key: const Key('status_siklus'),
                style: tema.textTheme.titleMedium,
              )
            else
              Text(
                tr('Belum ada catatan haid'),
                key: const Key('status_siklus'),
                style: tema.textTheme.titleMedium,
              ),
            const SizedBox(height: 4),
            if (r.suburMulai != null && r.suburSelesai != null)
              Text(
                tr('Perkiraan jendela subur {p1} – {p2}', {
                  'p1': fmtTanggalAman(r.suburMulai!),
                  'p2': fmtTanggalAman(r.suburSelesai!),
                }),
                key: const Key('subur_siklus'),
              ),
            const SizedBox(height: 4),
            Text(
              tr('Siklus rata-rata {p1} hari · haid {p2} hari · dari {p3} catatan',
                  {
                    'p1': '${r.rataSiklus}',
                    'p2': '${r.rataLamaHaid}',
                    'p3': '${_daftar.length}',
                  }),
              key: const Key('angka_siklus'),
              style: tema.textTheme.bodySmall,
            ),
            if (r.pakaiBawaan)
              Text(
                tr('Catatan belum cukup untuk menghitung siklus Anda — angka 28/5 masih bawaan.'),
                key: const Key('catatan_bawaan'),
                style: tema.textTheme.bodySmall,
              ),
          ],
        ),
      ),
    );
  }

  Widget _kartuKalender(ThemeData tema) {
    final r = hitungRingkasSiklus(_riwayat, sekarang: _sekarang);
    final haid = hariHaid(_riwayat, lamaBawaan: r.rataLamaHaid);
    final perkiraan = <DateTime>{};
    if (r.berikutnya != null) {
      for (int i = 0; i < r.rataLamaHaid; i++) {
        perkiraan.add(hariSaja(r.berikutnya!.add(Duration(days: i))));
      }
    }
    final subur = <DateTime>{};
    if (r.suburMulai != null && r.suburSelesai != null) {
      var d = hariSaja(r.suburMulai!);
      final akhir = hariSaja(r.suburSelesai!);
      while (!d.isAfter(akhir)) {
        subur.add(d);
        d = d.add(const Duration(days: 1));
      }
    }

    final awal = DateTime(_bulan.year, _bulan.month, 1);
    final jumlahHari = DateTime(_bulan.year, _bulan.month + 1, 0).day;
    final geser = awal.weekday - 1;
    final sel = <Widget>[
      for (int i = 0; i < geser; i++) const SizedBox(height: 38, width: 38),
    ];
    for (int d = 1; d <= jumlahHari; d++) {
      final tgl = DateTime(_bulan.year, _bulan.month, d);
      final kunci = 'kal_${tgl.year}-'
          '${tgl.month.toString().padLeft(2, '0')}-'
          '${d.toString().padLeft(2, '0')}';
      final isHaid = haid.contains(tgl);
      final isPerkiraan = !isHaid && perkiraan.contains(tgl);
      final isSubur = !isHaid && !isPerkiraan && subur.contains(tgl);
      final isHariIni = tgl == hariSaja(_sekarang);
      sel.add(Container(
        key: Key(kunci),
        width: 38,
        height: 38,
        margin: const EdgeInsets.all(2),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isHaid
              ? tema.colorScheme.primary
              : isSubur
                  ? tema.colorScheme.primary.withValues(alpha: 0.12)
                  : null,
          shape: BoxShape.circle,
          border: isPerkiraan
              ? Border.all(color: tema.colorScheme.primary, width: 1.5)
              : isHariIni
                  ? Border.all(color: tema.colorScheme.outline, width: 1)
                  : null,
        ),
        child: Text(
          '$d',
          style: TextStyle(
            color: isHaid ? tema.colorScheme.onPrimary : null,
            fontWeight: isHariIni ? FontWeight.w700 : null,
          ),
        ),
      ));
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                IconButton(
                  key: const Key('bulan_sebelum'),
                  icon: const PhosphorDuotoneIcon(
                      PhosphorIconsDuotone.caretLeft),
                  onPressed: () => setState(
                      () => _bulan = DateTime(_bulan.year, _bulan.month - 1, 1)),
                ),
                Expanded(
                  child: Text(
                    '${namaBulanPanjang(_bulan.month)} ${_bulan.year}',
                    key: const Key('judul_bulan'),
                    textAlign: TextAlign.center,
                    style: tema.textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  key: const Key('bulan_sesudah'),
                  icon: const PhosphorDuotoneIcon(
                      PhosphorIconsDuotone.caretRight),
                  onPressed: () => setState(
                      () => _bulan = DateTime(_bulan.year, _bulan.month + 1, 1)),
                ),
              ],
            ),
            Row(
              children: <Widget>[
                for (int h = 1; h <= 7; h++)
                  Expanded(
                    child: Center(
                      child: Text(
                        namaHariPendek(h),
                        style: tema.textTheme.bodySmall,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Wrap(children: sel),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                _legenda(tema, tr('Haid'), tema.colorScheme.primary),
                const SizedBox(width: 8),
                _legenda(tema, tr('Perkiraan'), null,
                    garis: tema.colorScheme.primary),
                const SizedBox(width: 8),
                _legenda(tema, tr('Subur'),
                    tema.colorScheme.primary.withValues(alpha: 0.12)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _legenda(ThemeData tema, String teks, Color? isi, {Color? garis}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            color: isi,
            shape: BoxShape.circle,
            border: garis == null
                ? Border.all(color: tema.colorScheme.outlineVariant)
                : Border.all(color: garis, width: 1.5),
          ),
        ),
        const SizedBox(width: 4),
        Text(teks, style: tema.textTheme.bodySmall),
      ],
    );
  }

  Widget _kartuRiwayat(ThemeData tema) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(tr('Riwayat catatan'), style: tema.textTheme.titleMedium),
            const SizedBox(height: 4),
            if (_daftar.isEmpty)
              Text(tr('Belum ada catatan haid'),
                  key: const Key('siklus_kosong'))
            else
              for (final c in _daftar) _barisRiwayat(tema, c),
          ],
        ),
      ),
    );
  }

  Widget _barisRiwayat(ThemeData tema, CatatanSiklusData c) {
    final gejala = SiklusRepository.pecahGejala(c.gejala);
    return ListTile(
      key: Key('siklus_${c.id}'),
      contentPadding: EdgeInsets.zero,
      dense: true,
      title: Text(
        c.selesai == null
            ? '${fmtTanggalPendekAman(c.mulai)} — ${tr('masih berlangsung')}'
            : '${fmtTanggalPendekAman(c.mulai)} – ${fmtTanggalPendekAman(c.selesai!)}',
      ),
      subtitle: Text(<String>[
        if ((c.aliran ?? '').isNotEmpty) _labelAliran(c.aliran!),
        for (final g in gejala) _labelGejala(g),
        if ((c.catatan ?? '').isNotEmpty) c.catatan!,
      ].join(' · ')),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          IconButton(
            key: Key('ubah_siklus_${c.id}'),
            tooltip: tr('Ubah catatan haid'),
            icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.pencilSimple),
            onPressed: () => _form(c),
          ),
          IconButton(
            key: Key('hapus_siklus_${c.id}'),
            tooltip: tr('Hapus catatan haid'),
            icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.trash),
            onPressed: () => _hapus(c),
          ),
        ],
      ),
    );
  }
}
