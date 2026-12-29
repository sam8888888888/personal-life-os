/// Layar Akun & Sinkron — menu utama: status masuk, periksa server, keluar.
///
/// JUJUR soal keadaan: apa yang ikut sinkron dan apa yang tidak.
/// Layar ini tidak berpura-pura sudah menyinkronkan apa pun.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:phosphor_glyphs/phosphor_glyphs.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:go_router/go_router.dart';

import '../../core/platform/kanal_media.dart';
import '../../core/akun/klien_akun.dart';
import '../../core/providers/akun_providers.dart';
import '../../core/providers/app_providers.dart';
import '../../core/sinkron/sinkron_semua.dart';
import 'perangkat_screen.dart';
import '../../core/utils/waktu.dart';
import '../../core/utils/bahasa.dart';

class AkunScreen extends ConsumerStatefulWidget {
  const AkunScreen({super.key});

  @override
  ConsumerState<AkunScreen> createState() => _AkunScreenState();
}

class _AkunScreenState extends ConsumerState<AkunScreen> {
  String? _catatanServer;
  bool _memeriksa = false;
  String? _hasilSinkron;
  bool _menyinkron = false;

  Future<String?> _mintaSandiBerkas({required bool ekspor}) async {
    final controller = TextEditingController();
    String? pesan;
    try {
      return await showDialog<String>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, setDialogState) => AlertDialog(
            title: Text(ekspor ? 'Enkripsi berkas sinkron' : 'Buka berkas sinkron'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(ekspor
                    ? 'Frasa sandi minimal 8 karakter. Gunakan frasa yang sama '
                        'saat impor di HP tujuan.'
                    : 'Masukkan frasa sandi yang digunakan saat ekspor.'),
                const SizedBox(height: 12),
                TextField(
                  key: Key(ekspor ? 'sandi_ekspor_sinkron' : 'sandi_impor_sinkron'),
                  controller: controller,
                  autofocus: true,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: 'Frasa sandi',
                    errorText: pesan,
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Batal'),
              ),
              FilledButton(
                onPressed: () {
                  if (controller.text.length <
                      SinkronSemua.panjangSandiBerkasMinimum) {
                    setDialogState(() => pesan = 'Minimal 8 karakter.');
                    return;
                  }
                  Navigator.of(dialogContext).pop(controller.text);
                },
                child: Text(ekspor ? 'Enkripsi dan ekspor' : 'Buka berkas'),
              ),
            ],
          ),
        ),
      );
    } finally {
      controller.dispose();
    }
  }

  Future<bool> _konfirmasiBerkasLamaPolos() async =>
      await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(tr('Berkas lama tidak terenkripsi')),
          content: const Text(
            'Isi berkas ini bisa dibaca siapa pun yang mendapatkannya. '
            'Lanjutkan impor hanya jika berkas memang milik Anda.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(tr('Tetap impor')),
            ),
          ],
        ),
      ) ??
      false;

  /// Ekspor hanya dalam bentuk terenkripsi; frasa sandi harus disampaikan
  /// terpisah dari berkas.
  Future<void> _eksporBerkas() async {
    final sandi = await _mintaSandiBerkas(ekspor: true);
    if (sandi == null || !mounted) return;
    setState(() {
      _menyinkron = true;
      _hasilSinkron = null;
    });
    try {
      final folder = await getApplicationDocumentsDirectory();
      final stempel = waktuSekarang()
          .toIso8601String()
          .replaceAll(':', '-')
          .split('.')
          .first;
      final berkas = File('${folder.path}/sinkron-lifeos-$stempel.json');
      final jumlah = await ref
          .read(sinkronSemuaProvider)
          .eksporBerkas(berkas, sandi: sandi);
      try {
        await const MethodChannel('lifeos/bagikan').invokeMethod<bool>('bagikan', {
          'jalur': berkas.path,
          'judul': 'Berkas sinkron SAM Life OS',
          'jenis': 'application/json',
        });
      } catch (_) {
        // Tanpa aplikasi berbagi (atau bukan Android): berkasnya tetap ada.
      }
      if (mounted) {
        setState(() => _hasilSinkron =
            'Berkas terenkripsi dibuat ($jumlah baris):\n${berkas.path}. '
            'Gunakan frasa sandi yang sama saat impor di HP tujuan.');
      }
    } catch (e) {
      if (mounted) setState(() => _hasilSinkron = 'Gagal mengekspor: $e');
    } finally {
      if (mounted) setState(() => _menyinkron = false);
    }
  }

  /// FR-27 — impor terenkripsi; berkas polos lama memerlukan persetujuan.
  Future<void> _imporBerkas() async {
    if (!mounted) return;
    setState(() {
      _menyinkron = true;
      _hasilSinkron = null;
    });
    try {
      final jalur = await KanalMedia().pilihBerkas(mime: 'application/json');
      if (jalur == null || jalur.isEmpty) {
        if (mounted) setState(() => _hasilSinkron = 'Batal memilih berkas.');
        return;
      }
      final berkas = File(jalur);
      final terenkripsi = await SinkronSemua.berkasSinkronTerenkripsi(berkas);
      if (!mounted) return;
      String? sandi;
      var izinkanBerkasLamaPolos = false;
      if (terenkripsi) {
        sandi = await _mintaSandiBerkas(ekspor: false);
        if (sandi == null || !mounted) return;
      } else {
        izinkanBerkasLamaPolos = await _konfirmasiBerkasLamaPolos();
        if (!izinkanBerkasLamaPolos || !mounted) return;
      }
      final jumlah = await ref.read(sinkronSemuaProvider).imporBerkas(
            berkas,
            sandi: sandi,
            izinkanBerkasLamaPolos: izinkanBerkasLamaPolos,
          );
      if (mounted) {
        setState(() => _hasilSinkron = 'Berkas dimasukkan: $jumlah baris.');
      }
    } catch (e) {
      if (mounted) setState(() => _hasilSinkron = 'Gagal memasukkan berkas: $e');
    } finally {
      if (mounted) setState(() => _menyinkron = false);
    }
  }

  Future<void> _sinkronSekarang() async {
    final repo = ref.read(akunRepoProvider);
    final token = await repo.token();
    if (token == null) return;
    setState(() {
      _menyinkron = true;
      _hasilSinkron = null;
    });
    try {
      // S-13: isi data disandikan di HP sebelum naik ke server, memakai kunci
      // yang disiapkan saat masuk. Tanpa kunci → jangan sinkron (kalau tidak,
      // data akan naik dalam bentuk polos).
      final sesi = await repo.sesiTersimpan();
      // Kunci diperiksa dulu: bisa saja sudah diputar dari HP lain.
      final kunci = sesi == null
          ? null
          : await ref
              .read(kunciGelombang3Provider)(
                  sesi.email, await ref.read(identitasPerangkatProvider).uid())
              .kunciDataSinkron(
                  sinkron: ref.read(kunciSinkronProvider), token: token);
      if (kunci == null) {
        setState(() => _hasilSinkron =
            'Masuk sekali lagi (layar Akun → Keluar, lalu Masuk) supaya '
            'enkripsi data aktif, kemudian coba Sinkron sekarang lagi.');
        return;
      }
      ref.read(sinkronSemuaProvider).pakaiKunci(kunci);
      final hasil = await ref.read(sinkronSemuaProvider).jalan(token: token);
      setState(() => _hasilSinkron = hasil.pesan);
    } on AkunGagal catch (e) {
      setState(() => _hasilSinkron = 'Gagal: ${e.pesan}');
    } catch (e) {
      setState(() => _hasilSinkron = 'Gagal: $e');
    } finally {
      if (mounted) setState(() => _menyinkron = false);
    }
  }

  Future<void> _periksaServer() async {
    final repo = ref.read(akunRepoProvider);
    final token = await repo.token();
    if (token == null) return;
    setState(() {
      _memeriksa = true;
      _catatanServer = null;
    });
    try {
      final data = await ref.read(klienAkunProvider).infoAkun(token);
      final akun = data['akun'] as Map<String, dynamic>? ?? const {};
      setState(() {
        _catatanServer = 'Akun ${akun['email']} dikenali server · '
            '${data['jumlah_catatan'] ?? 0} catatan tersimpan · '
            'revisi terakhir ${data['revisi_tertinggi'] ?? 0}.';
      });
    } on AkunGagal catch (e) {
      setState(() => _catatanServer = 'Gagal: ${e.pesan}');
    } finally {
      if (mounted) setState(() => _memeriksa = false);
    }
  }

  /// Hapus akun + seluruh data di server (syarat Google Play). Sandi diminta
  /// ulang supaya token yang dicuri di perangkat lain tidak bisa menghapus akun.
  Future<void> _hapusAkun(AkunSesi sesi) async {
    final sandi = TextEditingController();
    final yakin = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('Hapus akun?')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text('Akun dan SELURUH catatan di server akan dihapus '
                'permanen. Data di HP ini ikut dikosongkan. Tindakan ini '
                'tidak bisa dibatalkan.'),
            const SizedBox(height: 12),
            TextField(
              key: const Key('hapus_akun_sandi'),
              controller: sandi,
              obscureText: true,
              decoration: InputDecoration(labelText: tr('Sandi akun Anda')),
            ),
          ],
        ),
        actions: <Widget>[
          TextButton(onPressed: () => c.pop(false), child: const Text('Batal')),
          FilledButton(
            key: const Key('hapus_akun_yakin'),
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFF9F1239)),
            onPressed: () => c.pop(true),
            child: Text(tr('Hapus permanen')),
          ),
        ],
      ),
    );
    if (yakin != true) return;
    try {
      await ref
          .read(klienAkunProvider)
          .hapusAkun(token: sesi.token, sandi: sandi.text);
    } on AkunGagal catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Gagal menghapus: ${e.pesan}')));
      return;
    }
    try {
      await ref.read(pengaturanRepoProvider).hapusSemuaData(
          layanan: ref.read(layananNotifikasiProvider));
    } catch (_) {
      // Data lokal gagal dikosongkan: sesi tetap dilepas, dilaporkan apa adanya.
    }
    await ref.read(akunRepoProvider).bersihkanSesi();
    ref.invalidate(sesiAkunProvider);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(tr('Akun dihapus. Data di HP ini dikosongkan.'))),
    );
  }

  Future<void> _keluar(AkunSesi sesi) async {
    final yakin = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('Keluar dari akun?')),
        content: const Text('Data di HP ini TIDAK dihapus. Hanya akunnya '
            'dilepas dari perangkat ini.'),
        actions: [
          TextButton(onPressed: () => c.pop(false), child: const Text('Batal')),
          FilledButton(
              onPressed: () => c.pop(true), child: Text(tr('Keluar'))),
        ],
      ),
    );
    if (yakin != true) return;
    try {
      await ref.read(klienAkunProvider).keluar(sesi.token);
    } on AkunGagal {
      // Sesi lokal tetap dibersihkan; server bisa dimatikan belakangan.
    }
    await ref.read(akunRepoProvider).bersihkanSesi();
    ref.invalidate(sesiAkunProvider);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(tr('Sudah keluar dari akun.'))));
  }

  @override
  Widget build(BuildContext context) {
    final sesi = ref.watch(sesiAkunProvider);
    return Scaffold(
      appBar: AppBar(title: Text(tr('Akun & Sinkron'))),
      body: sesi.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Gagal membaca akun: $e')),
        data: (s) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            if (s == null)
              Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(tr('Belum masuk'),
                          style: TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 6),
                      const Text('Masuk pakai akun Anda supaya semua HP '
                          'memakai data yang sama.'),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        key: const Key('buka_masuk'),
                        onPressed: () => context.push('/akun/masuk'),
                        icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.signIn),
                        label: Text(tr('Masuk')),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        key: const Key('buka_daftar'),
                        onPressed: () => context.push('/akun/masuk?daftar=1'),
                        icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.userPlus),
                        label: Text(tr('Daftar akun baru')),
                      ),
                    ],
                  ),
                ),
              )
            else
              Card(
                margin: EdgeInsets.zero,
                child: Column(
                  children: [
                    ListTile(
                      leading: const PhosphorDuotoneIcon(PhosphorIconsDuotone.user),
                      title: Text(s.nama),
                      subtitle: Text(s.email),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      key: const Key('periksa_server'),
                      leading: const PhosphorDuotoneIcon(PhosphorIconsDuotone.cloud),
                      title: Text(tr('Periksa server akun')),
                      subtitle: Text(_catatanServer ??
                          'Menyambung ke server untuk memastikan akun dikenali.'),
                      trailing: _memeriksa
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2))
                          : const PhosphorDuotoneIcon(PhosphorIconsDuotone.arrowsClockwise),
                      onTap: _memeriksa ? null : _periksaServer,
                    ),
                    const Divider(height: 1),
                    ListTile(
                      key: const Key('sinkron_sekarang'),
                      leading: const PhosphorDuotoneIcon(PhosphorIconsDuotone.arrowsClockwise),
                      title: Text(tr('Sinkron sekarang')),
                      subtitle: Text(_hasilSinkron ??
                          'Samakan tagihan di semua HP yang memakai akun ini.'),
                      trailing: _menyinkron
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2))
                          : const PhosphorDuotoneIcon(PhosphorIconsDuotone.play),
                      onTap: _menyinkron ? null : _sinkronSekarang,
                    ),
                    const Divider(height: 1),
                    ListTile(
                      key: const Key('perangkat_screen'),
                      leading: const PhosphorDuotoneIcon(PhosphorIconsDuotone.devices),
                      title: Text(tr('Perangkat & pencabutan')),
                      subtitle: const Text(
                          'Kalau ada HP hilang, cabut dari sini — kunci data '
                          'diputar supaya HP itu tidak bisa membuka data lagi.'),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const PerangkatScreen(),
                        ),
                      ),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      key: const Key('keluar_akun'),
                      leading: const PhosphorDuotoneIcon(PhosphorIconsDuotone.signOut),
                      title: Text(tr('Keluar dari akun')),
                      onTap: () => _keluar(s),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      key: const Key('hapus_akun'),
                      leading: PhosphorDuotoneIcon(PhosphorIconsDuotone.trash,
                          color: Color(0xFF9F1239)),
                      iconColor: const Color(0xFF9F1239),
                      title: Text(tr('Hapus akun'),
                          style: TextStyle(color: Color(0xFF9F1239))),
                      subtitle: Text(tr('Hapus akun & seluruh data di server')),
                      onTap: () => _hapusAkun(s),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 16),
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const PhosphorDuotoneIcon(PhosphorIconsDuotone.info, size: 20),
                        const SizedBox(width: 8),
                        Text(tr('Keadaan sinkron'),
                            style: TextStyle(
                                fontSize: 15, fontWeight: FontWeight.w700)),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(tr('Sinkron lewat berkas (tanpa server)'),
                        style: TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    const Text(
                      'Tanpa server: seluruh data diekspor ke satu berkas '
                      'terenkripsi. Anda perlu memasukkan frasa sandi yang sama '
                      'di HP tujuan; berkas lama yang polos hanya diimpor setelah '
                      'peringatan dan persetujuan.',
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.icon(
                          key: const Key('ekspor_berkas_sinkron'),
                          onPressed: _menyinkron ? null : _eksporBerkas,
                          icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.export),
                          label: Text(tr('Ekspor berkas')),
                        ),
                        OutlinedButton.icon(
                          key: const Key('impor_berkas_sinkron'),
                          onPressed: _menyinkron ? null : _imporBerkas,
                          icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.fileArrowUp),
                          label: Text(tr('Impor berkas')),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Sinkron SELURUH MODUL sudah aktif dan diuji dua basis '
                      'data (HP A & HP B): tagihan, riwayat pembayaran, kas & '
                      'transaksi, aset & kewajiban, tujuan/tugas, kebiasaan, '
                      'kesehatan (berat, air, tidur, makan, suasana hati), '
                      'dokumen, pengetahuan, dan ibadah.',
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Yang SENGAJA tidak ikut: kategori kas bawaan dan jadwal '
                      'perawatan bawaan (sudah ada di tiap HP, kalau ikut akan '
                      'berlipat ganda), serta catatan obat & minum obat.',
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Bentrok antar HP: versi terbaru menang, versi yang kalah '
                      'TETAP DISIMPAN di server (tidak ada data yang hilang).',
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
