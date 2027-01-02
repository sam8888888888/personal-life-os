/// FR-40 — Layar "Pola bayar & pengingat pintar".
///
/// Menampilkan apa yang aplikasi pelajari dari riwayat pembayaran (hari khas,
/// kebiasaan maju/telat, keyakinan) dan USUL penyesuaian pengingat. Aplikasi
/// tidak pernah mengubah jadwal pengingat diam-diam: usul harus ditekan dulu.
/// Saklar di atas hanya menambah SATU pengingat pada hari kebiasaan (FR-17).
library;

import 'package:drift/drift.dart' hide Column;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/laporan/pola_bayar.dart';
import '../../core/providers/app_providers.dart';
import '../../core/notifikasi/penyinkron_pengingat.dart';
import '../../core/utils/tanggal_utils.dart';
import '../../data/database/database.dart';
import '../../data/repository/pengaturan_repository.dart';
import '../../data/repository/tagihan_repository.dart';
import '../../core/utils/waktu.dart';
import '../../core/utils/bahasa.dart';

/// "H-7, H-3, H-1, H" — 0 ditulis "H" (hari jatuh tempo).
String teksLeadRingkas(List<int> lead) {
  if (lead.isEmpty) return 'belum ada';
  return lead.map((h) => h == 0 ? 'H' : 'H-$h').join(', ');
}

/// Pola bayar + usulan pengingat — lewat provider (P3-6).
typedef HasilPolaBayar = ({
  List<PolaBayar> pola,
  List<UsulPengingat> usul,
  bool saklar,
});

final polaBayarProvider = FutureProvider.autoDispose
    .family<HasilPolaBayar, AppDatabase>((ref, db) async {
  final repo = TagihanRepository(db);
  final pengaturan = PengaturanRepository(db);
  final riwayat = await repo.riwayatDenganId();
  final tagihan = await repo.ambilSemua();
  final saklar = await pengaturan.bacaSaklar(kunciPengingatPintar);

  final pola = hitungPolaBayar([
    for (final r in riwayat)
      CatatanBayar(
        tagihanId: r.tagihanId,
        namaTagihan: r.nama,
        tanggalBayar: r.tanggalBayar,
        jatuhTempoPeriode: r.periode,
      ),
  ]);
  final lead = <int, List<int>>{
    for (final t in tagihan) t.id: teksKeLead(t.pengingatLeadHari),
  };
  return (
    pola: pola,
    usul: usulPengingat(pola: pola, leadSekarang: lead),
    saklar: saklar,
  );
});

class PolaBayarScreen extends ConsumerStatefulWidget {
  const PolaBayarScreen({super.key, this.db});

  /// Boleh disuntik saat diuji; bawaan dari provider aplikasi.
  final AppDatabase? db;

  @override
  ConsumerState<PolaBayarScreen> createState() => _PolaBayarScreenState();
}

class _PolaBayarScreenState extends ConsumerState<PolaBayarScreen> {
  AppDatabase get _db => widget.db ?? ref.read(databaseProvider);
  late final TagihanRepository _repo = TagihanRepository(_db);
  late final PengaturanRepository _pengaturan = PengaturanRepository(_db);

  Future<void> _ubahSaklar(bool nilai) async {
    await _pengaturan.simpan(kunciPengingatPintar, nilai ? 'true' : 'false');
    if (!mounted) return;
    ref.invalidate(polaBayarProvider);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(nilai
          ? 'Pengingat akan menyesuaikan pola pembayaran.'
          : 'Pengingat kembali memakai jadwal biasa.'),
    ));
  }

  Future<void> _terapkan(UsulPengingat u) async {
    await _repo.ubah(
      TagihanCompanion(
        pengingatLeadHari: Value(leadKeTeks(u.leadUsul)),
        diubahPada: Value(waktuSekarang()),
      ),
      id: u.tagihanId,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(
          tr('Pengingat {p1}: {p2}', {'p1': u.namaTagihan.toString(), 'p2': (teksLeadRingkas(u.leadUsul)).toString()})),
    ));
    ref.invalidate(polaBayarProvider);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(tr('Pola bayar yang terbaca'))),
        body: _badan(context),
      );

  Widget _badan(BuildContext context) {
    final async = ref.watch(polaBayarProvider(_db));
    if (async.hasError) {
      return const Center(child: Text('Tidak bisa memuat pola bayar saat ini.'));
    }
    if (!async.hasValue) {
      return const Center(child: CircularProgressIndicator());
    }
    final pola = async.requireValue.pola;
    final usul = async.requireValue.usul;
    final saklar = async.requireValue.saklar;
    final tema = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: SwitchListTile(
            key: const Key('saklar_pengingat_pintar'),
            value: saklar,
            onChanged: _ubahSaklar,
            title: Text(tr('Pengingat menyesuaikan pola')),
            subtitle: Text(
                tr('Bila menyala, satu pengingat tambahan dipasang pada hari yang biasanya dipakai membayar.')),
          ),
        ),
        const SizedBox(height: 12),
        Text(tr('Pola bayar yang terbaca'), style: tema.textTheme.titleMedium),
        const SizedBox(height: 4),
        Text(
          tr('Dibaca dari riwayat pembayaran di perangkat ini. Aplikasi tidak mengubah jadwal pengingat tanpa sepengetahuan Anda — usul di bawah hanya berlaku bila ditekan "Terapkan".'),
          style: tema.textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        if (pola.isEmpty)
          Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(tr('Belum ada riwayat pembayaran. Pola mulai terbaca setelah 3 kali pembayaran.')),
            ),
          )
        else
          for (final p in pola) _kartuPola(p, tema),
        if (usul.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(tr('Usul penyesuaian pengingat'), style: tema.textTheme.titleMedium),
          const SizedBox(height: 8),
          for (final u in usul) _kartuUsul(u, tema),
        ],
      ],
    );
  }

  Widget _kartuPola(PolaBayar p, ThemeData tema) {
    return Card(
      key: Key('pola_${p.tagihanId}'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(p.namaTagihan,
                      style: tema.textTheme.titleSmall),
                ),
                Chip(
                  label: Text(p.cukupBukti
                      ? 'pola kuat · ${p.keyakinan}%'
                      : 'perlu lebih banyak bukti · ${p.keyakinan}%'),
                  labelStyle: tema.textTheme.labelSmall,
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(p.ringkasan),
            const SizedBox(height: 8),
            LinearProgressIndicator(value: p.keyakinan / 100),
          ],
        ),
      ),
    );
  }

  Widget _kartuUsul(UsulPengingat u, ThemeData tema) {
    if (!u.berbeda) return const SizedBox.shrink();
    return Card(
      key: Key('usul_${u.tagihanId}'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(u.namaTagihan, style: tema.textTheme.titleSmall),
            const SizedBox(height: 6),
            Text(tr('Pengingat sekarang: {p1}', {'p1': (teksLeadRingkas(u.leadSekarang)).toString()})),
            Text(tr('Usul: {p1}', {'p1': (teksLeadRingkas(u.leadUsul)).toString()}),
                style: tema.textTheme.bodyLarge),
            const SizedBox(height: 6),
            Text(u.alasan, style: tema.textTheme.bodySmall),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                key: Key('terapkan_usul_${u.tagihanId}'),
                onPressed: () => _terapkan(u),
                child: Text(tr('Terapkan')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
