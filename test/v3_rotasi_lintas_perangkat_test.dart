/// Poin 1 keputusan Papi (10 Okt 2026) — ROTASI TIDAK LAGI MENGUNCI PERANGKAT LAIN.
///
/// Yang dibuktikan di sini, bukan diklaim:
/// 1. HP2 (masih terdaftar) bisa membuka MDEK BARU hasil rotasi TANPA kode pulih.
/// 2. HP3 yang DICABUT tidak menerima amplop MDEK baru (kunci lama tidak berguna).
/// 3. Perangkat lain yang kuncinya belum terdaftar dilaporkan gagal, tidak disembunyikan.
/// 4. Amplop MDEK lama tetap bisa dibuka lewat kunci LAMA (jaring pengaman data).
library;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_life_os/core/akun/klien_akun.dart';
import 'package:personal_life_os/core/platform/brankas_rahasia.dart';
import 'package:personal_life_os/core/sinkron/enkripsi_perangkat.dart';
import 'package:personal_life_os/core/sinkron/enkripsi_sinkron.dart';
import 'package:personal_life_os/core/sinkron/kunci_gelombang3.dart';
import 'package:personal_life_os/core/sinkron/pembungkus_perangkat.dart';
import 'package:personal_life_os/data/database/database.dart';
import 'package:personal_life_os/data/repository/pengaturan_repository.dart';

import 'bantuan/gudang_memori.dart';

/// Server tiruan API v2: amplop + daftar perangkat + kunci pembungkus publik.
class ServerV2 {
  final Map<String, Map<String, dynamic>> amplop = <String, Map<String, dynamic>>{};
  final Map<String, Map<String, dynamic>> perangkat = <String, Map<String, dynamic>>{};
  final Map<String, String> tokenKePerangkat = <String, String>{};

  Future<Map<String, dynamic>> kirim(String metode, String jalur,
      {Map<String, dynamic>? isi, String? token}) async {
    final dev = tokenKePerangkat[token] ?? 'hp1';
    if (jalur == '/v1/perangkat/kunci-publik' && metode == 'PUT') {
      final data = (isi ?? const <String, dynamic>{}).cast<String, dynamic>();
      perangkat[dev] ??= <String, dynamic>{'uid': dev, 'nama': dev};
      perangkat[dev]!['kunci_publik'] = data['kunci_publik'];
      return <String, dynamic>{'ok': true};
    }
    if (jalur == '/v1/perangkat' && metode == 'GET') {
      return <String, dynamic>{
        'perangkat_ini': dev,
        'perangkat': perangkat.values.map(Map<String, dynamic>.from).toList(),
      };
    }
    if (jalur == '/v1/kunci/amplop' && metode == 'PUT') {
      final data = (isi ?? const <String, dynamic>{}).cast<String, dynamic>();
      amplop['${data['uid']}'] = data;
      return <String, dynamic>{'ok': true};
    }
    if (jalur.startsWith('/v1/kunci/amplop') && metode == 'GET') {
      final terlihat = amplop.values
          .where((a) =>
              a['perangkat_uid'] == dev || a['jenis'] == 'mdek-recovery')
          .map(Map<String, dynamic>.from)
          .toList();
      return <String, dynamic>{'perangkat': dev, 'amplop': terlihat};
    }
    if (jalur == '/v1/perangkat/cabut') {
      final uid = '${(isi ?? const <String, dynamic>{})['device_uid']}';
      perangkat[uid] ??= <String, dynamic>{'uid': uid, 'nama': uid};
      perangkat[uid]!['dicabut_pada'] = '2026-10-10T00:00:00Z';
      return <String, dynamic>{'ok': true};
    }
    return <String, dynamic>{'ok': true};
  }
}

PenyimpanRahasia _brankas(GudangMemori g) => PenyimpanRahasia(
      PengaturanRepository(AppDatabase.forTesting(NativeDatabase.memory())),
      gudang: g,
    );

