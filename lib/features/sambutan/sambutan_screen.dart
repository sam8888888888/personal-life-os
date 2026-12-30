/// Panduan awal 3 layar untuk pengguna baru (FR-153).
///
/// Tiga langkah, semuanya memakai fitur yang SUDAH ada — tidak ada modul baru:
/// 1. Nama panggilan → [namaPenggunaProvider] (sama seperti di Pengaturan).
/// 2. Lokasi sholat → membuka layar jadwal sholat (`/ibadah/jadwal-sholat`).
/// 3. Tagihan pertama → membuka form tagihan (`/tambah`).
///
/// Setelah selesai, penanda `umum.sambutan_selesai` disimpan supaya panduan
/// tidak muncul lagi. Penanda bisa dihapus dari Pengaturan bila perlu.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_glyphs/phosphor_glyphs.dart';

import '../../core/providers/akun_providers.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/app_tema.dart';
import '../../core/theme/editorial.dart';
import '../../core/utils/bahasa.dart';

/// Kunci penanda selesai (disimpan di tabel pengaturan).
const String kunciSambutanSelesai = 'umum.sambutan_selesai';

/// Apakah panduan awal masih perlu ditampilkan?
final sambutanPerluProvider = FutureProvider<bool>((ref) async {
  try {
    final repo = ref.watch(pengaturanRepoProvider);
    final nilai = await repo.bacaTeks(kunciSambutanSelesai, '');
    return nilai != 'ya';
  } catch (_) {
    // Gagal membaca bukan alasan memaksa panduan muncul terus.
    return false;
  }
});

class SambutanScreen extends ConsumerStatefulWidget {
  const SambutanScreen({super.key});

  @override
  ConsumerState<SambutanScreen> createState() => _SambutanScreenState();
}

class _SambutanScreenState extends ConsumerState<SambutanScreen> {
  final PageController _halaman = PageController();
  final TextEditingController _nama = TextEditingController();
  int _indeks = 0;
  bool _menyimpan = false;

  @override
  void dispose() {
    _halaman.dispose();
    _nama.dispose();
    super.dispose();
  }

  Future<void> _selesai() async {
    if (_menyimpan) return;
    setState(() => _menyimpan = true);
    try {
      final nama = _nama.text.trim();
      if (nama.isNotEmpty) {
        await ref.read(namaPenggunaProvider).simpan(nama);
        ref.invalidate(namaPanggilanProvider);
      }
      await ref
          .read(pengaturanRepoProvider)
          .simpan(kunciSambutanSelesai, 'ya');
    } catch (_) {
      // Penanda gagal disimpan: panduan akan muncul lagi — tidak fatal.
    }
    if (!mounted) return;
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Scaffold(
      backgroundColor: AppTema.kertas,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(tr('Langkah {p1} dari 3', {'p1': (_indeks + 1).toString()}),
                        style: AppTema.isi(
                            ukuran: 12.5,
                            tebal: FontWeight.w700,
                            warna: AppTema.emasTeks)),
                  ),
                  TextButton(
                    key: const Key('sambutan_lewat'),
                    onPressed: _selesai,
                    child: Text(tr('Lewati')),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView(
                controller: _halaman,
                onPageChanged: (i) => setState(() => _indeks = i),
                children: <Widget>[
                  _Halaman(
                    ikon: PhosphorIconsDuotone.identificationBadge,
                    judul: tr('Mau dipanggil siapa?'),
                    keterangan: tr('Nama ini dipakai untuk sapaan di layar Hari Ini.'),
                    anak: <Widget>[
                      TextField(
                        key: const Key('sambutan_nama'),
                        controller: _nama,
                        textCapitalization: TextCapitalization.words,
                        decoration: InputDecoration(
                          labelText: tr('Nama panggilan'),
                          hintText: tr('Mis. Budi'),
                        ),
                      ),
                    ],
                  ),
                  _Halaman(
                    ikon: PhosphorIconsDuotone.moonStars,
                    judul: tr('Lokasi sholat'),
                    keterangan: tr(
                        'Waktu sholat dihitung dari kota yang Anda pilih — hasil perhitungan, bukan jadwal resmi Kementerian Agama.'),
                    anak: <Widget>[
                      FilledButton.icon(
                        key: const Key('sambutan_pilih_kota'),
                        onPressed: () => context.push('/ibadah/jadwal-sholat'),
                        icon: const PhosphorDuotoneIcon(
                            PhosphorIconsDuotone.mapPin),
                        label: Text(tr('Pilih kota sholat')),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        tr('Bisa diubah kapan saja di Pengaturan → Ibadah.'),
                        style: tema.textTheme.bodySmall,
                      ),
                    ],
                  ),
                  _Halaman(
                    ikon: PhosphorIconsDuotone.receipt,
                    judul: tr('Satu tagihan pertama'),
                    keterangan: tr(
                        'Catat satu tagihan supaya pengingat dan ringkasan uang langsung berisi. Boleh dilewati.'),
                    anak: <Widget>[
                      FilledButton.icon(
                        key: const Key('sambutan_tambah_tagihan'),
                        onPressed: () => context.push('/tambah'),
                        icon: const PhosphorDuotoneIcon(
                            PhosphorIconsDuotone.plus),
                        label: Text(tr('Tambah tagihan')),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
              child: Row(
                children: <Widget>[
                  if (_indeks > 0)
                    TextButton(
                      key: const Key('sambutan_kembali'),
                      onPressed: () => _halaman.previousPage(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOut),
                      child: Text(tr('Kembali')),
                    ),
                  const Spacer(),
                  FilledButton(
                    key: const Key('sambutan_lanjut'),
                    onPressed: _menyimpan
                        ? null
                        : () {
                            if (_indeks >= 2) {
                              _selesai();
                            } else {
                              _halaman.nextPage(
                                  duration: const Duration(milliseconds: 220),
                                  curve: Curves.easeOut);
                            }
                          },
                    child: Text(_indeks >= 2 ? 'Selesai' : 'Lanjut'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Halaman extends StatelessWidget {
  const _Halaman({
    required this.ikon,
    required this.judul,
    required this.keterangan,
    required this.anak,
  });

  final PhosphorDuotoneIconData ikon;
  final String judul;
  final String keterangan;
  final List<Widget> anak;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 20),
      children: <Widget>[
        KotakIkon(ikon: ikon, warna: WarnaMenu.hijau, ukuran: 56, ukuranIkon: 30),
        const SizedBox(height: 18),
        Text(judul, style: AppTema.judul(ukuran: 27)),
        const SizedBox(height: 8),
        Text(keterangan,
            style: AppTema.isi(ukuran: 14, warna: AppTema.tintaRedup)),
        const SizedBox(height: 20),
        ...anak,
      ],
    );
  }
}
