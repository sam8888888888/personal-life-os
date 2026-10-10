/// UJI NYATA ke server hidup — Poin 1 (10 Okt 2026).
///
/// Bukan bagian suite biasa (butuh jaringan + akun uji sungguhan). Jalankan:
///   flutter test test_live/uji_live_rotasi_lintas_perangkat_test.dart
///
/// Yang dibuktikan di `https://lifeos.sam.university`:
/// 1. HP2 bisa ikut memakai data lewat kode pulih,
/// 2. HP3 didaftarkan lalu DICABUT → HP1 memutar kunci,
/// 3. HP2 membuka kunci BARU tanpa kode pulih (inti Poin 1),
/// 4. data hasil putaran terbaca HP2,
/// 5. HP3 yang dicabut ditolak.
library;

import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_life_os/core/akun/klien_akun.dart';
import 'package:personal_life_os/core/platform/brankas_rahasia.dart';
import 'package:personal_life_os/core/sinkron/enkripsi_sinkron.dart';
import 'package:personal_life_os/core/sinkron/kunci_gelombang3.dart';
import 'package:personal_life_os/data/database/database.dart';
import 'package:personal_life_os/data/repository/pengaturan_repository.dart';

import '../test/bantuan/gudang_memori.dart';

const String _server = 'https://lifeos.sam.university';

/// Panggilan HTTP ke API v2 (dipakai untuk pendaftaran/masuk akun uji).
Future<Map<String, dynamic>> _kirimV2(
  String metode,
  String jalur, {
  Map<String, dynamic>? isi,
  String? token,
}) async {
  final klien = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  try {
    final permintaan =
        await klien.openUrl(metode, Uri.parse('$_server$jalur')).timeout(const Duration(seconds: 20));
    permintaan.headers.contentType = ContentType.json;
    permintaan.headers.set(HttpHeaders.acceptHeader, 'application/json');
    if (token != null) permintaan.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
    if (isi != null) permintaan.write(jsonEncode(isi));
    final balasan = await permintaan.close().timeout(const Duration(seconds: 30));
    final teks = await balasan.transform(utf8.decoder).join();
    if (balasan.statusCode >= 400) {
      throw AkunGagal('HTTP ${balasan.statusCode}: ${teks.trim()}', kode: balasan.statusCode);
    }
    final urai = teks.isEmpty ? null : jsonDecode(teks);
    return urai is Map<String, dynamic> ? urai : <String, dynamic>{};
  } finally {
    klien.close(force: true);
  }
}

PenyimpanRahasia _brankas(GudangMemori g) => PenyimpanRahasia(
      PengaturanRepository(AppDatabase.forTesting(NativeDatabase.memory())),
      gudang: g,
    );

void main() {
  test('rotasi lintas perangkat di server hidup: HP2 terbuka tanpa kode pulih', () async {
    final judul = DateTime.now().millisecondsSinceEpoch;
    final username = 'uji1_$judul';
    const sandi = 'UjiPoinSatu2026!';
    final email = '$username@uji.local';
    final ini = 'hp1-$judul';
    final klien = KlienAkun(pengirim: _kirimV2);

    final gudang1 = GudangMemori();
    final gudang2 = GudangMemori();
    final hp1 = KunciGelombang3(
        rahasia: _brankas(gudang1), klien: klien, email: email, deviceUid: ini);

    // 1) HP1 — akun baru + kunci data + kode pulih.
    final akun = await _kirimV2('POST', '/v1/auth/daftar', isi: {
      'username': username,
      'password': sandi,
      'device_uid': ini,
      'device_nama': 'HP1',
    });
    final token1 = akun['token'] as String;
    final hasil1 = await hp1.siapkan(token: token1);
    expect(hasil1.status, StatusKunci.siap);
    expect(hasil1.kodePulihBaru, isNotNull);
    final mdekAwal = hasil1.mdek!;

    final daftar1 = await klien.daftarPerangkat(token: token1);
    expect(daftar1.any((p) => p['uid'] == ini && p['kunci_publik'] != null), isTrue,
        reason: 'kunci pembungkus HP1 harus terdaftar di server');

    // 2) HP2 — perangkat baru, pulih dengan kode pulih.
    final masuk2 = await _kirimV2('POST', '/v1/auth/masuk', isi: {
      'username': username,
      'password': sandi,
      'device_uid': 'hp2-$judul',
      'device_nama': 'HP2',
    });
    final token2 = masuk2['token'] as String;
    final hp2 = KunciGelombang3(
        rahasia: _brankas(gudang2), klien: klien, email: email, deviceUid: 'hp2-$judul');
    final hasil2 =
        await hp2.pulihkanDenganKode(token: token2, kode: hasil1.kodePulihBaru!);
    expect(hasil2.status, StatusKunci.siap);
    expect(hasil2.mdek, equals(mdekAwal));

    // 3) HP3 — didaftarkan lalu dicabut oleh HP1 → kunci diputar.
    final masuk3 = await _kirimV2('POST', '/v1/auth/masuk', isi: {
      'username': username,
      'password': sandi,
      'device_uid': 'hp3-$judul',
      'device_nama': 'HP3 (hilang)',
    });
    final token3 = masuk3['token'] as String;
    final baris = <Map<String, Object?>>[
      <String, Object?>{
        'tabel': 'tagihan',
        'uid': 'uji-tagihan-$judul',
        'dihapus': false,
        'isi': sandikanPeta(mdekAwal,
            <String, Object?>{'judul': 'Uji rotasi lintas HP', 'nominal': 12345}),
      },
    ];
    final rotasi = await hp1.cabutDanPutar(
        token: token1, deviceUidDicabut: 'hp3-$judul', baris: baris);
    expect(rotasi.gagal, isEmpty);
    expect(rotasi.perangkatDilayani, 1,
        reason: 'HP2 harus dilayani amplop baru; gagal=${rotasi.perangkatGagal}');
    expect(rotasi.epochBaru, greaterThan(1));

    // 4) HP2 "buka aplikasi lagi" tanpa kunci tersimpan → ambil kunci BARU.
    gudang2.isi.remove(KunciGelombang3.namaRahasiaMdek(email));
    final buka = await hp2.siapkan(token: token2);
    expect(buka.status, StatusKunci.siap,
        reason: 'HP2 harus bisa membuka kunci baru TANPA kode pulih');
    final mdekBaru = await hp1.mdekTersimpan();
    expect(buka.mdek, equals(mdekBaru));
    expect(buka.mdek, isNot(equals(mdekAwal)));

    // 5) Data hasil putaran terbaca dengan kunci itu.
    final isi = bukaPetaTersandi(buka.mdek!,
        (rotasi.baris.first['isi'] as Map).cast<String, Object?>());
    expect(isi, isNotNull);
    expect(isi!['judul'], 'Uji rotasi lintas HP');
    expect(isi['nominal'], 12345);

    // 6) HP3 yang dicabut ditolak.
    await expectLater(
      klien.ambilAmplopMdek(token: token3),
      throwsA(isA<AkunGagal>().having((e) => e.kode, 'kode', 403)),
    );
  }, timeout: const Timeout(Duration(minutes: 4)));
}
