/// Layar Pengingat: status izin, panduan per merek HP, uji notifikasi,
/// dan pratinjau jadwal pengingat berikutnya (FR-10 … FR-16).
library;

import 'package:flutter/material.dart';
import 'package:phosphor_glyphs/phosphor_glyphs.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/notifikasi/jejak.dart';
import '../../core/notifikasi/layanan_notifikasi.dart';
import '../../core/notifikasi/model_pengingat.dart';
import '../../core/providers/app_providers.dart';
import '../../core/utils/tanggal_utils.dart';
import 'layanan_panduan.dart';
import '../../core/utils/bahasa.dart';

class PengingatScreen extends ConsumerStatefulWidget {
  const PengingatScreen({super.key});

  @override
  ConsumerState<PengingatScreen> createState() => _PengingatScreenState();
}

class _PengingatScreenState extends ConsumerState<PengingatScreen> {
  Future<({String merek, String model, String android})>? _perangkat;
  StatusIzinPengingat? _izin;
  List<({int id, String? judul, DateTime? waktu})> _tertunda = const [];
  List<String> _jejak = const [];
  // PB-09/PB-10: hasil sinkronisasi terakhir & status penjadwal — ditampilkan
  // apa adanya supaya pengguna tahu kalau ada jadwal yang gagal terpasang.
  HasilPasang? _hasilPasang;
  bool _penjadwalSiap = false;

  @override
  void initState() {
    super.initState();
    _perangkat = infoPerangkat();
    WidgetsBinding.instance.addPostFrameCallback((_) => _muatStatus());
  }

  Future<void> _muatStatus() async {
    final l = ref.read(layananNotifikasiProvider);
    final izin = await l.statusIzin();
    final tertunda = await l.tertunda();
    final jejak = await bacaJejak(maks: 5);
    if (!mounted) return;
    setState(() {
      _izin = izin;
      _tertunda = tertunda;
      _hasilPasang = l.hasilPasangTerakhir;
      _penjadwalSiap = l.siap;
      _jejak = jejak
          .map((j) => [
                j['jenis']?.toString() ?? '-',
                j['hasil']?.toString() ?? j['galat']?.toString() ?? '',
                j['terjadwal']?.toString() ?? '',
              ].where((s) => s.isNotEmpty).join(' · '))
          .toList();
    });
  }

