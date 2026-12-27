/// D5 — aplikasi tidak boleh percaya buta pada server.
///
/// Tiga hal dibuktikan di sini:
/// 1. **Sandi terikat barisnya (AAD).** Sandi milik baris A yang dipindahkan
///    server ke baris B harus DITOLAK — dulu tetap terbuka dan menimpa data.
/// 2. **Baris polos ditolak saat perangkat punya kunci data.** Dulu baris tanpa
///    penanda `terenkripsi` tetap dipakai ("mode peringatan"), jadi server bisa
///    menyuntik nilai palsu tanpa terdeteksi.
/// 3. **Perintah hapus wajib terbukti.** `dihapus: true` tanpa tombstone
///    tersandi diabaikan; penghapusan sungguhan dari HP lain tetap diterapkan.
library;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_life_os/core/akun/klien_akun.dart';
import 'package:personal_life_os/core/sinkron/enkripsi_sinkron.dart';
import 'package:personal_life_os/core/sinkron/sinkron_semua.dart';
import 'package:personal_life_os/data/database/database.dart';
import 'package:personal_life_os/data/repository/pengaturan_repository.dart';

/// Server sinkron tiruan (perilaku sama dengan `/sinkron`).
class ServerSinkron {
  final List<Map<String, dynamic>> catatan = <Map<String, dynamic>>[];
  int revisi = 0;

  Future<Map<String, dynamic>> kirim(
    String metode,
    String jalur, {
    Map<String, dynamic>? isi,
    String? token,
  }) async {
    if (jalur != '/sinkron') return <String, dynamic>{'ok': true};
    final data = isi ?? const <String, dynamic>{};
    var diterima = 0;
    for (final p in (data['perubahan'] as List?) ?? const []) {
      final m = (p as Map).cast<String, dynamic>();
      final lama = catatan.firstWhere(
        (c) => c['tabel'] == m['tabel'] && c['id_lokal'] == m['id_lokal'],
        orElse: () => <String, dynamic>{},
      );
      if (lama.isNotEmpty) catatan.remove(lama);
      revisi++;
      catatan.add(<String, dynamic>{
        'tabel': m['tabel'],
        'id_lokal': m['id_lokal'],
        'revisi': revisi,
        'waktu_klien': m['waktu_klien'],
        'dihapus': m['dihapus'],
        'isi': m['isi'],
      });
      diterima++;
    }
    final sejak = (data['sejak'] as num?)?.toInt() ?? 0;
    final tarik = catatan.where((c) => (c['revisi'] as int) > sejak).toList()
      ..sort((x, y) => (x['revisi'] as int).compareTo(y['revisi'] as int));
    return <String, dynamic>{
      'diterima': diterima,
      'revisi': revisi,
      'konflik': 0,
      'perubahan': tarik,
    };
  }

  Map<String, dynamic> catatanUntuk(String tabel, String uid) =>
      catatan.firstWhere((c) => c['tabel'] == tabel && c['id_lokal'] == uid);
}