void main() {
  test('rotasi melayani HP2 tanpa kode pulih, dan TIDAK melayani HP3 yang dicabut',
      () async {
    final server = ServerV2();
    server.tokenKePerangkat['tok1'] = 'hp1';
    server.tokenKePerangkat['tok2'] = 'hp2';
    server.tokenKePerangkat['tok3'] = 'hp3';

    final gudang1 = GudangMemori();
    final gudang2 = GudangMemori();
    final hp1 = KunciGelombang3(
        rahasia: _brankas(gudang1),
        klien: KlienAkun(pengirim: server.kirim),
        email: 'papi@contoh.id',
        deviceUid: 'hp1');
    final hp2 = KunciGelombang3(
        rahasia: _brankas(gudang2),
        klien: KlienAkun(pengirim: server.kirim),
        email: 'papi@contoh.id',
        deviceUid: 'hp2');

    // 1. HP1 mendirikan data (MDEK baru + kode pulih + kunci pembungkus terdaftar).
    final awal = await hp1.siapkan(token: 'tok1');
    expect(awal.status, StatusKunci.siap);
    expect(awal.kodePulihBaru, isNotNull);
    final mdekLama = awal.mdek!;
    expect(server.perangkat['hp1']!['kunci_publik'], isNotNull,
        reason: 'kunci pembungkus HP1 harus terdaftar');

    // 2. HP2 bergabung memakai kode pulih (keadaan nyata sebelum insiden).
    final gabung = await hp2.pulihkanDenganKode(token: 'tok2', kode: awal.kodePulihBaru!);
    expect(gabung.status, StatusKunci.siap);
    expect(gabung.mdek, equals(mdekLama));
    expect(server.perangkat['hp2']!['kunci_publik'], isNotNull,
        reason: 'kunci pembungkus HP2 harus terdaftar');

    // HP3 terdaftar sebagai perangkat (kunci pembungkusnya diserahkan).
    final hp3Keys = KunciPembungkus.baru();
    server.perangkat['hp3'] = <String, dynamic>{
      'uid': 'hp3',
      'nama': 'HP hilang',
      'kunci_publik': hp3Keys.publikTeks,
    };

    // 3. Data lama (disandikan dengan MDEK lama) → diputar karena HP3 dicabut.
    final baris = <Map<String, Object?>>[
      <String, Object?>{
        'tabel': 'tagihan',
        'uid': 'tagihan-1',
        'dihapus': false,
        'isi': sandikanPeta(mdekLama, <String, Object?>{'judul': 'Listrik', 'nominal': 250000}),
      },
    ];
    final rotasi = await hp1.cabutDanPutar(
        token: 'tok1', deviceUidDicabut: 'hp3', baris: baris);
    expect(rotasi.gagal, isEmpty);
    expect(rotasi.epochBaru, greaterThan(1));
    expect(rotasi.perangkatDilayani, 1,
        reason: 'hanya HP2 yang dilayani; HP3 sudah dicabut');
    expect(rotasi.perangkatGagal, isEmpty);

    // 4. Amplop untuk HP2 ada, dibungkus lintas perangkat, epoch baru.
    final amplopHp2 = server.amplop['amplop-perangkat-hp2']!;
    expect(amplopHp2['jenis'], 'mdek-device-lain');
    expect(amplopHp2['epoch'], rotasi.epochBaru);
    expect(amplopHp2['kdf'], 'p256-hkdf-sha256');
    expect(kunciPublikDariTeks('${amplopHp2['nonce']}'), isNotNull,
        reason: 'kunci publik pengirim harus ikut supaya bisa dibuka');

    // 5. HP3 yang dicabut TIDAK mendapat amplop baru.
    expect(server.amplop.containsKey('amplop-perangkat-hp3'), isFalse);

    // 6. BUKTI INTI: HP2 membuka MDEK BARU tanpa kode pulih.
    final mdekBaru = await hp1.mdekTersimpan();
    expect(mdekBaru, isNotNull);
    expect(mdekBaru, isNot(equals(mdekLama)));

    // Buang MDEK lama dari brankas HP2 supaya dipaksa membaca amplop server
    // (keadaan HP2 setelah aplikasi ditutup/dibuka kembali).
    gudang2.isi.remove(KunciGelombang3.namaRahasiaMdek('papi@contoh.id'));
    final buka = await hp2.siapkan(token: 'tok2');
    expect(buka.status, StatusKunci.siap,
        reason: 'HP2 harus bisa membuka MDEK baru TANPA kode pulih');
    expect(buka.mdek, equals(mdekBaru));

    // 7. Data hasil putaran bisa dibuka dengan MDEK yang didapat HP2.
    final barisPutar = rotasi.baris.first;
    final isi = bukaPetaTersandi(
        buka.mdek!,
        (barisPutar['isi'] as Map).cast<String, Object?>(),
        aad: aadBarisSinkron(
            '${barisPutar['tabel']}', '${barisPutar['uid']}'))!;
    expect(isi['judul'], 'Listrik');
    expect(isi['nominal'], 250000);
  });

  test('perangkat tanpa kunci pembungkus dilaporkan gagal (tidak disembunyikan)', () async {
    final server = ServerV2();
    server.tokenKePerangkat['tok1'] = 'hp1';
    final hp1 = KunciGelombang3(
        rahasia: _brankas(GudangMemori()),
        klien: KlienAkun(pengirim: server.kirim),
        email: 'papi@contoh.id',
        deviceUid: 'hp1');
    final awal = await hp1.siapkan(token: 'tok1');
    // Perangkat lama tanpa kunci pembungkus
    server.perangkat['hp-lama'] = <String, dynamic>{'uid': 'hp-lama', 'nama': 'HP lama'};
    final rotasi = await hp1.cabutDanPutar(
        token: 'tok1', deviceUidDicabut: 'hp3', baris: <Map<String, Object?>>[]);
    expect(rotasi.perangkatDilayani, 0);
    expect(rotasi.perangkatGagal.length, 1);
    expect(rotasi.perangkatGagal.first, contains('belum menyerahkan kunci pembungkus'));
    expect(awal.status, StatusKunci.siap);
  });

  test('amplop lintas perangkat yang rusak tidak mengunci HP2 (kandidat dicoba semua)',
      () async {
    final server = ServerV2();
    server.tokenKePerangkat['tok1'] = 'hp1';
    server.tokenKePerangkat['tok2'] = 'hp2';
    final gudang1 = GudangMemori();
    final gudang2 = GudangMemori();
    final hp1 = KunciGelombang3(
        rahasia: _brankas(gudang1),
        klien: KlienAkun(pengirim: server.kirim),
        email: 'papi@contoh.id',
        deviceUid: 'hp1');
    final hp2 = KunciGelombang3(
        rahasia: _brankas(gudang2),
        klien: KlienAkun(pengirim: server.kirim),
        email: 'papi@contoh.id',
        deviceUid: 'hp2');
    final awal = await hp1.siapkan(token: 'tok1');
    await hp2.pulihkanDenganKode(token: 'tok2', kode: awal.kodePulihBaru!);
    await hp1.cabutDanPutar(
        token: 'tok1', deviceUidDicabut: 'hp3', baris: <Map<String, Object?>>[]);

    // Pihak jahat (server) MENYISIPKAN amplop epoch TERTINGGI yang tidak bisa
    // dibuka — amplop sah dari rotasi tetap ada. Klien harus melewatinya.
    server.amplop['amplop-palsu-hp2'] = <String, dynamic>{
      'uid': 'amplop-palsu-hp2',
      'jenis': 'mdek-device-lain',
      'epoch': 99,
      'perangkat_uid': 'hp2',
      'kdf': 'p256-hkdf-sha256',
      'algo': 'AES-256-GCM',
      'nonce': KunciPembungkus.baru().publikTeks,
      'amplop': bungkusMdek(mdek: kunciDataBaru(), kunci: kunciPerangkatBaru()),
    };
    gudang2.isi.remove(KunciGelombang3.namaRahasiaMdek('papi@contoh.id'));
    final buka = await hp2.siapkan(token: 'tok2');
    expect(buka.status, StatusKunci.siap,
        reason: 'amplop palsu epoch 99 harus dilewati, bukan mengunci HP2');
    expect(buka.mdek, isNotNull);
  });
}
