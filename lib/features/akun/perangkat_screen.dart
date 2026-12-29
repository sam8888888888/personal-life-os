/// Layar "Perangkat & pencabutan" — lanjutan audit Poin 1 (10 Okt 2026).
///
/// Gunanya: HP hilang / rusak / dijual. Dari HP yang masih ada, buka layar ini →
/// tekan **Cabut** pada HP itu. Yang terjadi:
///   1. Server menolak HP itu masuk lagi (403) dan menandainya dicabut.
///   2. Kunci data (MDEK) DIPUTAR (epoch naik) — HP itu tidak bisa membuka data
///      baru walau tokennya masih ada.
///   3. HP lain yang sah tetap bisa membuka karena menerima amplop kunci baru
///      (pembungkus kunci per perangkat — lihat `pembungkus_perangkat.dart`).
///   4. Seluruh isi dikirim ulang dari HP ini supaya baris di server tersandi
///      dengan kunci baru.
///
/// HP ini sendiri TIDAK bisa dicabut dari sini — pencabutan selalu dilakukan
/// dari perangkat lain yang masih dipercaya (kalau HP-nya hilang, dari HP yang
/// masih ada).
library;

import 'package:flutter/material.dart';
import 'package:phosphor_glyphs/phosphor_glyphs.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/akun_providers.dart';
import '../../core/utils/bahasa.dart';

/// Ringkasan hasil pencabutan — bentuk ramah untuk layar.
class HasilCabut {
  const HasilCabut({
    required this.namaPerangkat,
    required this.epochBaru,
    required this.perangkatDilayani,
    required this.perangkatGagal,
    required this.catatanSinkron,
  });

  final String namaPerangkat;
  final int epochBaru;
  final int perangkatDilayani;
  final List<String> perangkatGagal;
  final String catatanSinkron;
}

/// Cara mengambil daftar perangkat. Disuntik di uji; bawaan = server sungguhan.
typedef AmbilPerangkat = Future<List<Map<String, dynamic>>> Function();

/// Cara mencabut + memutar kunci. Disuntik di uji.
typedef LakukanCabut = Future<HasilCabut> Function(String deviceUid, String nama);

class PerangkatScreen extends ConsumerStatefulWidget {
  const PerangkatScreen({
    super.key,
    this.ambilPerangkat,
    this.lakukanCabut,
    this.uidPerangkatIni,
  });

  final AmbilPerangkat? ambilPerangkat;
  final LakukanCabut? lakukanCabut;

  /// Id perangkat ini (supaya tombol Cabut tidak muncul untuk HP sendiri).
  final Future<String> Function()? uidPerangkatIni;

  @override
  ConsumerState<PerangkatScreen> createState() => _PerangkatScreenState();
}

class _PerangkatScreenState extends ConsumerState<PerangkatScreen> {
  List<Map<String, dynamic>> _daftar = const [];
  String? _uidIni;
  String? _galat;
  bool _memuat = true;
  String? _sibukUid;

  @override
  void initState() {
    super.initState();
    _muat();
  }

  Future<void> _muat() async {
    setState(() {
      _memuat = true;
      _galat = null;
    });
    try {
      final daftar = await (widget.ambilPerangkat ?? _ambilBawaan)();
      final uidIni = await (widget.uidPerangkatIni ?? _uidBawaan)();
      if (!mounted) return;
      setState(() {
        _daftar = daftar;
        _uidIni = uidIni;
        _memuat = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _galat = '$e';
        _memuat = false;
      });
    }
  }

  Future<List<Map<String, dynamic>>> _ambilBawaan() async {
    final sesi = await ref.read(akunRepoProvider).sesiTersimpan();
    if (sesi == null) {
      throw StateError('Belum masuk akun di HP ini.');
    }
    return ref.read(klienAkunProvider).daftarPerangkat(token: sesi.token);
  }

  Future<String> _uidBawaan() => ref.read(identitasPerangkatProvider).uid();

