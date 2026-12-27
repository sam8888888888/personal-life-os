/// Regresi audit 27 Des 2026: baris tertahan tidak boleh hilang, dan ganti
/// akun harus mereset status sinkron.
library;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_life_os/core/akun/klien_akun.dart';
import 'package:personal_life_os/core/platform/brankas_rahasia.dart';
import 'package:personal_life_os/core/sinkron/enkripsi_sinkron.dart';
import 'package:personal_life_os/core/sinkron/sinkron_semua.dart';
import 'package:personal_life_os/data/database/database.dart';
import 'package:personal_life_os/data/repository/akun_repository.dart';
import 'package:personal_life_os/data/repository/pengaturan_repository.dart';

import 'bantuan/gudang_memori.dart';

/// Server sinkron tiruan (perilaku sama dengan `/sinkron` server Papi).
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

  Map<String, dynamic>? catatanTabel(String tabel) {
    for (final c in catatan) {
      if (c['tabel'] == tabel) return c;
    }
    return null;
  }
}

void main() {
  late AppDatabase a;
  late AppDatabase b;
  late ServerSinkron server;
  late SinkronSemua sa;
  late SinkronSemua sb;
  late List<int> kunci;

  SinkronSemua mesin(AppDatabase db) => SinkronSemua(
        db: db,
        klien: KlienAkun(pengirim: server.kirim),
        pengaturan: PengaturanRepository(db),
      )..pakaiKunci(kunci);

  setUp(() async {
    a = AppDatabase.forTesting(NativeDatabase.memory());
    b = AppDatabase.forTesting(NativeDatabase.memory());
    server = ServerSinkron();
    kunci = kunciDataBaru();
    sa = mesin(a);
    sb = mesin(b);

    final id = await a.into(a.tagihan).insert(TagihanCompanion.insert(
          nama: 'Listrik PLN',
          jatuhTempo: DateTime(2026, 9, 25),
        ));
    await a.into(a.riwayatPembayaran).insert(RiwayatPembayaranCompanion.insert(
          tagihanId: id,
          periodeJatuhTempo: DateTime(2026, 9, 25),
          jumlahSen: 100,
          tanggalBayar: DateTime(2026, 9, 24),
        ));
    await sa.jalan(token: 't');
  });

  tearDown(() async {
    await a.close();
    await b.close();
  });

  Future<String?> kursor() =>
      PengaturanRepository(b).baca(SinkronSemua.kunciRevisi);

  test('anak yang revisinya lebih dulu daripada induk tetap terpasang', () async {
    final induk = server.catatan.firstWhere((c) => c['tabel'] == 'tagihan');
    induk['revisi'] = ++server.revisi;

    await sb.jalan(token: 't');

    final tagihan = await b.select(b.tagihan).getSingle();
    final riwayat = await b.select(b.riwayatPembayaran).getSingle();
    expect(riwayat.tagihanId, tagihan.id);
    expect(await kursor(), '${server.revisi}');
  });

  test('induk belum ada: kursor tidak maju, lalu anak masuk kemudian', () async {
    final induk = server.catatan.firstWhere((c) => c['tabel'] == 'tagihan');
    server.catatan.remove(induk);

    await sb.jalan(token: 't');
    expect(await b.select(b.riwayatPembayaran).get(), isEmpty);
    expect(await kursor(), '0');

    server.catatan.add(induk..['revisi'] = ++server.revisi);
    await sb.jalan(token: 't');
    expect(await b.select(b.riwayatPembayaran).get(), hasLength(1));
  });

  test('kunci salah: kursor tidak maju, kunci benar kemudian memulihkan', () async {
    sb.pakaiKunci(kunciDataBaru());
    await sb.jalan(token: 't');
    expect(await kursor(), '0');

    sb.pakaiKunci(kunci);
    await sb.jalan(token: 't');
    expect(await b.select(b.tagihan).get(), hasLength(1));
  });

  test('ganti akun mereset status sinkron; akun sama tidak', () async {
    final repo = AkunRepository(
      PengaturanRepository(a),
      rahasia: PenyimpanRahasia(PengaturanRepository(a), gudang: GudangMemori()),
    );
    AkunSesi sesi(String email) =>
        AkunSesi(token: 't', email: email, nama: 'Uji');

    await repo.simpanSesi(sesi('satu@contoh.id'));
    await repo.bersihkanSesi();
    await repo.simpanSesi(sesi('Satu@contoh.id'));
    expect(await sa.jumlahSidik(), greaterThan(0));

    await repo.bersihkanSesi();
    await repo.simpanSesi(sesi('dua@contoh.id'));
    expect(await sa.jumlahSidik(), 0);
    expect(await PengaturanRepository(a).baca(SinkronSemua.kunciRevisi), isNull);
  });
}
