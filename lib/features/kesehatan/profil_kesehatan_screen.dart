/// FR-117 — Profil kesehatan (golongan darah, alergi, kondisi, obat penting,
/// kontak darurat) dan pintu ke kartu darurat.
///
/// Isi formulir sengaja apa adanya: aplikasi tidak menafsirkan, tidak menilai.
library;

import 'package:flutter/material.dart';
import 'package:phosphor_glyphs/phosphor_glyphs.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/database.dart' show ProfilKesehatanData;
import '../../data/repository/medis_repository.dart';
import 'kesehatan_medis_providers.dart';
import '../../core/theme/app_tema.dart';
import '../../core/utils/bahasa.dart';

/// Profil kesehatan — lewat provider (P3-6). Formulir tetap memakai
/// pengendali teks milik layar; isinya diisi sekali dari nilai provider.
final profilKesehatanProvider =
    FutureProvider.autoDispose<ProfilKesehatanData?>(
        (ref) => ref.watch(repoMedisProvider).ambilProfil());

class ProfilKesehatanScreen extends ConsumerStatefulWidget {
  const ProfilKesehatanScreen({super.key});

  @override
  ConsumerState<ProfilKesehatanScreen> createState() =>
      _ProfilKesehatanScreenState();
}

class _ProfilKesehatanScreenState extends ConsumerState<ProfilKesehatanScreen> {
  final _darah = TextEditingController();
  final _alergi = TextEditingController();
  final _kondisi = TextEditingController();
  final _obat = TextEditingController();
  final _kontakNama = TextEditingController();
  final _kontakTelepon = TextEditingController();
  final _catatan = TextEditingController();
  String _hubungan = 'pasangan';
  bool _sembunyikan = true;
  String? _pesan;

  static const List<String> _golongan = [
    'A', 'B', 'AB', 'O', 'A+', 'B+', 'AB+', 'O+', 'A-', 'B-', 'AB-', 'O-'
  ];
  static const List<String> _hubunganKontak = [
    'pasangan',
    'anak',
    'orangtua',
    'saudara',
    'sahabat',
    'lain',
  ];

  bool _terisi = false;

  @override
  void initState() {
    super.initState();
    // Isi formulir sekali saat nilai pertama datang dari provider.
    ref.listenManual<AsyncValue<ProfilKesehatanData?>>(
      profilKesehatanProvider,
      (sebelum, kini) {
        if (_terisi || !kini.hasValue) return;
        _terisi = true;
        final p = kini.value;
        setState(() {
          if (p != null) {
            _darah.text = p.golonganDarah ?? '';
            _alergi.text = p.alergi ?? '';
            _kondisi.text = p.kondisi ?? '';
            _obat.text = p.obatPenting ?? '';
            _kontakNama.text = p.kontakNama ?? '';
            _kontakTelepon.text = p.kontakTelepon ?? '';
            _catatan.text = p.catatan ?? '';
            _hubungan = p.kontakHubungan ?? 'pasangan';
            _sembunyikan = p.sembunyikanRincianDikunci;
          }
        });
      },
      fireImmediately: true,
    );
  }

