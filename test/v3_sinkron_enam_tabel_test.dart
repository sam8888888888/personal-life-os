/// Uji penjaga — enam tabel yang SEBELUMNYA tidak ikut sinkron (v23, 27 Des 2026):
/// kategori (v1), log_puasa, log_quran, log_dzikir, refleksi_muhasabah,
/// riwayat_perawatan_aset.
///
/// Yang dibuktikan di sini (bukan diklaim):
/// 1. kategori BAWAAN (10, di-seed di tiap HP) tidak berlipat ganda setelah
///    sinkron — uid-nya tetap (`kat_bawaan_...`) sehingga dikenali sebagai
///    baris yang sama;
/// 2. kategori BUATAN pengguna pindah ke HP kedua;
/// 3. tagihan membawa kaitan kategorinya (kategori_id) dengan benar;
/// 4. catatan ibadah harian (puasa, tilawah, dzikir, muhasabah) pindah;
/// 5. riwayat perawatan aset pindah dan kaitannya ke aset tetap benar.
library;

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_life_os/core/akun/klien_akun.dart';
import 'package:personal_life_os/core/sinkron/sinkron_semua.dart';
import 'package:personal_life_os/data/database/database.dart';
import 'package:personal_life_os/data/repository/pengaturan_repository.dart';

/// Server sinkron tiruan — perilaku sama dengan `/sinkron` di server.
class ServerTiruanEnam {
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
}

void main() {
  late AppDatabase a;
  late AppDatabase b;
  late ServerTiruanEnam server;
  late SinkronSemua sa;
  late SinkronSemua sb;

  setUp(() {
    a = AppDatabase.forTesting(NativeDatabase.memory());
    b = AppDatabase.forTesting(NativeDatabase.memory());
    server = ServerTiruanEnam();
    sa = SinkronSemua(
      db: a,
      klien: KlienAkun(pengirim: server.kirim),
      pengaturan: PengaturanRepository(a),
    );
    sb = SinkronSemua(
      db: b,
      klien: KlienAkun(pengirim: server.kirim),
      pengaturan: PengaturanRepository(b),
    );
  });

  tearDown(() async {
    await a.close();
    await b.close();
  });

  test('kategori bawaan TIDAK berlipat ganda, kategori buatan pengguna pindah',
      () async {
    // Kedua HP sama-sama sudah punya 10 kategori bawaan.
    final bawaanA = await a.select(a.kategori).get();
    final bawaanB = await b.select(b.kategori).get();
    expect(bawaanA.length, 10, reason: 'HP A di-seed 10 kategori bawaan');
    expect(bawaanB.length, 10, reason: 'HP B juga');

    await sa.jalan(token: 'akun-uji');
    await sb.jalan(token: 'akun-uji');

    final setelahB = await b.select(b.kategori).get();
    expect(setelahB.length, 10,
        reason: 'kategori bawaan ber-uid tetap → tidak boleh jadi 20');

    // Kategori buatan pengguna.
    await a.into(a.kategori).insert(
          KategoriCompanion.insert(uid: const Value('kat_parkir'), nama: 'Parkir'),
        );
    await sa.jalan(token: 'akun-uji');
    await sb.jalan(token: 'akun-uji');

    final semuaB = await b.select(b.kategori).get();
    expect(semuaB.length, 11);
    final parkirB = await (b.select(b.kategori)
          ..where((t) => t.uid.equals('kat_parkir')))
        .getSingle();
    expect(parkirB.nama, 'Parkir');
  });

  test('tagihan dari HP A menempel ke kategori yang benar di HP B', () async {
    final katA = await a.into(a.kategori).insertReturning(
          KategoriCompanion.insert(uid: const Value('kat_parkir'), nama: 'Parkir'),
        );
    await a.into(a.tagihan).insert(
          TagihanCompanion.insert(
            nama: 'Parkir bulanan',
            jatuhTempo: DateTime(2026, 11, 1),
            kategoriId: Value(katA.id),
          ),
        );

    await sa.jalan(token: 'akun-uji');
    await sb.jalan(token: 'akun-uji');

    final tB = await (b.select(b.tagihan)
          ..where((t) => t.nama.equals('Parkir bulanan')))
        .getSingle();
    expect(tB.kategoriId, isNotNull,
        reason: 'kaitan kategori harus terpasang, bukan kosong');
    final kB = await (b.select(b.kategori)
          ..where((c) => c.id.equals(tB.kategoriId!)))
        .getSingle();
    expect(kB.uid, 'kat_parkir');
    expect(kB.nama, 'Parkir');
  });

  test('catatan ibadah harian (puasa, tilawah, dzikir, muhasabah) pindah',
      () async {
    await a.into(a.logPuasa).insert(LogPuasaCompanion.insert(
          uid: const Value('lp_1'),
          tanggal: DateTime(2026, 10, 1),
          jenis: 'ramadan',
        ));
    await a.into(a.logQuran).insert(LogQuranCompanion.insert(
          uid: const Value('lq_1'),
          tanggal: DateTime(2026, 10, 2),
          jenis: 'tilawah',
        ));
    await a.into(a.logDzikir).insert(LogDzikirCompanion.insert(
          uid: const Value('ld_1'),
          tanggal: DateTime(2026, 10, 3),
          jenis: 'pagi',
          nama: 'Subhanallah',
        ));
    await a.into(a.refleksiMuhasabah).insert(RefleksiMuhasabahCompanion.insert(
          uid: const Value('rm_1'),
          tanggal: DateTime(2026, 10, 4),
        ));

    await sa.jalan(token: 'akun-uji');
    await sb.jalan(token: 'akun-uji');

    expect((await b.select(b.logPuasa).get()).length, 1);
    expect((await b.select(b.logQuran).get()).length, 1);
    expect((await b.select(b.logDzikir).get()).length, 1);
    expect((await b.select(b.refleksiMuhasabah).get()).length, 1);

    final dzikirB = await (b.select(b.logDzikir)
          ..where((t) => t.uid.equals('ld_1')))
        .getSingle();
    expect(dzikirB.nama, 'Subhanallah');
  });

  test('riwayat perawatan aset pindah dengan kaitan aset yang benar',
      () async {
    final asetA = await a.into(a.aset).insertReturning(
          AsetCompanion.insert(
            uid: const Value('ast_uid_1'),
            idAset: 'ast_1',
            nama: 'Motor',
          ),
        );
    await a.into(a.riwayatPerawatanAset).insert(
          RiwayatPerawatanAsetCompanion.insert(
            uid: const Value('rwt_1'),
            asetId: asetA.id,
            uraian: 'Ganti oli',
            tanggal: DateTime(2026, 10, 5),
          ),
        );

    await sa.jalan(token: 'akun-uji');
    await sb.jalan(token: 'akun-uji');

    final rwtB = await (b.select(b.riwayatPerawatanAset)
          ..where((t) => t.uid.equals('rwt_1')))
        .getSingle();
    expect(rwtB.uraian, 'Ganti oli');

    final asetB = await (b.select(b.aset)
          ..where((t) => t.uid.equals('ast_uid_1')))
        .getSingle();
    expect(rwtB.asetId, asetB.id,
        reason: 'kaitan aset_id harus menunjuk aset yang sama di HP B');
  });
}
