/// Menu Kalori: perkiraan kalori terbakar (aktivitas, tidur) dan asupan makan.
///
/// Batas: SEMUA ANGKA PERKIRAAN dari rumus baku (MET 2024 Adult Compendium &
/// BMR Mifflin-St Jeor). Aplikasi tidak menentukan target diet, tidak menilai
/// makanan, dan bukan pengganti nasihat tenaga kesehatan.
library;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phosphor_glyphs/phosphor_glyphs.dart';

import '../../core/kesehatan/kalori.dart';
import '../../core/utils/bahasa.dart';
import '../../core/utils/waktu.dart';
import '../../data/database/database.dart';
import '../../data/repository/kalori_repository.dart';
import 'provider_kesehatan.dart';

/// Angka bulat dengan pemisah ribuan titik (gaya Indonesia): 1.618.
/// Semua tampilan kalori memakai angka bulat supaya tidak ada kesan presisi
/// yang tidak dimiliki perkiraan ini.
String _angka(num v) {
  final bulat = v.round();
  final teks = bulat.abs().toString();
  final buf = StringBuffer();
  for (var i = 0; i < teks.length; i++) {
    final sisa = teks.length - i;
    buf.write(teks[i]);
    if (sisa > 1 && sisa % 3 == 1) buf.write('.');
  }
  return '${bulat < 0 ? '−' : ''}$buf';
}

/// Jarak/kecepatan: bulat bila pas, kalau tidak satu angka desimal (2,5).
String _angkaJarak(double v) {
  final bulat = v.round();
  if ((v - bulat).abs() < 0.05) return '$bulat';
  return v.toStringAsFixed(1).replaceAll('.', ',');
}

class KaloriScreen extends ConsumerStatefulWidget {
  const KaloriScreen({super.key, this.jamSekarang});

  final DateTime Function()? jamSekarang;

  @override
  ConsumerState<KaloriScreen> createState() => _KaloriScreenState();
}

class _KaloriScreenState extends ConsumerState<KaloriScreen> {
  bool _memuat = true;
  int _tab = 0;

  ProfilKalori _profil = const ProfilKalori();
  RingkasanKalori? _ringkasan;
  List<BarisBakar> _bakar = const <BarisBakar>[];
  List<CatatanMakanData> _makan = const <CatatanMakanData>[];
  double? _beratTerakhir;

  AktivitasKalori _aktivitas = daftarAktivitasKalori.first;
  final TextEditingController _jumlah = TextEditingController();
  double? _hasilHitung;

  DateTime get _sekarang => widget.jamSekarang?.call() ?? waktuSekarang();

  @override
  void initState() {
    super.initState();
    _muat();
  }

  @override
  void dispose() {
    _jumlah.dispose();
    super.dispose();
  }

  Future<void> _muat() async {
    final repo = ref.read(kaloriRepoProvider);
    final profil = await repo.bacaProfil();
    final ringkas = await repo.ringkasanHari(_sekarang, profil: profil);
    final bakar = await repo.daftarBakar(_sekarang);
    final makan = await repo.daftarMakan(_sekarang);
    // Berat terakhir dari catatan Ukuran tubuh dipakai sebagai isian awal
    // profil (pengguna tetap bisa mengubahnya).
    final berat = await ref.read(kesehatanRepoProvider).ukuranTerbaru('berat');
    if (!mounted) return;
    setState(() {
      _profil = profil;
      _ringkasan = ringkas;
      _bakar = bakar;
      _makan = makan;
      _beratTerakhir = berat?.nilai;
      _memuat = false;
    });
  }