  @override
  void dispose() {
    for (final k in [
      _darah,
      _alergi,
      _kondisi,
      _obat,
      _kontakNama,
      _kontakTelepon,
      _catatan,
    ]) {
      k.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_terisi) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return Scaffold(
      appBar: AppBar(title: Text(tr('Profil kesehatan'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 32),
        children: [
          Card(
            child: ListTile(
              leading: PhosphorDuotoneIcon(PhosphorIconsDuotone.identificationBadge),
              title: Text(tr('Dipakai untuk kartu darurat')),
              subtitle: Text(tr('Kartu darurat membuka data ini tanpa internet. Rincian sensitif bisa disembunyikan saat perangkat terkunci.')),
            ),
          ),
          DropdownButtonFormField<String>(style: AppTema.gayaIsiIsian, 
            key: const Key('profil_darah'),
            initialValue: _golongan.contains(_darah.text) ? _darah.text : null,
            decoration: InputDecoration(labelText: tr('Golongan darah')),
            items: [
              for (final g in _golongan)
                DropdownMenuItem(value: g, child: Text(g)),
            ],
            onChanged: (v) => setState(() => _darah.text = v ?? ''),
          ),
          const SizedBox(height: 8),
          _bidang('profil_alergi', _alergi, 'Alergi'),
          _bidang('profil_kondisi', _kondisi, 'Kondisi yang perlu diketahui'),
          _bidang('profil_obat', _obat, 'Obat penting / rutin'),
          const SizedBox(height: 8),
          Text(tr('Kontak darurat'),
              style: Theme.of(context).textTheme.titleMedium),
          _bidang('profil_kontak_nama', _kontakNama, 'Nama kontak'),
          DropdownButtonFormField<String>(style: AppTema.gayaIsiIsian, 
            key: const Key('profil_kontak_hubungan'),
            initialValue: _hubungan,
            decoration: InputDecoration(labelText: tr('Hubungan kontak')),
            items: [
              for (final h in _hubunganKontak)
                DropdownMenuItem(value: h, child: Text(h)),
            ],
            onChanged: (v) => setState(() => _hubungan = v ?? _hubungan),
          ),
          _bidang('profil_kontak_telepon', _kontakTelepon, 'Nomor kontak',
              jenisPapanKetik: TextInputType.phone),
          const SizedBox(height: 8),
          SwitchListTile(
            key: const Key('profil_sembunyikan'),
            value: _sembunyikan,
            onChanged: (v) => setState(() => _sembunyikan = v),
            title: Text(tr('Sembunyikan rincian saat perangkat terkunci')),
            subtitle: Text(tr('Kartu cepat (golongan darah, alergi, kontak) tetap tampil; kondisi & obat hanya setelah perangkat dibuka.')),
          ),
          _bidang('profil_catatan', _catatan, 'Catatan lain', baris: 3),
          const SizedBox(height: 12),
          FilledButton.icon(
            key: const Key('profil_simpan'),
            onPressed: _simpan,
            icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.floppyDisk),
            label: Text(tr('Simpan profil')),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const Key('profil_buka_kartu'),
            onPressed: () => Navigator.of(context).pushNamed('/kesehatan/kartu-darurat'),
            icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.siren),
            label: Text(tr('Buka kartu darurat')),
          ),
          if (_pesan != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(_pesan!, key: const Key('profil_pesan')),
            ),
        ],
      ),
    );
  }

  Widget _bidang(String kunci, TextEditingController kendali, String label,
          {int baris = 1, TextInputType? jenisPapanKetik}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: TextField(
          key: Key(kunci),
          controller: kendali,
          maxLines: baris,
          keyboardType: jenisPapanKetik,
          decoration: InputDecoration(labelText: label),
        ),
      );

  Future<void> _simpan() async {
    try {
      final p = await ref.read(repoMedisProvider).simpanProfil(
            golonganDarah: _darah.text,
            alergi: _alergi.text,
            kondisi: _kondisi.text,
            obatPenting: _obat.text,
            kontakNama: _kontakNama.text,
            kontakHubungan: _hubungan,
            kontakTelepon: _kontakTelepon.text,
            catatan: _catatan.text,
            sembunyikanRincianDikunci: _sembunyikan,
          );
      if (!mounted) return;
      ref.invalidate(profilKesehatanProvider);
      await ref.read(profilKesehatanProvider.future);
      if (!mounted) return;
      setState(() => _pesan = MedisRepository.kartuSiap(p)
          ? 'Profil tersimpan. Kartu darurat sudah bisa dipakai.'
          : 'Profil tersimpan. Isi minimal dua bagian supaya kartu darurat '
              'berguna (mis. golongan darah + kontak).');
    } catch (e) {
      if (!mounted) return;
      setState(() => _pesan = 'Belum bisa disimpan: $e');
    }
  }
}
