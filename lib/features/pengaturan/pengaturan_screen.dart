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
import '../../core/utils/bahasa.dart';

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
        title: Text(tr('Nama panggilan')),
        content: TextField(
          key: const Key('isian_nama_panggilan'),
          controller: pengawas,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
            labelText: tr('Nama'),
            helperText: 'Mis. Budi. Kosongkan untuk memakai nama akun.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(c).pop(),
            child: Text(tr('Batal')),
          ),
          FilledButton(
            key: const Key('simpan_nama_panggilan'),
            onPressed: () => Navigator.of(c).pop(pengawas.text),
            child: Text(tr('Simpan')),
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
        .showSnackBar(SnackBar(content: Text(tr('Mata uang diubah ke {p1}', {'p1': m.label.toString()}))));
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
          judul: tr('Uang masuk bulan ini'),
          keterangan: tr(
              'Dipakai untuk menghitung "uang tersisa" setelah semua tagihan ({bulan}).',
              {'bulan': fmtBulanId(bulan)}),
          anak: <Widget>[
            TextField(
              controller: _pemasukan,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                  labelText: tr('Pemasukan (Rp)'),
                  hintText: tr('Contoh: 8000000 atau 8jt')),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _simpanPemasukan,
              icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.piggyBank),
              label: Text(tr('Simpan pemasukan')),
            ),
          ],
        ),
        _Bagian(
          judul: tr('Mata uang'),
          keterangan: tr(
              'Dipakai untuk semua angka uang di aplikasi. Bawaan: Rupiah (Rp).'),
          anak: <Widget>[
            DropdownButtonFormField<MataUang>(style: AppTema.gayaIsiIsian, 
              key: const Key('pilih_mata_uang'),
              isExpanded: true,
              initialValue: mataUangSekarang,
              decoration: InputDecoration(labelText: tr('Mata uang')),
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
          judul: tr('Data'),
          keterangan: tr(
              'Semua data tersimpan di perangkat ini (offline). Belum ada data yang dikirim ke internet.'),
          anak: <Widget>[
            OutlinedButton.icon(
              onPressed: _isiContoh,
              icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.playlist),
              label: Text(tr('Isi contoh data (7 template)')),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _hapusSemua,
              icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.trash),
              label: Text(tr('Hapus semua data tagihan')),
            ),
          ],
        ),
        _Bagian(
          judul: tr('Cadangan'),
          keterangan: tr(
              'Simpan seluruh data ke satu berkas JSON, atau pulihkan dari berkas cadangan. Berguna saat ganti HP.'),
          anak: <Widget>[
            FilledButton.icon(
              key: const Key('buka_cadangan'),
              onPressed: () => context.push('/cadangan'),
              icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.cloudArrowUp),
              label: Text(tr('Cadangan & pemulihan')),
            ),
          ],
        ),
        _Bagian(
          judul: tr('Pengingat'),
          keterangan: tr(
              'Atur izin notifikasi, uji pengingat, dan lihat panduan khusus merek HP Anda.'),
          anak: <Widget>[
            FilledButton.icon(
              onPressed: () => context.push('/pengingat'),
              icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.bellRinging),
              label: Text(tr('Pengingat & izin')),
            ),
            const SizedBox(height: 12),
            ref.watch(pengingatBerikutnyaProvider).when(
                  data: (d) =>
                      Text(tr('Pengingat terjadwal berikutnya: {p1}', {'p1': d.length.toString()})),
                  loading: () => Text(tr('Menghitung pengingat…')),
                  error: (e, _) => Text(tr('Gagal menghitung pengingat: {p1}', {'p1': e.toString()})),
                ),
          ],
        ),
        _Bagian(
          judul: tr('Ibadah'),
          keterangan: tr(
              'Waktu sholat dihitung di perangkat (offline). Hasil perhitungan, bukan jadwal resmi Kementerian Agama.'),
          anak: <Widget>[
            FilledButton.icon(
              onPressed: () => context.push('/ibadah/jadwal-sholat'),
              icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.clock),
              label: Text(tr('Jadwal sholat')),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => context.push('/ibadah/kalender-hijriah'),
              icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.calendarBlank),
              label: Text(tr('Kalender Hijriah')),
            ),
          ],
        ),
        _Bagian(
          judul: tr('Sapaan'),
          keterangan: tr(
              'Nama yang dipakai menyapa di layar Hari Ini, misalnya "Selamat pagi, Budi".'),
          anak: <Widget>[
            OutlinedButton.icon(
              key: const Key('atur_nama_panggilan'),
              onPressed: _aturNamaPanggilan,
              icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.identificationBadge),
              label: Text(tr('Nama panggilan: {p1}', {'p1': (ref.watch(namaPanggilanProvider).value ?? namaPanggilanBawaan).toString()})),
            ),
          ],
        ),
        _Bagian(
          judul: tr('Kunci, profil & ikon'),
          keterangan: tr(
              'Kunci aplikasi dengan PIN, pisahkan data per profil (pribadi/keluarga/usaha), dan atur lencana ikon serta widget layar utama.'),
          anak: <Widget>[
            FilledButton.icon(
              onPressed: () => context.push('/pengaturan/kunci'),
              icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.lock),
              label: Text(tr('Kunci aplikasi')),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => context.push('/pengaturan/profil'),
              icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.users),
              label: Text(tr('Profil (pribadi / keluarga / usaha)')),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => context.push('/pengaturan/ikon-widget'),
              icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.appWindow),
              label: Text(tr('Ikon & widget layar utama')),
            ),
          ],
        ),
        _Bagian(
          judul: tr('Tentang'),
          anak: <Widget>[
            Center(
              child: Image.asset(
                'assets/logo/logo_lifeos.png',
                width: 200,
                semanticLabel: 'Logo SAM Life OS',
              ),
            ),
            const SizedBox(height: 10),
            Text(
                tr('SAM Life OS · versi {p1} (build {p2}) · {p3}', {'p1': versiAplikasi.toString(), 'p2': nomorBuild.toString(), 'p3': jalurPengembangan.toString()})),
            Text(tr('Zona waktu & format: Indonesia (id-ID), Rupiah')),
            const SizedBox(height: 6),
            Text(tr('Pengingat berjalan di perangkat (tanpa internet).'),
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
          SnackBar(content: Text(tr('Masukkan angka yang valid, contoh 8000000'))));
      return;
    }
    await ref
        .read(pengaturanRepoProvider)
        .simpanPemasukan(waktuSekarang(), rupiahKeSen(n));
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(tr('Pemasukan tersimpan.'))));
    }
  }

  Future<void> _isiContoh() async {
    final n = await ref.read(pengaturanRepoProvider).isiContohData();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('{p1} tagihan contoh ditambahkan.', {'p1': n.toString()}))));
    }
  }

  Future<void> _hapusSemua() async {
    final yakin = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('Hapus semua data?')),
        content: Text(tr('Seluruh tagihan, riwayat pembayaran, dan pemasukan akan dihapus dari perangkat ini. Tindakan ini tidak bisa dibatalkan.')),
        actions: [
          TextButton(onPressed: () => c.pop(false), child: Text(tr('Batal'))),
          FilledButton(onPressed: () => c.pop(true), child: Text(tr('Hapus semua'))),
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
          .showSnackBar(SnackBar(content: Text(tr('Semua data dihapus.'))));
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