  void _pesan(String teks) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(teks)));
  }

  // ── profil ──────────────────────────────────────────────────────────────
  Future<void> _formProfil() async {
    final p = _profil;
    final beratAwal = p.beratKg ?? _beratTerakhir;
    final berat = TextEditingController(
        text: beratAwal == null ? '' : _angka(beratAwal));
    final tinggi = TextEditingController(text: p.tinggiCm == null ? '' : '${p.tinggiCm}');
    final umur = TextEditingController(text: p.umur == null ? '' : '${p.umur}');
    bool laki = p.lakiLaki;
    double faktor = p.faktor;

    final bool? simpan = await showDialog<bool>(
      context: context,
      builder: (k) => StatefulBuilder(
        builder: (k, ubah) => AlertDialog(
          title: Text(tr('Profil kalori')),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                TextField(
                  key: const Key('profil_berat'),
                  controller: berat,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: tr('Berat badan (kg)')),
                ),
                TextField(
                  key: const Key('profil_tinggi'),
                  controller: tinggi,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: tr('Tinggi badan (cm)')),
                ),
                TextField(
                  key: const Key('profil_umur'),
                  controller: umur,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: tr('Umur (tahun)')),
                ),
                SwitchListTile(
                  key: const Key('profil_laki'),
                  contentPadding: EdgeInsets.zero,
                  title: Text(tr('Laki-laki')),
                  subtitle: Text(laki ? tr('Ya') : tr('Tidak (perempuan)')),
                  value: laki,
                  onChanged: (v) => ubah(() => laki = v),
                ),
                const SizedBox(height: 6),
                Text(tr('Tingkat aktivitas harian'), style: const TextStyle(fontSize: 12)),
                DropdownButtonFormField<double>(
                  key: const Key('profil_faktor'),
                  initialValue: faktor,
                  isExpanded: true,
                  items: <DropdownMenuItem<double>>[
                    for (final f in daftarFaktorAktivitas)
                      DropdownMenuItem<double>(
                        value: f.nilai,
                        child: Text(tr(f.kunci), style: const TextStyle(fontSize: 13)),
                      ),
                  ],
                  onChanged: (v) => ubah(() => faktor = v ?? faktor),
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
              key: const Key('simpan_profil_kalori'),
              onPressed: () => Navigator.of(k).pop(true),
              child: Text(tr('Simpan perubahan')),
            ),
          ],
        ),
      ),
    );
    if (simpan != true) return;

    double? desimal(TextEditingController c) =>
        double.tryParse(c.text.trim().replaceAll(',', '.'));
    final baru = ProfilKalori(
      beratKg: desimal(berat),
      tinggiCm: desimal(tinggi),
      umur: int.tryParse(umur.text.trim()),
      lakiLaki: laki,
      faktor: faktor,
    );
    try {
      await ref.read(kaloriRepoProvider).simpanProfil(baru);
    } on GalatKalori catch (e) {
      _pesan(e.pesan);
      return;
    }
    await _muat();
  }

  // ── hitung & simpan pembakaran ──────────────────────────────────────────
  void _hitung() {
    final teks = _jumlah.text.trim().replaceAll(',', '.');
    final angka = double.tryParse(teks);
    final hasil = ref.read(kaloriRepoProvider).hitung(
          aktivitas: _aktivitas,
          profil: _profil,
          menit: _aktivitas.mode == ModeHitung.menit ? angka : null,
          km: _aktivitas.mode == ModeHitung.km ? angka : null,
          ulangan: _aktivitas.mode == ModeHitung.ulangan ? angka?.round() : null,
        );
    setState(() => _hasilHitung = hasil);
    if (hasil == null) {
      _pesan(tr('Isi berat badan di Profil dan jumlah aktivitasnya.'));
    }
  }

  Future<void> _simpanBakar() async {
    final teks = _jumlah.text.trim().replaceAll(',', '.');
    final angka = double.tryParse(teks);
    try {
      await ref.read(kaloriRepoProvider).catatBakar(
            aktivitas: _aktivitas,
            profil: _profil,
            waktu: _sekarang,
            menit: _aktivitas.mode == ModeHitung.menit ? angka : null,
            km: _aktivitas.mode == ModeHitung.km ? angka : null,
            ulangan: _aktivitas.mode == ModeHitung.ulangan ? angka?.round() : null,
          );
    } on GalatKalori catch (e) {
      _pesan(e.pesan);
      return;
    }
    _jumlah.clear();
    setState(() => _hasilHitung = null);
    await _muat();
  }

  Future<void> _hapusBakar(BarisBakar b) async {
    final ya = await showDialog<bool>(
      context: context,
      builder: (k) => AlertDialog(
        title: Text(tr('Hapus catatan ini?')),
        content: Text(tr('{p1} ({p2} kkal) akan dihapus.', {
          'p1': tr(b.label),
          'p2': _angka(b.kalori),
        })),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(k).pop(false),
            child: Text(tr('Batal')),
          ),
          FilledButton(
            key: const Key('konfirmasi_hapus_bakar'),
            onPressed: () => Navigator.of(k).pop(true),
            child: Text(tr('Hapus')),
          ),
        ],
      ),
    );
    if (ya != true) return;
    await ref.read(kaloriRepoProvider).hapusBakar(b.data.id);
    await _muat();
  }

  // ── kalori makanan ──────────────────────────────────────────────────────
  Future<void> _aturKaloriMakan(CatatanMakanData baris) async {
    final kalori = TextEditingController(
        text: baris.kalori == null ? '' : _angka(baris.kalori!));
    final bool? simpan = await showDialog<bool>(
      context: context,
      builder: (k) => AlertDialog(
        title: Text(tr('Kalori makanan')),
        content: TextField(
          key: const Key('kalori_makan'),
          controller: kalori,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
              labelText: tr('Kalori (kkal) — kosongkan bila tidak tahu')),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(k).pop(false),
            child: Text(tr('Batal')),
          ),
          FilledButton(
            key: const Key('simpan_kalori_makan'),
            onPressed: () => Navigator.of(k).pop(true),
            child: Text(tr('Simpan')),
          ),
        ],
      ),
    );
    if (simpan != true) return;
    final teks = kalori.text.trim().replaceAll(',', '.');
    final nilai = teks.isEmpty ? null : double.tryParse(teks);
    try {
      await ref.read(kaloriRepoProvider).aturKaloriMakan(baris.id, nilai);
    } on GalatKalori catch (e) {
      _pesan(e.pesan);
      return;
    }
    await _muat();
  }

  // ── tampilan ────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('Kalori')),
        actions: <Widget>[
          IconButton(
            key: const Key('profil_kalori'),
            tooltip: tr('Profil kalori'),
            icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.user),
            onPressed: _formProfil,
          ),
        ],
      ),
      body: _memuat
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 32),
              children: <Widget>[
                SegmentedButton<int>(
                  segments: <ButtonSegment<int>>[
                    ButtonSegment<int>(
                      value: 0,
                      label: Text(tr('Hari ini'), key: const Key('tab_hari_ini')),
                    ),
                    ButtonSegment<int>(
                      value: 1,
                      label: Text(tr('Bakar'), key: const Key('tab_bakar')),
                    ),
                    ButtonSegment<int>(
                      value: 2,
                      label: Text(tr('Makanan'), key: const Key('tab_makan')),
                    ),
                  ],
                  selected: <int>{_tab},
                  onSelectionChanged: (s) => setState(() => _tab = s.first),
                ),
                const SizedBox(height: 8),
                if (_tab == 0) ..._isiHariIni(tema)
                else if (_tab == 1) ..._isiBakar(tema)
                else ..._isiMakan(tema),
              ],
            ),
    );
  }

  List<Widget> _isiHariIni(ThemeData tema) {
    final r = _ringkasan;
    return <Widget>[
      if (!_profil.lengkap)
        Card(
          key: const Key('profil_kosong'),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(tr('Isi profil dulu supaya keluar bisa dihitung'),
                    style: tema.textTheme.titleSmall),
                const SizedBox(height: 4),
                Text(
                  tr('Hitungan memakai berat, tinggi, dan umur — semuanya diisi Anda sendiri.'),
                  style: tema.textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                FilledButton.icon(
                  key: const Key('isi_profil'),
                  onPressed: _formProfil,
                  icon: const PhosphorDuotoneIcon(
                      PhosphorIconsDuotone.user, size: 18),
                  label: Text(tr('Isi profil')),
                ),
              ],
            ),
          ),
        ),
      if (r != null) ...<Widget>[
        const SizedBox(height: 8),
        Card(
          key: const Key('keluar_kalori'),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(tr('Perkiraan keluar'), style: tema.textTheme.labelLarge),
                const SizedBox(height: 2),
                Text(
                  r.keluar == null
                      ? tr('Belum bisa dihitung — profil belum lengkap')
                      : tr('{p1} kkal', {'p1': _angka(r.keluar!)}),
                  key: const Key('keluar_angka'),
                  style: tema.textTheme.headlineSmall,
                ),
                const SizedBox(height: 4),
                Text(
                  tr('Istirahat (BMR 24 jam) {p1} · Aktivitas {p2} kkal', {
                    'p1': r.bmr == null ? '–' : _angka(r.bmr!),
                    'p2': _angka(r.aktivitas),
                  }),
                  key: const Key('keluar_rinci'),
                  style: tema.textTheme.bodySmall,
                ),
                if (r.tidurKalori != null)
                  Text(
                    tr('Saat tidur {p1} jam ≈ {p2} kkal (bagian dari BMR, bukan tambahan)', {
                      'p1': _angka(r.tidurMenit / 60),
                      'p2': _angka(r.tidurKalori!),
                    }),
                    key: const Key('tidur_kalori'),
                    style: tema.textTheme.bodySmall,
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Card(
          key: const Key('masuk_kalori'),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(tr('Masuk dari makanan'), style: tema.textTheme.labelLarge),
                const SizedBox(height: 2),
                Text(
                  tr('{p1} kkal', {'p1': _angka(r.masuk)}),
                  key: const Key('masuk_angka'),
                  style: tema.textTheme.headlineSmall,
                ),
                Text(
                  tr('Dari {p1} catatan makan hari ini', {
                    'p1': '${r.jumlahMakanBerKalori}',
                  }),
                  style: tema.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        if (r.kebutuhanHarian != null)
          Card(
            key: const Key('kebutuhan_harian'),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(tr('Perkiraan kebutuhan harian'),
                      style: tema.textTheme.labelLarge),
                  const SizedBox(height: 2),
                  Text(
                    tr('{p1} kkal', {'p1': _angka(r.kebutuhanHarian!)}),
                    key: const Key('kebutuhan_angka'),
                    style: tema.textTheme.titleLarge,
                  ),
                  Text(
                    tr('BMR × tingkat aktivitas ({p1}). Angka pembanding, bukan target diet.', {
                      'p1': r.faktor.toStringAsFixed(3).replaceAll('.', ','),
                    }),
                    style: tema.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 8),
        Card(
          key: const Key('selisih_kalori'),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(tr('Selisih masuk dan keluar'), style: tema.textTheme.labelLarge),
                const SizedBox(height: 2),
                Text(
                  _kalimatSelisih(r),
                  key: const Key('selisih_angka'),
                  style: tema.textTheme.titleMedium,
                ),
              ],
            ),
          ),
        ),
      ],
      const SizedBox(height: 8),
      Text(
        tr('Semua angka di sini perkiraan dari rumus baku (MET 2024 Adult Compendium & BMR Mifflin-St Jeor). Bukan pengukuran dan bukan nasihat medis.'),
        key: const Key('catatan_kalori'),
        style: tema.textTheme.bodySmall,
      ),
    ];
  }

  String _kalimatSelisih(RingkasanKalori r) {
    final s = r.selisih;
    if (s == null) return tr('Belum bisa dihitung — profil belum lengkap');
    if (s.abs() < 50) return tr('Masuk dan keluar kurang lebih seimbang');
    if (s < 0) {
      return tr('Masuk {p1} kkal lebih sedikit dari perkiraan keluar', {
        'p1': _angka(-s),
      });
    }
    return tr('Masuk {p1} kkal lebih banyak dari perkiraan keluar', {
      'p1': _angka(s),
    });
  }

  List<Widget> _isiBakar(ThemeData tema) {
    final mode = _aktivitas.mode;
    final labelJumlah = mode == ModeHitung.menit
        ? tr('Jumlah menit')
        : (mode == ModeHitung.km ? tr('Jarak (km)') : tr('Jumlah ulangan'));
    return <Widget>[
      Card(
        key: const Key('kalkulator_kalori'),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(tr('Hitung kalori terbakar'), style: tema.textTheme.titleSmall),
              const SizedBox(height: 8),
              DropdownButtonFormField<AktivitasKalori>(
                key: const Key('pilih_aktivitas'),
                initialValue: _aktivitas,
                isExpanded: true,
                items: <DropdownMenuItem<AktivitasKalori>>[
                  for (final a in daftarAktivitasKalori)
                    DropdownMenuItem<AktivitasKalori>(
                      value: a,
                      child: Text(tr(a.label), style: const TextStyle(fontSize: 13)),
                    ),
                ],
                onChanged: (v) => setState(() {
                  _aktivitas = v ?? _aktivitas;
                  _hasilHitung = null;
                }),
              ),
              TextField(
                key: const Key('jumlah_bakar'),
                controller: _jumlah,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: labelJumlah),
                onChanged: (_) => setState(() => _hasilHitung = null),
              ),
              if (mode == ModeHitung.km && _aktivitas.kph != null)
                Text(
                  tr('Dihitung dengan kecepatan khas {p1} km/j', {
                    'p1': _angkaJarak(_aktivitas.kph!),
                  }),
                  style: tema.textTheme.bodySmall,
                ),
              if (mode == ModeHitung.ulangan && _aktivitas.detikPerUlangan != null)
                Text(
                  tr('Satu ulangan diperkirakan {p1} detik', {
                    'p1': '${_aktivitas.detikPerUlangan}',
                  }),
                  style: tema.textTheme.bodySmall,
                ),
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  OutlinedButton.icon(
                    key: const Key('hitung_kalori'),
                    onPressed: _hitung,
                    icon: const PhosphorDuotoneIcon(
                        PhosphorIconsDuotone.calculator, size: 18),
                    label: Text(tr('Hitung')),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _hasilHitung == null
                          ? ''
                          : tr('≈ {p1} kkal', {'p1': _angka(_hasilHitung!)}),
                      key: const Key('hasil_hitung'),
                      style: tema.textTheme.titleMedium,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                key: const Key('simpan_bakar'),
                onPressed: _simpanBakar,
                icon: const PhosphorDuotoneIcon(
                    PhosphorIconsDuotone.checkCircle, size: 18),
                label: Text(tr('Simpan ke aktivitas')),
              ),
              const SizedBox(height: 4),
              Text(
                tr('MET {p1} · sumber Compendium {p2}', {
                  'p1': _angka(_aktivitas.met),
                  'p2': _aktivitas.sumber,
                }),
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
              Text(tr('Pembakaran hari ini'), style: tema.textTheme.titleSmall),
              if (_bakar.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(tr('Belum ada catatan pembakaran hari ini'),
                      key: const Key('bakar_kosong')),
                )
              else
                for (final b in _bakar)
                  ListTile(
                    key: Key('bakar_${b.data.id}'),
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: Text(tr(b.label)),
                    subtitle: Text(<String>[
                      if (b.data.ulangan != null) '${b.data.ulangan} ×',
                      if (b.data.jarakKm != null)
                        '${_angkaJarak(b.data.jarakKm!)} km',
                      '${b.data.durasiMenit} ${tr('menit')}',
                    ].join(' · ')),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text('${_angka(b.kalori)} kkal'),
                        IconButton(
                          key: Key('hapus_bakar_${b.data.id}'),
                          tooltip: tr('Hapus'),
                          icon: const PhosphorDuotoneIcon(
                              PhosphorIconsDuotone.trash),
                          onPressed: () => _hapusBakar(b),
                        ),
                      ],
                    ),
                  ),
            ],
          ),
        ),
      ),
    ];
  }

  List<Widget> _isiMakan(ThemeData tema) {
    final r = _ringkasan;
    return <Widget>[
      Card(
        key: const Key('total_makan'),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(tr('Masuk dari makanan hari ini'), style: tema.textTheme.labelLarge),
              const SizedBox(height: 2),
              Text(
                tr('{p1} kkal', {'p1': _angka(r?.masuk ?? 0)}),
                key: const Key('total_makan_angka'),
                style: tema.textTheme.headlineSmall,
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 8),
      _bagianMakan(tema),
      const SizedBox(height: 8),
      Text(
        tr('Kalori tiap makanan diisi sendiri — aplikasi tidak menebak isi makanan dan tidak menilai apa yang Anda makan.'),
        style: tema.textTheme.bodySmall,
      ),
    ];
  }

  Widget _bagianMakan(ThemeData tema) {
    final daftar = _makan;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(tr('Catatan makan hari ini'), style: tema.textTheme.titleSmall),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const Key('buka_catat_makan'),
                onPressed: () => context.push('/kesehatan/makan'),
                icon: const PhosphorDuotoneIcon(
                    PhosphorIconsDuotone.forkKnife, size: 18),
                label: Text(tr('Buka catatan makan')),
              ),
            ),
            if (daftar.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(tr('Belum ada catatan makan hari ini'),
                    key: const Key('makan_kosong')),
              )
            else
              for (final m in daftar)
                ListTile(
                  key: Key('makan_${m.id}'),
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: Text(m.isi),
                  subtitle: Text(
                    (m.kalori ?? 0) > 0
                        ? '${_angka(m.kalori!)} kkal'
                        : tr('Kalori belum diisi'),
                    key: Key('makan_kalori_${m.id}'),
                  ),
                  trailing: IconButton(
                    key: Key('atur_kalori_${m.id}'),
                    tooltip: tr('Atur kalori'),
                    icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.pencilSimple),
                    onPressed: () => _aturKaloriMakan(m),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
