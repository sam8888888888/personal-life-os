/// Layar masuk / daftar akun — pintu ke sinkron antar HP.
///
/// Gaya: desain baru (panduan 27 Des 2026 §6 Masuk) — latar zamrud penuh,
/// lingkaran "SAM", judul besar Fraunces, kolom putih, tombol krem-emas.
/// Semua Key `akun_*`, mode Masuk/Daftar, kolom Nama, validasi, pesan galat,
/// keadaan sibuk, baris "Server: …", dan judul "Masuk akun"/"Daftar akun"
/// DIPERTAHANKAN.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_glyphs/phosphor_glyphs.dart';

import '../../core/akun/klien_akun.dart';
import '../../core/providers/akun_providers.dart';
import '../../core/providers/app_providers.dart';
import '../../core/sinkron/kunci_gelombang3.dart';
import '../../core/theme/app_tema.dart';
import '../../core/theme/editorial.dart';
import 'kode_pulih_screen.dart';
import 'lupa_sandi_screen.dart';
import '../../core/utils/bahasa.dart';

class MasukScreen extends ConsumerStatefulWidget {
  const MasukScreen({super.key, this.mulaiDaftar = false});

  /// true = langsung membuka tab "Daftar".
  final bool mulaiDaftar;

  @override
  ConsumerState<MasukScreen> createState() => _MasukScreenState();
}

class _MasukScreenState extends ConsumerState<MasukScreen> {
  final _kunciForm = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _nama = TextEditingController();
  final _sandi = TextEditingController();
  late bool _daftar = widget.mulaiDaftar;
  bool _sibuk = false;
  String? _galat;

  @override
  void dispose() {
    _email.dispose();
    _nama.dispose();
    _sandi.dispose();
    super.dispose();
  }

