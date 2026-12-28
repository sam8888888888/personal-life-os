/// Pengaturan: pemasukan bulanan (bahan hitung "uang tersisa"), data & info.
library;

import '../../core/versi.dart';
import '../../core/utils/waktu.dart';
import 'package:flutter/material.dart';
import 'package:phosphor_glyphs/phosphor_glyphs.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/profil/nama_pengguna.dart';
import '../../core/theme/app_tema.dart';
import '../../core/providers/akun_providers.dart';
import '../../core/providers/app_providers.dart';
import '../../core/utils/mata_uang.dart';
import '../../core/utils/tanggal_utils.dart';
import '../../core/utils/uang_utils.dart';
import 'mata_uang_pengaturan.dart';
import 'fr152_pengaturan.dart';

class PengaturanScreen extends ConsumerStatefulWidget {
  const PengaturanScreen({super.key});

  @override
  ConsumerState<PengaturanScreen> createState() => _PengaturanScreenState();
}

class _PengaturanScreenState extends ConsumerState<PengaturanScreen> {
  final _pemasukan = TextEditingController();
  bool _terisi = false;

  /// Permintaan Anda 26 Sep 2026: sapaan di layar Hari Ini memakai NAMA
  /// ("Selamat pagi, Budi"). Isian ini opsional — kosong berarti memakai
  /// nama akun, dan bila akun belum ada memakai "Anda".
  Future<void> _aturNamaPanggilan() async {
    final pengguna = ref.read(namaPenggunaProvider);
    final pengawas = TextEditingController(text: await pengguna.baca());
    if (!mounted) {
      pengawas.dispose();
      return;
    }
    final nama = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Nama panggilan'),
        content: TextField(
          key: const Key('isian_nama_panggilan'),
          controller: pengawas,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Nama',
            helperText: 'Mis. Budi. Kosongkan untuk memakai nama akun.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(c).pop(),
            child: const Text('Batal'),
          ),
          FilledButton(
            key: const Key('simpan_nama_panggilan'),
            onPressed: () => Navigator.of(c).pop(pengawas.text),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    pengawas.dispose();
    if (nama == null) return;
    await pengguna.simpan(nama);
    ref.invalidate(namaPanggilanProvider);
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(nama.trim().isEmpty
            ? 'Nama panggilan dikosongkan — sapaan memakai nama akun.'
            : 'Nama panggilan disimpan: ${nama.trim()}'),
      ),
    );
  }

  /// FR-67: simpan pilihan mata uang lalu perbarui seluruh label uang.
  Future<void> _ubahMataUang(MataUang m) async {
    final db = ref.read(databaseProvider);
    await simpanMataUang(db, m);
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('Mata uang diubah ke ${m.label}')));
  }

  @override
  Widget build(BuildContext context) {
    final bulan = waktuSekarang();
    final pemasukan = ref.watch(pemasukanBulanIniProvider);
    final mataUangSekarang = ref.watch(mataUangProvider).value ?? mataUangAktif;

    pemasukan.whenData((v) {
      if (!_terisi && v > 0) {
        _pemasukan.text = (v / 100).round().toString();
        _terisi = true;
      }
    });

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 40),
      children: <Widget>[
        _Bagian(
          judul: 'Uang masuk bulan ini',
          keterangan: 'Dipakai untuk menghitung "uang tersisa" setelah semua '
              'tagihan (${fmtBulanId(bulan)}).',
          anak: <Widget>[
            TextField(
              controller: _pemasukan,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                  labelText: 'Pemasukan (Rp)',
                  hintText: 'Contoh: 8000000 atau 8jt'),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _simpanPemasukan,
              icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.piggyBank),
              label: const Text('Simpan pemasukan'),
            ),
          ],
        ),
        _Bagian(
          judul: 'Mata uang',
          keterangan: 'Dipakai untuk semua angka uang di aplikasi. '
              'Bawaan: Rupiah (Rp).',
          anak: <Widget>[
            DropdownButtonFormField<MataUang>(style: AppTema.gayaIsiIsian, 
              key: const Key('pilih_mata_uang'),
              isExpanded: true,
              initialValue: mataUangSekarang,
              decoration: const InputDecoration(labelText: 'Mata uang'),
              items: MataUang.values
                  .map((m) => DropdownMenuItem(value: m, child: Text(m.label)))
                  .toList(),
              onChanged: (m) {
                if (m != null) _ubahMataUang(m);
              },
            ),
          ],
        ),
        const _Bagian(judul: null, anak: <Widget>[PilihanBahasa()]),
        const _Bagian(judul: null, anak: <Widget>[BagianKurs()]),
        _Bagian(
          judul: 'Data',
          keterangan: 'Semua data tersimpan di perangkat ini (offline). '
              'Belum ada data yang dikirim ke internet.',
          anak: <Widget>[
            OutlinedButton.icon(
              onPressed: _isiContoh,
              icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.playlist),
              label: const Text('Isi contoh data (7 template)'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _hapusSemua,
              icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.trash),
              label: const Text('Hapus semua data tagihan'),
            ),
          ],
        ),
        _Bagian(
          judul: 'Cadangan',
          keterangan: 'Simpan seluruh data ke satu berkas JSON, atau pulihkan '
              'dari berkas cadangan. Berguna saat ganti HP.',
          anak: <Widget>[
            FilledButton.icon(
              key: const Key('buka_cadangan'),
              onPressed: () => context.push('/cadangan'),
              icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.cloudArrowUp),
              label: const Text('Cadangan & pemulihan'),
            ),
          ],
        ),
        _Bagian(
          judul: 'Pengingat',
          keterangan: 'Atur izin notifikasi, uji pengingat, dan lihat panduan '
              'khusus merek HP Anda.',
          anak: <Widget>[
            FilledButton.icon(
              onPressed: () => context.push('/pengingat'),
              icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.bellRinging),
              label: const Text('Pengingat & izin'),
            ),
            const SizedBox(height: 12),
            ref.watch(pengingatBerikutnyaProvider).when(
                  data: (d) =>
                      Text('Pengingat terjadwal berikutnya: ${d.length}'),
                  loading: () => const Text('Menghitung pengingat…'),
                  error: (e, _) => Text('Gagal menghitung pengingat: $e'),
                ),
          ],
        ),
        _Bagian(
          judul: 'Ibadah',
          keterangan: 'Waktu sholat dihitung di perangkat (offline). '
              'Hasil perhitungan, bukan jadwal resmi Kementerian Agama.',
          anak: <Widget>[
            FilledButton.icon(
              onPressed: () => context.push('/ibadah/jadwal-sholat'),
              icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.clock),
              label: const Text('Jadwal sholat'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => context.push('/ibadah/kalender-hijriah'),
              icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.calendarBlank),
              label: const Text('Kalender Hijriah'),
            ),
          ],
        ),
        _Bagian(
          judul: 'Sapaan',
          keterangan: 'Nama yang dipakai menyapa di layar Hari Ini, '
              'misalnya "Selamat pagi, Budi".',
          anak: <Widget>[
            OutlinedButton.icon(
              key: const Key('atur_nama_panggilan'),
              onPressed: _aturNamaPanggilan,
              icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.identificationBadge),
              label: Text('Nama panggilan: '
                  '${ref.watch(namaPanggilanProvider).value ?? namaPanggilanBawaan}'),
            ),
          ],
        ),
        _Bagian(
          judul: 'Kunci, profil & ikon',
          keterangan: 'Kunci aplikasi dengan PIN, pisahkan data per profil '
              '(pribadi/keluarga/usaha), dan atur lencana ikon serta widget '
              'layar utama.',
          anak: <Widget>[
            FilledButton.icon(
              onPressed: () => context.push('/pengaturan/kunci'),
              icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.lock),
              label: const Text('Kunci aplikasi'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => context.push('/pengaturan/profil'),
              icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.users),
              label: const Text('Profil (pribadi / keluarga / usaha)'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => context.push('/pengaturan/ikon-widget'),
              icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.appWindow),
              label: const Text('Ikon & widget layar utama'),
            ),
          ],
        ),
        _Bagian(
          judul: 'Tentang',
          anak: <Widget>[
            Center(
              child: Image.asset(
                'assets/logo/logo_lifeos.png',
                width: 200,
                semanticLabel: 'Logo SAM Life OS',
              ),
            ),
            const SizedBox(height: 10),
            const Text(
                'SAM Life OS · versi $versiAplikasi (build $nomorBuild) · $jalurPengembangan'),
            const Text('Zona waktu & format: Indonesia (id-ID), Rupiah'),
            const SizedBox(height: 6),
            const Text('Pengingat berjalan di perangkat (tanpa internet).',
                style: TextStyle(fontStyle: FontStyle.italic)),
          ],
        ),
      ],
    );
  }

  Future<void> _simpanPemasukan() async {
    final n = parseRupiah(_pemasukan.text);
    if (n == null || n <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Masukkan angka yang valid, contoh 8000000')));
      return;
    }
    await ref
        .read(pengaturanRepoProvider)
        .simpanPemasukan(waktuSekarang(), rupiahKeSen(n));
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Pemasukan tersimpan.')));
    }
  }

  Future<void> _isiContoh() async {
    final n = await ref.read(pengaturanRepoProvider).isiContohData();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$n tagihan contoh ditambahkan.')));
    }
  }

  Future<void> _hapusSemua() async {
    final yakin = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Hapus semua data?'),
        content: const Text('Seluruh tagihan, riwayat pembayaran, dan pemasukan '
            'akan dihapus dari perangkat ini. Tindakan ini tidak bisa dibatalkan.'),
        actions: [
          TextButton(onPressed: () => c.pop(false), child: const Text('Batal')),
          FilledButton(onPressed: () => c.pop(true), child: const Text('Hapus semua')),
        ],
      ),
    );
    if (yakin != true) return;
    // PB-11: bawa serta layanan notifikasi agar jadwal lama ikut dibatalkan.
    await ref
        .read(pengaturanRepoProvider)
        .hapusSemuaData(layanan: ref.read(layananNotifikasiProvider));
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Semua data dihapus.')));
    }
  }
}

/// Satu bagian Pengaturan: kartu putih, judul serif (Fraunces), keterangan,
/// lalu isinya. Desain baru 27 Des 2026 — bentuk yang dipakai ulang di layar
/// turunan lain.
class _Bagian extends StatelessWidget {
  const _Bagian({this.judul, this.keterangan, required this.anak});

  final String? judul;
  final String? keterangan;
  final List<Widget> anak;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: tema.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (judul != null)
            Text(judul!, style: AppTema.judul(ukuran: 18, warna: AppTema.tinta)),
          if (keterangan != null) ...<Widget>[
            const SizedBox(height: 6),
            Text(keterangan!,
                style: AppTema.isi(ukuran: 12.5, warna: AppTema.tintaRedup)),
          ],
          const SizedBox(height: 12),
          ...anak,
        ],
      ),
    );
  }
}
