/// Uji penjaga — kaitan yang menyimpan **UID** (mis. `setoran_dana.dana_uid`).
///
/// Kejadian nyata 12 Okt 2026 (HP Papi): tombol "Sinkron sekarang" gagal dengan
/// `SQLiteException(1299) NOT NULL constraint failed: setoran_dana.dana_uid`.
/// Sebabnya: mesin sinkron memetakan kaitan `*_uid` seperti id angka
/// (`int.tryParse('dsp_…')` selalu gagal → `_uidDariId` mengembalikan null),
/// jadi yang terkirim `null`, lalu null itu ditulis ke kolom WAJIB.
///
/// Yang dibuktikan di sini (bukan diklaim):
/// 1. kaitan `*_uid` pindah UTUH dari HP A ke HP B — bukan null, bukan angka;
/// 2. kiriman berisi `null` ke kolom WAJIB tidak lagi menggagalkan sinkron —
///    nilai lama di baris yang sudah ada dipertahankan;
/// 3. baris BARU tanpa kolom wajib ditahan (tidak ditulis separuh, tidak
///    melempar galat) dan tetap bisa masuk saat kirimannya sudah benar.
library;

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_life_os/core/akun/klien_akun.dart';
import 'package:personal_life_os/core/sinkron/sinkron_semua.dart';
import 'package:personal_life_os/data/database/database.dart';
import 'package:personal_life_os/data/repository/pengaturan_repository.dart';

/// Server sinkron tiruan — perilaku sama dengan `/sinkron` di server.
class ServerTiruanKaitan {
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
    final tarik = catatan
        .where((c) => (c['revisi'] as int) > sejak)
        .toList()
      ..sort((x, y) => (x['revisi'] as int).compareTo(y['revisi'] as int));
    return <String, dynamic>{
      'diterima': diterima,
      'revisi': revisi,
      'konflik': 0,
      'perubahan': tarik,
    };
  }
}

/// Menaruh satu baris "rusak" di server: kaitan wajib bernilai null — persis
/// bentuk data yang dulu membuat sinkron Papi gagal.
void taruhRusak(
  ServerTiruanKaitan server, {
  required String idLokal,
  required Object? danaUid,
  required int revisi,
  int jumlahSen = 150036800,
  int ubah = 1791329077,
}) {
  server.catatan.add(<String, dynamic>{
    'tabel': 'setoran_dana',
    'id_lokal': idLokal,
    'revisi': revisi,
    'waktu_klien': DateTime.utc(2026, 10, 12).toIso8601String(),
    'dihapus': false,
    'isi': <String, Object?>{
      'dana_uid': danaUid,
      'jumlah_sen': jumlahSen,
      'tanggal': 1791329069,
      'catatan': '',
      'diubah_pada': ubah,
    },
  });
  if (revisi > server.revisi) server.revisi = revisi;
}

