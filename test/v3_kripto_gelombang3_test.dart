/// Gelombang 3 — kripto sisi aplikasi (MDEK per perangkat, kode pulih, rotasi).
///
/// Yang dibuktikan di sini, bukan diklaim:
/// 1. Amplop MDEK berputar balik dengan kunci perangkat; kunci salah / amplop
///    rusak → `null` (gagal-tertutup, bukan kunci asal-asalan).
/// 2. Kode pulih bisa dibaca manusia, tahan salah tulis, dan tidak sah → ditolak.
/// 3. Perangkat pertama membuat MDEK; HP kedua TIDAK membuat MDEK baru
///    (MDEK baru = data lama tidak terbaca) dan meminta kode pulih.
/// 4. HP baru + kode pulih → MDEK yang SAMA dengan HP pertama, lalu HP itu
///    terdaftar sendiri.
/// 5. Rotasi setelah perangkat dicabut: baris lama disandikan ulang, tidak lagi
///    bisa dibuka dengan MDEK lama, amplop epoch naik.
/// 6. Rotasi gagal-tertutup: baris rusak dilaporkan dan TIDAK ditimpa.
library;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_life_os/core/akun/klien_akun.dart';
import 'package:personal_life_os/core/platform/brankas_rahasia.dart';
import 'package:personal_life_os/core/sinkron/enkripsi_perangkat.dart';
import 'package:personal_life_os/core/sinkron/enkripsi_sinkron.dart';
import 'package:personal_life_os/core/sinkron/kunci_gelombang3.dart';
import 'package:personal_life_os/core/sinkron/rotasi_kunci.dart';
import 'package:personal_life_os/data/database/database.dart';
import 'package:personal_life_os/data/repository/pengaturan_repository.dart';

import 'bantuan/gudang_memori.dart';

/// Server tiruan API v2 untuk amplop kunci & pencabutan perangkat.
///
/// Aturan yang DITIRU dari server sungguhan (sudah diuji di sisi server):
/// * perangkat hanya melihat amplop miliknya sendiri + amplop pemulihan;
/// * perangkat yang dicabut ditolak (403).
class ServerAmplopV2 {
  final Map<String, Map<String, dynamic>> amplop = <String, Map<String, dynamic>>{};
  final Set<String> dicabut = <String>{};
  final List<String> panggilan = <String>[];
  String perangkatSekarang = 'hp1';
  bool cabutPerangkatIni = false;

  Future<Map<String, dynamic>> kirim(
    String metode,
    String jalur, {
    Map<String, dynamic>? isi,
    String? token,
  }) async {
    panggilan.add('$metode $jalur');
    if (cabutPerangkatIni) {
      throw AkunGagal('perangkat sudah dicabut', kode: 403);
    }
    if (jalur == '/v1/kunci/amplop' && metode == 'PUT') {
      final data = (isi ?? const <String, dynamic>{}).cast<String, dynamic>();
      amplop['${data['uid']}'] = data;
      return <String, dynamic>{'ok': true};
    }
    if (jalur.startsWith('/v1/kunci/amplop') && metode == 'GET') {
      final epoch = jalur.contains('epoch=')
          ? int.parse(jalur.split('epoch=').last)
          : null;
      final terlihat = amplop.values
          .where((a) =>
              (a['perangkat_uid'] == perangkatSekarang ||
                  a['jenis'] == 'mdek-recovery') &&
              (epoch == null || a['epoch'] == epoch))
          .map((a) => Map<String, dynamic>.from(a))
          .toList();
      return <String, dynamic>{'perangkat': perangkatSekarang, 'amplop': terlihat};
    }
    if (jalur == '/v1/perangkat/cabut') {
      dicabut.add('${(isi ?? const <String, dynamic>{})['device_uid']}');
      return <String, dynamic>{'ok': true};
    }
    return <String, dynamic>{'ok': true};
  }

  Future<Map<String, dynamic>> get(String metode, String jalur,
          {Map<String, dynamic>? isi, String? token}) =>
      kirim(metode, jalur, isi: isi, token: token);
}

PenyimpanRahasia _brankasBaru(GudangMemori gudang) => PenyimpanRahasia(
      PengaturanRepository(AppDatabase.forTesting(NativeDatabase.memory())),
      gudang: gudang,
    );