  Future<void> _kirim() async {
    if (!(_kunciForm.currentState?.validate() ?? false)) return;
    setState(() {
      _sibuk = true;
      _galat = null;
    });
    final klien = ref.read(klienAkunProvider);
    final repo = ref.read(akunRepoProvider);
    try {
      final sesi = _daftar
          ? await klien.daftar(
              email: _email.text, nama: _nama.text, sandi: _sandi.text)
          : await klien.masuk(email: _email.text, sandi: _sandi.text);
      await repo.simpanSesi(sesi);
      // S-13: siapkan kunci data sinkron selagi sandi masih di tangan. Mulai
      // sekarang isi data disandikan di HP sebelum naik ke server.
      var catatan = '';
      try {
        await ref.read(kunciSinkronProvider).siapkan(
              klien: klien,
              token: sesi.token,
              email: sesi.email,
              sandi: _sandi.text,
            );
        // Nama akun dipakai untuk sapaan bila pengguna belum mengisi sendiri.
        await ref.read(namaPenggunaProvider).isiDariAkunBilaKosong(sesi.nama);
      } on AkunGagal catch (e) {
        catatan = ' Catatan: ${e.pesan}';
      } catch (_) {
        catatan = ' Catatan: kunci enkripsi belum siap — masuk sekali lagi '
            'untuk mengaktifkannya.';
      }
      // Gelombang 3: kunci data per PERANGKAT (MDEK) + kode pulih. Kalau jalur
      // ini belum terjangkau (server v2 belum dipasang di alamat ini), masuk
      // tetap berhasil dan keadaannya dilaporkan apa adanya — tidak diklaim siap.
      try {
        final uidPerangkat = await ref.read(identitasPerangkatProvider).uid();
        final kunciG3 = ref.read(kunciGelombang3Provider)(sesi.email, uidPerangkat);
        var hasil = await kunciG3.siapkan(token: sesi.token);
        // Kunci tersimpan bisa sudah usang bila diputar dari HP lain.
        // (Akun baru dilewati: kode pulihnya harus tetap ditampilkan.)
        if (hasil.kodePulihBaru == null) {
          hasil = await kunciG3.segarkan(token: sesi.token) ?? hasil;
        }
        if (hasil.status == StatusKunci.perluKodePulih && mounted) {
          final kode = await Navigator.of(context).push<String>(
            MaterialPageRoute(
              builder: (_) => KodePulihMasukScreen(pesan: hasil.pesan),
            ),
          );
          if (kode != null) {
            hasil = await kunciG3.pulihkanDenganKode(token: sesi.token, kode: kode);
            // Verifier kode pulih didaftarkan supaya "Lupa sandi" bisa dipakai.
            try {
              await klien.aturKodePulih(
                  token: sesi.token, sandi: _sandi.text, kodePulih: kode);
            } catch (_) {
              // Opsional: tanpa verifier, lupa sandi belum bisa dipakai akun ini.
            }
          } else {
            catatan += ' Catatan: kode pulih belum dimasukkan — data lama belum '
                'bisa dibuka di HP ini.';
          }
        }
        if (hasil.kodePulihBaru != null) {
          // Daftarkan verifier kode pulih (server hanya menyimpan hash-nya).
          try {
            await klien.aturKodePulih(
                token: sesi.token,
                sandi: _sandi.text,
                kodePulih: hasil.kodePulihBaru!);
          } catch (_) {
            // Tidak menggagalkan masuk bila server belum mendukung.
          }
        }
        if (hasil.kodePulihBaru != null && mounted) {
          await Navigator.of(context).push<bool>(
            MaterialPageRoute(
              builder: (_) => KodePulihTampilScreen(
                kode: hasil.kodePulihBaru!,
                namaAkun: sesi.email,
              ),
            ),
          );
        }
        if (hasil.status == StatusKunci.siap) {
          await kunciG3.samakanKunciSinkron(ref.read(kunciSinkronProvider));
        }
        if (hasil.status == StatusKunci.pulihGagal) {
          catatan += ' Catatan: ${hasil.pesan ?? 'kode pulih tidak cocok.'}';
        }
      } on AkunGagal catch (e) {
        catatan += ' Catatan: kunci perangkat belum bisa disiapkan (${e.pesan}).';
      } catch (_) {
        catatan += ' Catatan: kunci perangkat belum bisa disiapkan.';
      }
      ref.invalidate(sesiAkunProvider);
      ref.invalidate(namaPanggilanProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('Berhasil masuk sebagai {p1}.{p2}', {'p1': sesi.email.toString(), 'p2': catatan.toString()}))),
      );
      Navigator.of(context).pop();
    } on AkunGagal catch (e) {
      setState(() => _galat = e.pesan);
    } catch (e) {
      setState(() => _galat = 'Gagal: $e');
    } finally {
      if (mounted) setState(() => _sibuk = false);
    }
  }

  InputDecoration _hiasan(String label) => InputDecoration(
        labelText: label,
        filled: true,
        fillColor: Colors.white,
        labelStyle: AppTema.isi(ukuran: 13, warna: AppTema.tintaRedup),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppTema.garis),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppTema.garis),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppTema.emasDiZamrud, width: 1.6),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final alamat = ref.watch(klienAkunProvider).alamat;
    return Scaffold(
      backgroundColor: AppTema.zamrud,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(22, 8, 22, 32),
          children: <Widget>[
            Align(
              alignment: Alignment.centerLeft,
              child: IconButton(
                tooltip: tr('Kembali'),
                onPressed: () => context.canPop() ? context.pop() : context.go('/lainnya'),
                icon: const IkonDuo(PhosphorIconsDuotone.arrowLeft, ukuran: 22),
              ),
            ),
            const SizedBox(height: 8),
            Center(
              child: Container(
                width: 74,
                height: 74,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: AppTema.emasDiZamrud, width: 1.6),
                ),
                alignment: Alignment.center,
                child: Text(
                  tr('SAM'),
                  style: AppTema.judul(
                    ukuran: 20,
                    warna: AppTema.emasDiZamrud,
                  ).copyWith(letterSpacing: 1.4),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              tr('Hidup tertata, hati tenang.'),
              textAlign: TextAlign.center,
              style: AppTema.judul(ukuran: 32, warna: Colors.white),
            ),
            const SizedBox(height: 8),
            Text(
              tr('Uang, kerja, keluarga, dan kesehatan — satu tempat yang aman.'),
              textAlign: TextAlign.center,
              style: AppTema.isi(
                ukuran: 13,
                warna: Colors.white.withValues(alpha: 0.84),
              ),
            ),
            const SizedBox(height: 26),
            Text(
              _daftar ? 'Daftar akun' : 'Masuk akun',
              style: AppTema.isi(
                ukuran: 12,
                tebal: FontWeight.w700,
                warna: AppTema.emasDiZamrud,
              ).copyWith(letterSpacing: 1.3),
            ),
            const SizedBox(height: 8),
            Text(
              tr('Satu akun untuk semua HP. Data tetap tersimpan di HP — akun ini yang menyatukannya.'),
              style: AppTema.isi(
                ukuran: 12.5,
                warna: Colors.white.withValues(alpha: 0.8),
              ),
            ),
            const SizedBox(height: 14),
            Form(
              key: _kunciForm,
              child: Column(
                children: <Widget>[
                  TextFormField(
                    key: const Key('akun_email'),
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    autocorrect: false,
                    style: AppTema.isi(ukuran: 14),
                    decoration: _hiasan('Email'),
                    validator: (v) {
                      final t = (v ?? '').trim();
                      if (t.isEmpty) return 'Email belum diisi.';
                      if (!t.contains('@') || !t.contains('.')) {
                        return 'Alamat email belum benar.';
                      }
                      return null;
                    },
                  ),
                  if (_daftar) ...<Widget>[
                    const SizedBox(height: 12),
                    TextFormField(
                      key: const Key('akun_nama'),
                      controller: _nama,
                      textCapitalization: TextCapitalization.words,
                      style: AppTema.isi(ukuran: 14),
                      decoration: _hiasan('Nama'),
                      validator: (v) => (v ?? '').trim().isEmpty
                          ? 'Nama belum diisi.'
                          : null,
                    ),
                  ],
                  const SizedBox(height: 12),
                  TextFormField(
                    key: const Key('akun_sandi'),
                    controller: _sandi,
                    obscureText: true,
                    style: AppTema.isi(ukuran: 14),
                    decoration: _hiasan('Sandi (minimal 8 huruf/angka)'),
                    validator: (v) => (v ?? '').length < 8
                        ? 'Sandi minimal 8 huruf/angka.'
                        : null,
                  ),
                ],
              ),
            ),
            if (_galat != null) ...<Widget>[
              const SizedBox(height: 12),
              Text(
                _galat!,
                key: const Key('akun_galat'),
                style: AppTema.isi(ukuran: 12.5, warna: const Color(0xFFFFD3CC)),
              ),
            ],
            const SizedBox(height: 18),
            SizedBox(
              height: 52,
              child: FilledButton.icon(
                key: const Key('akun_kirim'),
                onPressed: _sibuk ? null : _kirim,
                style: FilledButton.styleFrom(
                  backgroundColor: AppTema.emasDiZamrud,
                  foregroundColor: AppTema.zamrud,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                icon: _sibuk
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const IkonDuo(PhosphorIconsDuotone.signIn,
                        ukuran: 18, warna: AppTema.zamrud, opasitasKedua: 0.3),
                label: Text(
                  _daftar ? 'Daftar & masuk' : 'Masuk',
                  style: AppTema.isi(
                    ukuran: 14.5,
                    tebal: FontWeight.w700,
                    warna: AppTema.zamrud,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextButton(
              key: const Key('akun_ganti_mode'),
              onPressed: _sibuk
                  ? null
                  : () => setState(() {
                        _daftar = !_daftar;
                        _galat = null;
                      }),
              child: Text(
                _daftar
                    ? 'Sudah punya akun? Masuk di sini'
                    : 'Belum punya akun? Daftar di sini',
                style: AppTema.isi(
                  ukuran: 13,
                  tebal: FontWeight.w600,
                  warna: Colors.white,
                ),
              ),
            ),
            if (!_daftar) ...<Widget>[
              const SizedBox(height: 2),
              TextButton(
                key: const Key('akun_lupa_sandi'),
                onPressed: _sibuk
                    ? null
                    : () => Navigator.of(context).push<bool>(
                          MaterialPageRoute(
                            builder: (_) =>
                                LupaSandiScreen(emailAwal: _email.text),
                          ),
                        ),
                child: Text(
                  tr('Lupa sandi?'),
                  style: AppTema.isi(
                    ukuran: 13,
                    tebal: FontWeight.w600,
                    warna: Colors.white,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 6),
            Text(
              tr('Server: {p1}', {'p1': alamat.toString()}),
              textAlign: TextAlign.center,
              style: AppTema.isi(
                ukuran: 11.5,
                warna: Colors.white.withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              tr('Isi catatan disandikan di HP sebelum dikirim. Kunci tidak ikut tersimpan di server.'),
              textAlign: TextAlign.center,
              style: AppTema.isi(
                ukuran: 11,
                warna: Colors.white.withValues(alpha: 0.55),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