  /// Alur sungguhan: cabut → putar kunci → samakan kunci mesin sinkron →
  /// paksa kirim ulang seluruh isi dengan kunci baru.
  Future<HasilCabut> _cabutBawaan(String uid, String nama) async {
    final sesi = await ref.read(akunRepoProvider).sesiTersimpan();
    if (sesi == null) {
      throw StateError('Belum masuk akun di HP ini.');
    }
    final uidIni = await _uidBawaan();
    final kunci = ref.read(kunciGelombang3Provider)(sesi.email, uidIni);

    // Samakan dulu isi HP ini dengan server. Kalau tidak, catatan dari HP lain
    // yang belum sampai ke sini tertinggal tersandi dengan kunci lama.
    final kunciSinkron = ref.read(kunciSinkronProvider);
    final sinkron = ref.read(sinkronSemuaProvider);
    final kunciKini = await kunci.kunciDataSinkron(
        sinkron: kunciSinkron, token: sesi.token);
    if (kunciKini == null) {
      throw StateError('Kunci data belum siap. Keluar lalu Masuk lagi.');
    }
    sinkron.pakaiKunci(kunciKini);
    await sinkron.jalan(token: sesi.token);

    // `baris: const []` — isi lokal tidak perlu diputar di sini: di HP isi
    // disimpan polos (dilindungi penyandian basis data) dan disandikan saat
    // MENGIRIM. Karena itu langkah wajibnya adalah putar kunci lalu kirim ulang.
    final putar = await kunci.cabutDanPutar(
      token: sesi.token,
      deviceUidDicabut: uid,
      baris: const [],
    );

    // Mesin sinkron harus memakai kunci yang baru diputar.
    sinkron.pakaiKunci(await kunci.samakanKunciSinkron(kunciSinkron));

    // Kirim ulang SEMUA isi dengan kunci baru.
    await sinkron.lupakanSidikSemua();
    final kirim = await sinkron.jalan(token: sesi.token);

    return HasilCabut(
      namaPerangkat: nama,
      epochBaru: putar.epochBaru,
      perangkatDilayani: putar.perangkatDilayani,
      perangkatGagal: putar.perangkatGagal,
      catatanSinkron: kirim.pesan,
    );
  }