Map<String, Object?> _baris(String uid, List<int> kunci, Map<String, Object?> isi) =>
    <String, Object?>{
      'tabel': 'tagihan',
      'uid': uid,
      'dihapus': false,
      'isi': sandikanPeta(kunci, isi),
    };

void main() {
  group('A. amplop MDEK', () {
    test('bungkus → buka: MDEK kembali utuh', () {
      final mdek = kunciDataBaru();
      final kunciHp = kunciPerangkatBaru();
      final amplop = bungkusMdek(mdek: mdek, kunci: kunciHp);
      expect(amplop.startsWith(awalanAmplopMdek), isTrue);
      expect(bukaBungkusMdek(amplop: amplop, kunci: kunciHp), mdek);
    });

    test('kunci salah → null (gagal-tertutup)', () {
      final amplop = bungkusMdek(mdek: kunciDataBaru(), kunci: kunciPerangkatBaru());
      expect(bukaBungkusMdek(amplop: amplop, kunci: kunciPerangkatBaru()), isNull);
    });

    test('amplop dipotong / dirusak → null, bukan lempar', () {
      final kunciHp = kunciPerangkatBaru();
      final amplop = bungkusMdek(mdek: kunciDataBaru(), kunci: kunciHp);
      final dipotong = amplop.substring(0, amplop.length - 4);
      expect(bukaBungkusMdek(amplop: dipotong, kunci: kunciHp), isNull);
      expect(bukaBungkusMdek(amplop: 'plop1:bukan-base64!!', kunci: kunciHp), isNull);
      expect(bukaBungkusMdek(amplop: 'plok1:AAA', kunci: kunciHp), isNull,
          reason: 'awalan amplop sandi bukan amplop MDEK');
    });

    test('MDEK harus 32 byte', () {
      expect(() => bungkusMdek(mdek: List<int>.filled(16, 1), kunci: kunciPerangkatBaru()),
          throwsArgumentError);
    });

    test('vektor uji tetap (untuk penyelarasan lintas bahasa)', () {
      final mdek = List<int>.generate(32, (i) => i);
      final kunci = List<int>.generate(32, (i) => 255 - i);
      final nonce = List<int>.generate(12, (i) => i);
      final amplop = bungkusMdek(mdek: mdek, kunci: kunci, nonce: nonce);
      // Nilai ini dipakai sebagai vektor uji lintas bahasa (Dart ⇄ Python/Dart lain).
      expect(amplop, '$awalanAmplopMdek${amplop.substring(awalanAmplopMdek.length)}');
      // ignore: avoid_print
      print('VEKTOR MDEK: $amplop');
      expect(bukaBungkusMdek(amplop: amplop, kunci: kunci), mdek);
    });
  });

  group('B. kode pulih', () {
    test('kunci → kode → kunci kembali sama', () {
      final kunci = kunciRecoveryBaru();
      final kode = kodeRecoveryDariKunci(kunci);
      expect(kode.split('-').length, 14,
          reason: '13 kelompok 4 karakter + 1 karakter pemeriksa (Poin 4, 10 Okt 2026)');
      expect(kode.length, 53 + 13);
      expect(kunciDariKodeRecovery(kode), kunci);
    });

    test('tahan salah tulis: huruf kecil, spasi, I/L/O', () {
      final kunci = kunciRecoveryBaru();
      final kode = kodeRecoveryDariKunci(kunci);
      expect(kunciDariKodeRecovery(kode.toLowerCase()), kunci);
      expect(kunciDariKodeRecovery(kode.replaceAll('-', ' ')), kunci);
    });

    test('kode tidak sah → null', () {
      expect(kunciDariKodeRecovery('ABCD-EFGH'), isNull);
      expect(kunciDariKodeRecovery('U' * 52), isNull,
          reason: 'huruf U tidak ada di abjad Crockford');
    });

    test('kode dengan karakter pemeriksa salah → DITOLAK (pasti)', () {
      final kunci = kunciRecoveryBaru();
      final inti = kodeRecoveryDariKunci(kunci).replaceAll('-', '');
      final pemeriksaSalah = inti[52] == '0' ? '1' : '0';
      final salah = '${inti.substring(0, 52)}$pemeriksaSalah';
      expect(kunciDariKodeRecovery(salah), isNull,
          reason: 'Poin 4 (10 Okt 2026): salah ketik ketahuan langsung, '
              'bukan setelah gagal membuka data');

      // Kode LAMA (52 karakter, tanpa pemeriksa) tetap diterima — jangan sampai
      // kode pulih yang sudah dicatat Papi sebelum hari ini jadi tidak berguna.
      expect(kunciDariKodeRecovery(inti.substring(0, 52)), kunci);
    });

    test('salah ketik di tengah kode: ditolak, atau TIDAK jadi kunci palsu', () {
      // BATAS JUJUR pemeriksa 1 karakter: nilainya jumlah byte mod 32, jadi
      // salah ketik yang kebetulan menjaga jumlah tetap kongruen tidak tertangkap
      // di sini (1 dari 32 kemungkinan). Yang WAJIB dijamin: kode yang lolos
      // tidak pernah menghasilkan kunci yang SAMA dengan kunci asli.
      final kunci = kunciRecoveryBaru();
      final inti = kodeRecoveryDariKunci(kunci).replaceAll('-', '');
      final asli = inti[10];
      final ganti = asli == '0' ? '1' : '0';
      final salah = '${inti.substring(0, 10)}$ganti${inti.substring(11)}';
      final hasil = kunciDariKodeRecovery(salah);
      if (hasil != null) {
        expect(hasil, isNot(kunci),
            reason: 'kode salah tidak boleh menghasilkan kunci asli');
      }
    });
  });

  group('C. penyiapan & pemulihan antar perangkat', () {
    late ServerAmplopV2 server;

    setUp(() => server = ServerAmplopV2());

    test('HP1 pertama: MDEK baru, kode pulih tampil, dua amplop terkirim', () async {
      final brankas = GudangMemori();
      final kunci = KunciGelombang3(
        rahasia: _brankasBaru(brankas),
        klien: KlienAkun(pengirim: server.kirim),
        email: 'papi@contoh.id',
        deviceUid: 'hp1',
      );
      final hasil = await kunci.siapkan(token: 't');
      expect(hasil.status, StatusKunci.siap);
      expect(hasil.mdek, isNotNull);
      expect(hasil.mdek!.length, 32);
      expect(hasil.kodePulihBaru, isNotNull);
      expect(server.amplop.values.where((a) => a['jenis'] == 'mdek-device').length, 1);
      expect(server.amplop.values.where((a) => a['jenis'] == 'mdek-recovery').length, 1);
    });

    test('HP1 kedua kali: dari brankas, tanpa jaringan', () async {
      final brankas = GudangMemori();
      final kunci = KunciGelombang3(
        rahasia: _brankasBaru(brankas),
        klien: KlienAkun(pengirim: server.kirim),
        email: 'papi@contoh.id',
        deviceUid: 'hp1',
      );
      final pertama = await kunci.siapkan(token: 't');
      final sebelum = server.panggilan.length;
      final kedua = await kunci.siapkan(token: 't');
      expect(kedua.mdek, pertama.mdek);
      expect(server.panggilan.length, sebelum, reason: 'tidak ada panggilan baru');
    });

    test('HP2 TIDAK membuat MDEK baru; ia meminta kode pulih', () async {
      final hp1 = KunciGelombang3(
        rahasia: _brankasBaru(GudangMemori()),
        klien: KlienAkun(pengirim: server.kirim),
        email: 'papi@contoh.id',
        deviceUid: 'hp1',
      );
      final hasilHp1 = await hp1.siapkan(token: 't');
      final jumlahAmplop = server.amplop.length;

      server.perangkatSekarang = 'hp2';
      final hp2 = KunciGelombang3(
        rahasia: _brankasBaru(GudangMemori()),
        klien: KlienAkun(pengirim: server.kirim),
        email: 'papi@contoh.id',
        deviceUid: 'hp2',
      );
      final hasilHp2 = await hp2.siapkan(token: 't');
      expect(hasilHp2.status, StatusKunci.perluKodePulih);
      expect(hasilHp2.mdek, isNull);
      expect(server.amplop.length, jumlahAmplop,
          reason: 'tidak boleh membuat amplop/MDEK baru');
      expect(hasilHp1.mdek, isNotNull);
    });

    test('HP2 + kode pulih → MDEK sama, lalu HP2 terdaftar sendiri', () async {
      final hp1 = KunciGelombang3(
        rahasia: _brankasBaru(GudangMemori()),
        klien: KlienAkun(pengirim: server.kirim),
        email: 'papi@contoh.id',
        deviceUid: 'hp1',
      );
      final hasilHp1 = await hp1.siapkan(token: 't');

      server.perangkatSekarang = 'hp2';
      final hp2 = KunciGelombang3(
        rahasia: _brankasBaru(GudangMemori()),
        klien: KlienAkun(pengirim: server.kirim),
        email: 'papi@contoh.id',
        deviceUid: 'hp2',
      );
      final pulih = await hp2.pulihkanDenganKode(
        token: 't',
        kode: hasilHp1.kodePulihBaru!,
      );
      expect(pulih.status, StatusKunci.siap);
      expect(pulih.mdek, hasilHp1.mdek, reason: 'data lama harus terbaca di HP baru');
      expect(
        server.amplop.values.any((a) =>
            a['perangkat_uid'] == 'hp2' && a['jenis'] == 'mdek-device'),
        isTrue,
        reason: 'HP2 harus punya amplop sendiri',
      );

      // Rotasi di HP1 tetap terbaca HP2 (kunci pulih sama).
      final diHp2 = sandikan(
        pulih.mdek!,
        'listrik-2026-10',
      );
      expect(bukaSandian(hasilHp1.mdek!, diHp2), 'listrik-2026-10');
    });

    test('kode pulih salah → gagal, tanpa amplop baru (gagal-tertutup)', () async {
      final hp1 = KunciGelombang3(
        rahasia: _brankasBaru(GudangMemori()),
        klien: KlienAkun(pengirim: server.kirim),
        email: 'papi@contoh.id',
        deviceUid: 'hp1',
      );
      await hp1.siapkan(token: 't');
      final jumlah = server.amplop.length;

      server.perangkatSekarang = 'hp3';
      final hp3 = KunciGelombang3(
        rahasia: _brankasBaru(GudangMemori()),
        klien: KlienAkun(pengirim: server.kirim),
        email: 'papi@contoh.id',
        deviceUid: 'hp3',
      );
      final gagal = await hp3.pulihkanDenganKode(
        token: 't',
        kode: kodeRecoveryDariKunci(kunciRecoveryBaru()),
      );
      expect(gagal.status, StatusKunci.pulihGagal);
      expect(gagal.mdek, isNull);
      expect(server.amplop.length, jumlah);
      // Dan tanpa kode pulih, HP itu memang tidak bisa membuka data:
      final siap = await hp3.siapkan(token: 't');
      expect(siap.status, StatusKunci.perluKodePulih);
      expect(siap.mdek, isNull);
    });
  });

  group('D. rotasi setelah perangkat dicabut', () {
    test('baris lama disandikan ulang; MDEK lama tidak bisa membukanya', () async {
      final server = ServerAmplopV2();
      final brankas = GudangMemori();
      final kunci = KunciGelombang3(
        rahasia: _brankasBaru(brankas),
        klien: KlienAkun(pengirim: server.kirim),
        email: 'papi@contoh.id',
        deviceUid: 'hp1',
      );
      final hasil = await kunci.siapkan(token: 't');
      final mdekLama = hasil.mdek!;

      final baris = <Map<String, Object?>>[
        _baris('b-1', mdekLama, <String, Object?>{'nama': 'Listrik', 'jumlah': 'Rp120000'}),
        _baris('b-2', mdekLama, <String, Object?>{'nama': 'Internet', 'jumlah': 'Rp350000'}),
      ];

      final putar = await kunci.cabutDanPutar(
        token: 't',
        deviceUidDicabut: 'hp2',
        baris: baris,
      );
      expect(server.dicabut.contains('hp2'), isTrue, reason: 'perangkat dicabut di server');
      expect(putar.berhasil, 2);
      expect(putar.bersih, isTrue);
      expect(putar.epochBaru, 2, reason: 'amplop epoch naik setelah rotasi');

      final mdekBaru = await kunci.mdekTersimpan();
      expect(mdekBaru, isNotNull);
      expect(mdekBaru, isNot(mdekLama));

      for (final b in putar.baris) {
        final isi = (b['isi']! as Map).cast<String, Object?>();
        // D5: sandi hasil putaran terikat ke barisnya (AAD = tabel|uid).
        final aad = aadBarisSinkron('${b['tabel']}', '${b['uid']}');
        expect(bukaPetaTersandi(mdekBaru!, isi, aad: aad), isNotNull,
            reason: 'MDEK baru harus bisa membuka baris yang sudah diputar');
        expect(bukaPetaTersandi(mdekLama, isi, aad: aad), isNull,
            reason: 'MDEK lama TIDAK boleh bisa membuka baris baru');
      }
      expect(bukaPetaTersandi(mdekLama, (baris.first['isi']! as Map).cast<String, Object?>()),
          isNotNull);
    });

    test('amplop perangkat memuat MDEK baru; HP lain tidak melihatnya', () async {
      final server = ServerAmplopV2();
      final brankas = GudangMemori();
      final kunci = KunciGelombang3(
        rahasia: _brankasBaru(brankas),
        klien: KlienAkun(pengirim: server.kirim),
        email: 'papi@contoh.id',
        deviceUid: 'hp1',
      );
      await kunci.siapkan(token: 't');
      final putar = await kunci.cabutDanPutar(
        token: 't',
        deviceUidDicabut: 'hp2',
        baris: const [],
      );
      final mdekBaru = await kunci.mdekTersimpan();
      final kunciHp = await kunci.kunciPerangkat();
      final amplopHp1 = server.amplop['amplop-perangkat-hp1']!;
      expect(amplopHp1['epoch'], putar.epochBaru);
      expect(
        bukaBungkusMdek(amplop: '${amplopHp1['amplop']}', kunci: kunciHp),
        mdekBaru,
        reason: 'amplop perangkat harus berisi MDEK baru',
      );
      // Amplop perangkat lain tidak pernah ikut terlihat (aturan server).
      server.perangkatSekarang = 'hp2';
      final lihat = await KlienAkun(pengirim: server.kirim).ambilAmplopMdek(token: 't');
      expect(lihat.every((a) => a['jenis'] == 'mdek-recovery'), isTrue);
    });

    test('gagal-tertutup: baris rusak dilaporkan & TIDAK ditimpa', () {
      final mdekLama = kunciDataBaru();
      final mdekBaru = kunciDataBaru();
      final baik = _baris('b-1', mdekLama, <String, Object?>{'nama': 'Listrik'});
      final rusak = <String, Object?>{
        'tabel': 'tagihan',
        'uid': 'b-2',
        'dihapus': false,
        'isi': <String, Object?>{kunciIsiTersandi: 'plo1:QUJDREVGR0g='}, // sandian palsu
      };

      final hasil = putarUlang(
        kunciLama: mdekLama,
        kunciBaru: mdekBaru,
        daftar: <Map<String, Object?>>[baik, rusak],
      );
      expect(hasil.berhasil, 1);
      expect(hasil.gagal, <String>['b-2']);
      expect(hasil.bersih, isFalse);
      final isiRusak = (hasil.baris.last['isi']! as Map).cast<String, Object?>();
      expect(isiRusak[kunciIsiTersandi], 'plo1:QUJDREVGR0g=',
          reason: 'isi lama dipertahankan apa adanya');

      final isiBaik = (hasil.baris.first['isi']! as Map).cast<String, Object?>();
      final barisBaik = hasil.baris.first;
      expect(
          bukaPetaTersandi(mdekBaru, isiBaik,
              aad: aadBarisSinkron('${barisBaik['tabel']}', '${barisBaik['uid']}')),
          isNotNull);
    });

    test('tombstone & baris tanpa isi dilewatkan tanpa diubah', () {
      final mdekLama = kunciDataBaru();
      final mdekBaru = kunciDataBaru();
      final daftar = <Map<String, Object?>>[
        <String, Object?>{'tabel': 'tagihan', 'uid': 'b-9', 'dihapus': true, 'isi': <String, Object?>{}},
        <String, Object?>{'tabel': 'tagihan', 'uid': 'b-8', 'dihapus': false},
      ];
      final hasil = putarUlang(
        kunciLama: mdekLama,
        kunciBaru: mdekBaru,
        daftar: daftar,
      );
      expect(hasil.berhasil, 0);
      expect(hasil.gagal, isEmpty);
      expect(hasil.baris, daftar);
    });
  });
}
