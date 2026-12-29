/// Layar "Lupa sandi" — pulihkan akun dengan kode pulih (FR-154).
///
/// Alur:
/// 1. Isi email → [KlienAkun.lupaSandi] (jawaban netral, tidak membocorkan
///    apakah email terdaftar).
/// 2. Isi kode pulih + sandi baru → [KlienAkun.pulihSandi]. Server memutus
///    semua sesi lama dan mengembalikan token baru.
/// 3. Sesi disimpan, lalu kunci data (MDEK) dipulihkan dengan kode pulih yang
///    SAMA — supaya catatan lama tetap bisa dibuka di HP ini.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phosphor_glyphs/phosphor_glyphs.dart';

import '../../core/akun/klien_akun.dart';
import '../../core/providers/akun_providers.dart';
import '../../core/sinkron/kunci_gelombang3.dart';
import '../../core/theme/app_tema.dart';
import '../../core/theme/editorial.dart';
import '../../core/utils/bahasa.dart';

class LupaSandiScreen extends ConsumerStatefulWidget {
  const LupaSandiScreen({super.key, this.emailAwal = ''});

  final String emailAwal;

  @override
  ConsumerState<LupaSandiScreen> createState() => _LupaSandiScreenState();
}

class _LupaSandiScreenState extends ConsumerState<LupaSandiScreen> {
  final _kunciForm = GlobalKey<FormState>();
  late final TextEditingController _email =
      TextEditingController(text: widget.emailAwal);
  final _kode = TextEditingController();
  final _sandiBaru = TextEditingController();
  bool _sibuk = false;
  bool _lihatSandi = false;
  String? _galat;
  String? _tahap1;

  @override
  void dispose() {
    _email.dispose();
    _kode.dispose();
    _sandiBaru.dispose();
    super.dispose();
  }

  Future<void> _tanyaTahap1() async {
    setState(() {
      _galat = null;
      _sibuk = true;
    });
    try {
      final pesan =
          await ref.read(klienAkunProvider).lupaSandi(email: _email.text);
      if (!mounted) return;
      setState(() => _tahap1 = pesan);
    } on AkunGagal catch (e) {
      if (mounted) setState(() => _galat = e.pesan);
    } finally {
      if (mounted) setState(() => _sibuk = false);
    }
  }