  Future<void> _tanyaCabut(Map<String, dynamic> p) async {
    final uid = '${p['uid'] ?? ''}';
    final nama = '${p['nama'] ?? uid}';
    final setuju = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        key: const Key('perangkat_dialog_cabut'),
        title: Text(tr('Cabut perangkat ini?')),
        content: Text(
          'Perangkat: $nama\n\n'
          'Setelah dicabut: HP itu tidak bisa masuk lagi, dan kunci data '
          'diputar supaya HP itu tidak bisa membuka data baru. '
          'HP lain tetap bisa membuka data seperti biasa. '
          'Pastikan semua HP sudah memakai aplikasi versi terbaru.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(c).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            key: const Key('perangkat_dialog_cabut_ya'),
            onPressed: () => Navigator.of(c).pop(true),
            child: const Text('Cabut'),
          ),
        ],
      ),
    );
    if (setuju != true || !mounted) return;

    setState(() => _sibukUid = uid);
    HasilCabut hasil;
    try {
      hasil = await (widget.lakukanCabut ?? _cabutBawaan)(uid, nama)
          .timeout(const Duration(seconds: 120));
    } catch (e) {
      if (!mounted) return;
      setState(() => _sibukUid = null);
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          key: const Key('perangkat_dialog_gagal'),
          title: Text(tr('Pencabutan gagal')),
          content: Text('$e'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(c).pop(),
              child: const Text('Tutup'),
            ),
          ],
        ),
      );
      return;
    }
    if (!mounted) return;
    // Putaran tunggu dimatikan SEBELUM kotak hasil muncul — jangan biarkan
    // indikator berputar di belakang kotak yang sudah selesai.
    setState(() => _sibukUid = null);
    await _tampilkanHasil(hasil);
    await _muat(); // daftar diambil ulang → perangkat tampil "dicabut"
  }

  Future<void> _tampilkanHasil(HasilCabut hasil) async {
    final List<String> baris = [
      'Kunci data sudah diputar (epoch ${hasil.epochBaru}) — perangkat yang '
          'dicabut tidak bisa lagi membuka data baru.',
      if (hasil.perangkatDilayani > 0)
        '${hasil.perangkatDilayani} perangkat lain sudah menerima kunci baru '
            'tanpa perlu kode pulih.',
      if (hasil.catatanSinkron.isNotEmpty) 'Sinkron ulang: ${hasil.catatanSinkron}',
      if (hasil.perangkatGagal.isNotEmpty)
        'Catatan: ${hasil.perangkatGagal.length} perangkat lain belum menerima '
            'kunci baru (${hasil.perangkatGagal.join('; ')}) — mereka perlu '
            'memasukkan kode pulih.',
    ];
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        key: const Key('perangkat_dialog_hasil'),
        title: Text('${hasil.namaPerangkat} dicabut'),
        content: Text(baris.join('\n\n')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(c).pop(),
            child: const Text('Selesai'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Perangkat & pencabutan'),
        actions: [
          IconButton(
            key: const Key('perangkat_muat_ulang'),
            onPressed: _memuat ? null : _muat,
            icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.arrowsClockwise),
            tooltip: 'Muat ulang',
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _muat,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Semua HP yang memakai akun ini. Kalau satu HP hilang, cabut dari '
              'HP yang masih ada — HP itu tidak bisa membuka data lagi.',
            ),
            const SizedBox(height: 12),
            if (_memuat)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_galat != null)
              Card(
                child: ListTile(
                  key: const Key('perangkat_galat'),
                  leading: const PhosphorDuotoneIcon(PhosphorIconsDuotone.warningCircle),
                  title: Text(tr('Gagal membaca daftar perangkat')),
                  subtitle: Text(_galat!),
                ),
              )
            else if (_daftar.isEmpty)
              Card(
                child: ListTile(
                  key: Key('perangkat_kosong'),
                  leading: PhosphorDuotoneIcon(PhosphorIconsDuotone.devices),
                  title: Text(tr('Belum ada perangkat lain')),
                  subtitle: Text(
                    'Perangkat ini belum tercatat di server. Coba "Periksa '
                    'server akun" / "Sinkron sekarang" di layar Akun.',
                  ),
                ),
              )
            else
              for (final p in _daftar) _kartuPerangkat(p),
          ],
        ),
      ),
    );
  }

  Widget _kartuPerangkat(Map<String, dynamic> p) {
    final uid = '${p['uid'] ?? ''}';
    final nama = '${p['nama'] ?? uid}';
    final milikSaya = uid.isNotEmpty && uid == _uidIni;
    final dicabut = p['dicabut_pada'] != null;
    final terakhir = '${p['terakhir_lihat'] ?? ''}';

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        key: Key('perangkat_$uid'),
        leading: PhosphorDuotoneIcon(
          milikSaya ? PhosphorIconsDuotone.deviceMobile : PhosphorIconsDuotone.devices,
          color: dicabut ? Theme.of(context).colorScheme.outline : null,
        ),
        title: Text(nama),
        subtitle: Text(
          [
            if (milikSaya) 'HP ini',
            if (dicabut) 'SUDAH DICABUT',
            if (uid.isNotEmpty) 'id: $uid',
            if (terakhir.isNotEmpty) 'terakhir dilihat: ${terakhir.split('T').first}',
          ].join(' · '),
        ),
        trailing: milikSaya || dicabut
            ? null
            : _sibukUid == uid
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : TextButton(
                    key: Key('perangkat_cabut_$uid'),
                    onPressed: () => _tanyaCabut(p),
                    child: const Text('Cabut'),
                  ),
      ),
    );
  }
}