  Future<void> _pesan(String teks) async {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(teks)));
  }

  @override
  Widget build(BuildContext context) {
    final jadwal = ref.watch(pengingatBerikutnyaProvider);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _statusIzin(),
        const SizedBox(height: 12),
        _aksiCepat(),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('Jadwal pengingat berikutnya'),
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 4),
                Text(
                  tr('Disusun ulang otomatis setiap aplikasi dibuka dan tiap 6 jam lewat pekerja latar.'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                jadwal.when(
                  data: (daftar) => daftar.isEmpty
                      ? Padding(
                          padding: EdgeInsets.symmetric(vertical: 12),
                          child: Text(tr('Belum ada pengingat. Tambahkan tagihan dulu, lalu buka layar ini lagi.')),
                        )
                      : Column(
                          children: [
                            for (final p in daftar) _barisPengingat(p),
                          ],
                        ),
                  loading: () => const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  error: (e, _) => Text(tr('Gagal membaca jadwal: {p1}', {'p1': e.toString()})),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        _panduan(),
        const SizedBox(height: 12),
        _diagnostik(),
        const SizedBox(height: 12),
        // FR-147: pintu masuk ke Pusat Notifikasi (riwayat, tandai dibaca,
        // tandai selesai, tunda). Ditaruh di dasar daftar supaya tata letak
        // layar lama tidak bergeser (uji lama & tangkapan layar tetap sama).
        _pintuPusatNotifikasi(),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _statusIzin() {
    final izin = _izin;
    final siap = izin?.notifikasiDiizinkan ?? false;
    final alarm = izin?.alarmTepatDiizinkan ?? false;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                PhosphorDuotoneIcon(siap ? PhosphorIconsDuotone.bellRinging : PhosphorIconsDuotone.bellSlash,
                    color: siap ? Theme.of(context).colorScheme.primary : Colors.orange),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(tr('Status izin pengingat'),
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _barisCek('Izin notifikasi', siap),
            _barisCek('Izin alarm tepat (waktu presisi)', alarm),
            // PB-10: jujur kalau layanan pengingat belum berhasil disiapkan.
            _barisCek('Layanan pengingat siap', _penjadwalSiap),
            if (izin != null)
              for (final c in izin.catatan) ...[
                const SizedBox(height: 6),
                Text(c, style: Theme.of(context).textTheme.bodySmall),
              ],
          ],
        ),
      ),
    );
  }

  String _jam(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  Widget _barisCek(String label, bool ok) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: [
            PhosphorDuotoneIcon(ok ? PhosphorIconsDuotone.checkCircle : PhosphorIconsDuotone.warningCircle,
                size: 18, color: ok ? Colors.green : Colors.orange),
            const SizedBox(width: 8),
            Expanded(child: Text(label)),
            Text(ok ? 'Aktif' : 'Belum', style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      );

  /// FR-147: pintu masuk ke Pusat Notifikasi (riwayat, tandai dibaca/selesai,
  /// tunda). Diletakkan di dasar daftar agar tidak menggeser tata letak lama.
  Widget _pintuPusatNotifikasi() => Card(
        child: ListTile(
          key: const Key('buka_pusat_notifikasi'),
          leading: const PhosphorDuotoneIcon(PhosphorIconsDuotone.bellSimple),
          title: Text(tr('Pusat notifikasi')),
          subtitle: Text(
              tr('Riwayat pengingat: tandai dibaca, tandai selesai, atau tunda.')),
          trailing: const PhosphorDuotoneIcon(PhosphorIconsDuotone.caretRight),
          onTap: () => context.push('/notifikasi'),
        ),
      );

  Widget _aksiCepat() => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          FilledButton.icon(
            onPressed: () async {
              final ok = await ref.read(layananNotifikasiProvider).mintaIzinNotifikasi();
              await _pesan(ok ? 'Izin notifikasi diberikan.' : 'Izin notifikasi belum diberikan.');
              await _muatStatus();
            },
            icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.bell),
            label: Text(tr('Minta izin notifikasi')),
          ),
          OutlinedButton.icon(
            onPressed: () async {
              final ok = await ref.read(layananNotifikasiProvider).mintaIzinAlarmTepat();
              await _pesan(ok
                  ? 'Izin alarm tepat aktif: waktu notifikasi presisi.'
                  : 'Izin alarm tepat belum aktif. Notifikasi tetap jalan, waktu bisa bergeser.');
              await _muatStatus();
            },
            icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.alarm),
            label: Text(tr('Izin alarm tepat')),
          ),
          OutlinedButton.icon(
            onPressed: () async {
              await ref.read(layananNotifikasiProvider)
                  .tampilkanUji(tunda: const Duration(seconds: 10));
              await _pesan('Notifikasi uji dijadwalkan 10 detik lagi. Kunci HP untuk mengujinya.');
            },
            icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.flask),
            label: Text(tr('Uji notifikasi (10 detik)')),
          ),
          OutlinedButton.icon(
            onPressed: () async {
              final hasil = await ref.read(penyinkronPengingatProvider).sinkron();
              await _pesan('Jadwal disegarkan: ${hasil.jumlahTerjadwal} pengingat '
                  '(${hasil.jumlahTerlambat} terlambat).'
                  '${hasil.galat != null ? ' Gagal: ${hasil.galat}' : ''}');
              await _muatStatus();
            },
            icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.arrowsClockwise),
            label: Text(tr('Segarkan jadwal')),
          ),
        ],
      );

  Widget _barisPengingat(Pengingat p) {
    final warna = p.terlambat
        ? Theme.of(context).colorScheme.error
        : Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: PhosphorDuotoneIcon(
              p.kanal == KanalNotifikasi.ringkasan ? PhosphorIconsDuotone.fileText : PhosphorIconsDuotone.alarm,
              size: 16,
              color: warna,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p.judul, maxLines: 1, overflow: TextOverflow.ellipsis),
                Text(
                  '${fmtTanggalPendek(p.waktu)} · '
                  '${p.waktu.hour.toString().padLeft(2, '0')}:${p.waktu.minute.toString().padLeft(2, '0')}'
                  ' · ${p.kanal.nama}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _panduan() => FutureBuilder(
        future: _perangkat,
        builder: (context, snap) {
          final info = snap.data;
          final panduan = panduanUntuk(info?.merek, info?.model);
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tr('Agar pengingat tidak dimatikan sistem'),
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  const SizedBox(height: 4),
                  Text(
                    tr('Panduan untuk: {p1}{p2}', {'p1': panduan.nama.toString(), 'p2': (info != null ? ' · ${info.merek} ${info.model} (${info.android})' : '').toString()}),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 8),
                  for (final (i, l) in panduan.langkah.indexed)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(width: 22, child: Text('${i + 1}.')),
                          Expanded(child: Text(l)),
                        ],
                      ),
                    ),
                  const SizedBox(height: 8),
                  Text(
                    tr('Catatan jujur: beberapa merek tetap membatasi aplikasi latar. Karena itu jadwal pengingat juga disegarkan saat aplikasi dibuka.'),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          );
        },
      );

  Widget _diagnostik() => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tr('Diagnostik'),
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              const SizedBox(height: 6),
              Text(tr('Pengingat tertunda di sistem: {p1}', {'p1': _tertunda.length.toString()})),
              Text(tr('Aplikasi memantau {p1} jadwal Android.', {'p1': _tertunda.length.toString()})),
              // PB-12: Android tidak memberi waktu pasti untuk jadwal tertunda —
              // jangan menampilkan waktu yang tidak benar-benar diketahui.
              if (_tertunda.any((t) => t.waktu == null))
                Text(
                  tr('Catatan: sistem Android tidak menyediakan waktu pasti untuk jadwal tertunda; angka di atas adalah jumlah yang benar-benar terpasang.'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              // PB-09: hasil sinkronisasi terakhir, termasuk kegagalan.
              if (_hasilPasang != null) ...[
                const SizedBox(height: 6),
                Text(tr('Sinkron terakhir {p1} — {p2}', {'p1': (_jam(_hasilPasang!.waktu)).toString(), 'p2': (_hasilPasang!.ringkas).toString()})),
                if (!_hasilPasang!.lengkap)
                  Text(
                    tr('Jadwal yang gagal: {p1}. Coba tekan "Segarkan jadwal" sekali lagi.', {'p1': (_hasilPasang!.idGagal.join(', ')).toString()}),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
              ],
              const SizedBox(height: 8),
              Text(tr('Jejak terakhir:'), style: TextStyle(fontWeight: FontWeight.w600)),
              if (_jejak.isEmpty) Text(tr('- belum ada jejak -')),
              for (final j in _jejak)
                Text('• $j', style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      );
}