  Future<void> _pulihkan() async {
    if (!(_kunciForm.currentState?.validate() ?? false)) return;
    setState(() {
      _sibuk = true;
      _galat = null;
    });
    final klien = ref.read(klienAkunProvider);
    final repo = ref.read(akunRepoProvider);
    try {
      final sesi = await klien.pulihSandi(
        email: _email.text,
        kodePulih: _kode.text,
        sandiBaru: _sandiBaru.text,
      );
      await repo.simpanSesi(sesi);
      // Kunci data (MDEK): pulihkan dengan kode pulih yang SAMA supaya catatan
      // lama tetap terbuka di HP ini. Kalau gagal, pulih sandi tetap berhasil.
      var catatan = '';
      try {
        final uid = await ref.read(identitasPerangkatProvider).uid();
        final kunciG3 = ref.read(kunciGelombang3Provider)(sesi.email, uid);
        var hasil = await kunciG3.siapkan(token: sesi.token);
        if (hasil.status == StatusKunci.perluKodePulih) {
          hasil = await kunciG3.pulihkanDenganKode(
              token: sesi.token, kode: _kode.text.trim());
        }
        if (hasil.status == StatusKunci.siap) {
          await kunciG3.samakanKunciSinkron(ref.read(kunciSinkronProvider));
        } else {
          catatan = ' Sandi sudah baru, tetapi catatan lama belum bisa dibuka '
              'di HP ini — coba kode pulih beberapa saat lagi.';
        }
      } catch (_) {
        catatan = ' Sandi sudah baru, tetapi kunci catatan belum siap — masuk '
            'sekali lagi untuk menyiapkannya.';
      }
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop(true);
      messenger.showSnackBar(
        SnackBar(content: Text('Sandi baru tersimpan.$catatan')),
      );
    } on AkunGagal catch (e) {
      if (mounted) setState(() => _galat = e.pesan);
    } catch (_) {
      if (mounted) {
        setState(() => _galat = 'Terjadi gangguan. Coba lagi sebentar.');
      }
    } finally {
      if (mounted) setState(() => _sibuk = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTema.kertas,
      appBar: AppBar(
        backgroundColor: AppTema.kertas,
        title: Text(tr('Lupa sandi'), style: AppTema.judul(ukuran: 22)),
      ),
      body: Form(
        key: _kunciForm,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
          children: <Widget>[
            Row(
              children: <Widget>[
                const KotakIkon(
                    ikon: PhosphorIconsDuotone.key,
                    warna: WarnaMenu.emas,
                    ukuran: 44,
                    ukuranIkon: 24),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Pakai kode pulih yang Anda simpan saat mendaftar. '
                    'Server hanya menyimpan sidik jarinya, bukan kodenya.',
                    style: AppTema.isi(ukuran: 13, warna: AppTema.tintaRedup),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            TextFormField(
              key: const Key('lupa_email'),
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(labelText: tr('Email akun')),
              validator: (v) => (v == null || !v.contains('@'))
                  ? 'Tulis email yang Anda pakai mendaftar'
                  : null,
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const Key('lupa_tanya'),
                onPressed: _sibuk ? null : _tanyaTahap1,
                icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.question,
                    size: 18),
                label: Text(tr('Cek langkahnya dulu')),
              ),
            ),
            if (_tahap1 != null) ...<Widget>[
              Container(
                key: const Key('lupa_pesan'),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppTema.garis),
                ),
                child: Text(_tahap1!,
                    style: AppTema.isi(ukuran: 13, warna: AppTema.tinta)),
              ),
              const SizedBox(height: 14),
            ],
            TextFormField(
              key: const Key('lupa_kode'),
              controller: _kode,
              decoration: const InputDecoration(labelText: 'Kode pulih'),
              validator: (v) => (v == null || v.trim().length < 8)
                  ? 'Kode pulih minimal 8 karakter'
                  : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('lupa_sandi_baru'),
              controller: _sandiBaru,
              obscureText: !_lihatSandi,
              decoration: InputDecoration(
                labelText: tr('Sandi baru (minimal 8 karakter)'),
                suffixIcon: IconButton(
                  key: const Key('lupa_lihat_sandi'),
                  onPressed: () => setState(() => _lihatSandi = !_lihatSandi),
                  icon: PhosphorDuotoneIcon(
                      _lihatSandi
                          ? PhosphorIconsDuotone.eyeSlash
                          : PhosphorIconsDuotone.eye,
                      size: 20),
                ),
              ),
              validator: (v) => (v == null || v.length < 8)
                  ? 'Sandi baru minimal 8 karakter'
                  : null,
            ),
            if (_galat != null) ...<Widget>[
              const SizedBox(height: 12),
              Text(_galat!,
                  key: const Key('lupa_galat'),
                  style: AppTema.isi(
                      ukuran: 13,
                      tebal: FontWeight.w600,
                      warna: const Color(0xFF9F1239))),
            ],
            const SizedBox(height: 20),
            SizedBox(
              height: 52,
              child: FilledButton.icon(
                key: const Key('lupa_simpan'),
                onPressed: _sibuk ? null : _pulihkan,
                icon: _sibuk
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const PhosphorDuotoneIcon(PhosphorIconsDuotone.lockKey,
                        size: 18),
                label: Text(tr('Simpan sandi baru')),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Semua perangkat lain akan dikeluarkan dan harus masuk ulang '
              'dengan sandi baru.',
              style: AppTema.isi(ukuran: 12, warna: AppTema.tintaRedup),
            ),
          ],
        ),
      ),
    );
  }
}