void main() {
  late AppDatabase a;
  late AppDatabase b;
  late ServerSinkron server;
  late SinkronSemua sa;
  late SinkronSemua sb;
  late List<int> kunci;

  setUp(() {
    a = AppDatabase.forTesting(NativeDatabase.memory());
    b = AppDatabase.forTesting(NativeDatabase.memory());
    server = ServerSinkron();
    kunci = kunciDataBaru();
    sa = SinkronSemua(
      db: a,
      klien: KlienAkun(pengirim: server.kirim),
      pengaturan: PengaturanRepository(a),
    )..pakaiKunci(kunci);
    sb = SinkronSemua(
      db: b,
      klien: KlienAkun(pengirim: server.kirim),
      pengaturan: PengaturanRepository(b),
    )..pakaiKunci(kunci);
  });

  tearDown(() async {
    await a.close();
    await b.close();
  });

  test('sandi baris A yang dipindah server ke baris B DITOLAK (AAD)', () async {
    await a.into(a.tagihan).insert(TagihanCompanion.insert(
        nama: 'Listrik', jatuhTempo: DateTime(2026, 12, 1)));
    await a.into(a.tagihan).insert(TagihanCompanion.insert(
        nama: 'Air', jatuhTempo: DateTime(2026, 12, 2)));
    await sa.jalan(token: 't');
    await sb.jalan(token: 't');

    final barisB = await b.select(b.tagihan).get();
    final uidAir = barisB.firstWhere((r) => r.nama == 'Air').uid!;
    final uidListrik = barisB.firstWhere((r) => r.nama == 'Listrik').uid!;

    // Server nakal: sandi milik 'Listrik' dipasang ke baris 'Air'.
    final air = server.catatanUntuk('tagihan', uidAir);
    final listrik = server.catatanUntuk('tagihan', uidListrik);
    air['isi'] = listrik['isi'];
    server.revisi++;
    air['revisi'] = server.revisi;

    await sb.jalan(token: 't');

    final airSesudah = (await b.select(b.tagihan).get())
        .firstWhere((r) => r.uid == uidAir);
    expect(airSesudah.nama, 'Air',
        reason: 'sandi baris lain tidak boleh bisa dibuka untuk baris ini');
  });

  test('baris polos dari server DITOLAK saat perangkat punya kunci data',
      () async {
    await a.into(a.tagihan).insert(TagihanCompanion.insert(
        nama: 'Listrik', jatuhTempo: DateTime(2026, 12, 1)));
    await sa.jalan(token: 't');
    await sb.jalan(token: 't');

    // Server menyuntik baris POLOS (tanpa penanda terenkripsi).
    final uidPalsu = 'a' * 32;
    server.revisi++;
    server.catatan.add(<String, dynamic>{
      'tabel': 'tagihan',
      'id_lokal': uidPalsu,
      'revisi': server.revisi,
      'waktu_klien': DateTime.now().toUtc().toIso8601String(),
      'dihapus': false,
      'isi': <String, Object?>{
        'nama': 'TAGIHAN PALSU',
        'jatuh_tempo': '2026-12-31T00:00:00.000',
      },
    });

    await sb.jalan(token: 't');

    final nama = (await b.select(b.tagihan).get()).map((r) => r.nama).toList();
    expect(nama.contains('TAGIHAN PALSU'), isFalse,
        reason: 'baris tanpa sandian tidak boleh diterapkan saat kunci data ada');
  });

  test('perintah hapus palsu ditolak; hapus sungguhan dari HP lain tetap jalan',
      () async {
    await a.into(a.tagihan).insert(TagihanCompanion.insert(
        nama: 'Listrik', jatuhTempo: DateTime(2026, 12, 1)));
    await sa.jalan(token: 't');
    await sb.jalan(token: 't');
    final uid = (await b.select(b.tagihan).get()).single.uid!;

    // Server mengirim perintah hapus TANPA tombstone tersandi.
    final lama = server.catatanUntuk('tagihan', uid);
    server.catatan.remove(lama);
    server.revisi++;
    server.catatan.add(<String, dynamic>{
      'tabel': 'tagihan',
      'id_lokal': uid,
      'revisi': server.revisi,
      'waktu_klien': DateTime.now().toUtc().toIso8601String(),
      'dihapus': true,
      'isi': <String, Object?>{},
    });
    await sb.jalan(token: 't');
    expect((await b.select(b.tagihan).get()).length, 1,
        reason: 'hapus tanpa bukti tersandi harus diabaikan');

    // Hapus sungguhan: HP A menghapus barisnya → tombstone tersandi terkirim.
    await (a.delete(a.tagihan)..where((t) => t.nama.equals('Listrik'))).go();
    await sa.jalan(token: 't');
    await sb.jalan(token: 't');
    expect(await b.select(b.tagihan).get(), isEmpty,
        reason: 'penghapusan sungguhan dari HP lain harus tetap diterapkan');
  });
}