void main() {
  late AppDatabase a;
  late AppDatabase b;
  late ServerTiruanKaitan server;
  late SinkronSemua sa;
  late SinkronSemua sb;

  setUp(() {
    a = AppDatabase.forTesting(NativeDatabase.memory());
    b = AppDatabase.forTesting(NativeDatabase.memory());
    server = ServerTiruanKaitan();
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

  test('kaitan uid (dana_uid) pindah utuh ke HP kedua, bukan null', () async {
    // HP B sudah punya baris sendiri supaya id angka kedua HP pasti berbeda.
    await b.into(b.danaPersiapan).insert(
          DanaPersiapanCompanion.insert(
            uid: const Value('dsp_lokal_b'),
            nama: 'Dana di HP B',
          ),
        );
    await sb.jalan(token: 'akun-uji');

    await a.into(a.danaPersiapan).insert(
          DanaPersiapanCompanion.insert(
            uid: const Value('dsp_uji01'),
            nama: 'Dana Darurat',
            targetSen: const Value(10000000),
          ),
        );
    await a.into(a.setoranDana).insert(
          SetoranDanaCompanion.insert(
            uid: const Value('stn_uji01'),
            danaUid: 'dsp_uji01',
            jumlahSen: 150036800,
            tanggal: DateTime(2026, 10, 12),
            catatan: const Value(''),
          ),
        );

    await sa.jalan(token: 'akun-uji');
    await sb.jalan(token: 'akun-uji');

    final danaB = await (b.select(b.danaPersiapan)
          ..where((t) => t.uid.equals('dsp_uji01')))
        .getSingle();
    final setoranB = await (b.select(b.setoranDana)
          ..where((t) => t.uid.equals('stn_uji01')))
        .getSingle();

    expect(danaB.nama, 'Dana Darurat');
    expect(
      setoranB.danaUid,
      'dsp_uji01',
      reason: 'kaitan uid harus utuh — dulu menjadi null dan memicu 1299',
    );
    expect(setoranB.jumlahSen, 150036800);
  });

  test('kiriman null ke kolom WAJIB tidak menggagalkan sinkron', () async {
    await a.into(a.danaPersiapan).insert(
          DanaPersiapanCompanion.insert(
            uid: const Value('dsp_uji02'),
            nama: 'Dana Kedua',
          ),
        );
    await a.into(a.setoranDana).insert(
          SetoranDanaCompanion.insert(
            uid: const Value('stn_uji02'),
            danaUid: 'dsp_uji02',
            jumlahSen: 1000,
            tanggal: DateTime(2026, 10, 12),
            catatan: const Value(''),
          ),
        );

    // Sinkron pertama: baris lokal naik ke server (sidiknya dicatat mesin,
    // jadi pada sinkron berikutnya baris ini TIDAK dikirim ulang).
    await sa.jalan(token: 'akun-uji');

    // Server lalu mengirim versi RUSAK sebagai revisi TERBARU (kaitan wajib null).
    // Catatan barisnya dicari berdasar tabel+uid, bukan urutan daftar.
    final Map<String, dynamic> rusak = server.catatan.firstWhere(
      (c) => c['tabel'] == 'setoran_dana' && c['id_lokal'] == 'stn_uji02',
    );
    (rusak['isi'] as Map<String, Object?>)['dana_uid'] = null;
    (rusak['isi'] as Map<String, Object?>)['jumlah_sen'] = 150036800;
    rusak['revisi'] = server.revisi + 1;
    server.revisi = server.revisi + 1;

    // Inti uji: dulu baris ini MELEMPAR SQLiteException 1299.
    final hasil = await sa.jalan(token: 'akun-uji');
    expect(hasil.diterapkan, greaterThan(0));

    final baris = await (a.select(a.setoranDana)
          ..where((t) => t.uid.equals('stn_uji02')))
        .getSingle();
    expect(
      baris.danaUid,
      'dsp_uji02',
      reason: 'nilai lama dipertahankan, tidak boleh jadi null',
    );
    expect(baris.jumlahSen, 150036800, reason: 'kolom lain tetap ikut masuk');
  });

  test('baris baru tanpa kolom wajib ditahan, lalu masuk saat kiriman benar',
      () async {
    taruhRusak(server, idLokal: 'stn_uji03', danaUid: null, revisi: 1);

    await sa.jalan(token: 'akun-uji');
    final belumAda = await (a.select(a.setoranDana)
          ..where((t) => t.uid.equals('stn_uji03')))
        .getSingleOrNull();
    expect(
      belumAda,
      isNull,
      reason: 'baris tanpa kaitan wajib tidak boleh ditulis separuh',
    );

    // Server memperbaiki datanya (kaitan uid diisi benar) → baris masuk.
    final kiriman = server.catatan.first;
    (kiriman['isi'] as Map<String, Object?>)['dana_uid'] = 'dsp_uji03';
    kiriman['revisi'] = 2;
    server.revisi = 2;

    await sa.jalan(token: 'akun-uji');
    final masuk = await (a.select(a.setoranDana)
          ..where((t) => t.uid.equals('stn_uji03')))
        .getSingleOrNull();
    expect(masuk, isNotNull);
    expect(masuk!.danaUid, 'dsp_uji03');
  });

  test('kaitan angka (tagihan_id) tetap dipetakan ke id lokal HP penerima',
      () async {
    // Aturan lama TIDAK boleh rusak oleh perbaikan kaitan uid.
    await b.into(b.tagihan).insert(
          TagihanCompanion.insert(nama: 'Air', jatuhTempo: DateTime(2026, 9, 20)),
        );
    await sb.jalan(token: 'akun-uji');

    final idTagihanA = await a.into(a.tagihan).insert(
          TagihanCompanion.insert(
            nama: 'Listrik',
            jatuhTempo: DateTime(2026, 9, 25),
          ),
        );
    await a.into(a.riwayatPembayaran).insert(
          RiwayatPembayaranCompanion.insert(
            tagihanId: idTagihanA,
            periodeJatuhTempo: DateTime(2026, 9, 25),
            jumlahSen: 5000,
            tanggalBayar: DateTime(2026, 9, 21),
          ),
        );

    await sa.jalan(token: 'akun-uji');
    await sb.jalan(token: 'akun-uji');

    final tagihanB = await (b.select(b.tagihan)
          ..where((t) => t.nama.equals('Listrik')))
        .getSingle();
    final bayarB = await b.select(b.riwayatPembayaran).getSingle();
    expect(bayarB.tagihanId, tagihanB.id,
        reason: 'kaitan angka dipetakan ke id lokal, bukan id HP A');
    expect(tagihanB.id, isNot(idTagihanA));
  });
}
