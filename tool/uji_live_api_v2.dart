/// Uji LIVE API v2 — menyentuh server sungguhan, dijalankan manual.
///
/// Cara jalan (di mesin yang punya Dart/Flutter):
///   dart run tool/uji_live_api_v2.dart
///
/// Gunanya: membuktikan **alamat bawaan aplikasi** (`alamatServerV2Bawaan`)
/// benar-benar bisa dipakai dari luar, lewat kode `KlienAkun` yang SAMA dengan
/// yang dikirim ke HP — bukan lewat tiruan. Akun uji dibuat sekali pakai.
///
/// Aman dijalankan: hanya membuat akun uji + perangkat uji, lalu mencabutnya.
library;

import 'dart:convert';
import 'dart:io';

import 'package:personal_life_os/core/akun/klien_akun.dart';

Future<void> main() async {
  stdout.writeln('alamat v2 bawaan : $alamatServerV2Bawaan');
  final suf = DateTime.now().millisecondsSinceEpoch;
  final perangkat = 'hp-live-$suf';

  // 1) Buat akun uji langsung ke API v2 (hanya untuk memperoleh token).
  final uri = Uri.parse('$alamatServerV2Bawaan/v1/auth/daftar');
  final klien = HttpClient()..connectionTimeout = const Duration(seconds: 20);
  final req = await klien.postUrl(uri);
  req.headers.contentType = ContentType.json;
  req.write(jsonEncode({
    'username': 'uji_live_$suf',
    'password': 'UjiLiveGel3!',
    'device_uid': perangkat,
    'device_nama': 'HP Uji Live',
  }));
  final res = await req.close();
  final badan = await res.transform(utf8.decoder).join();
  if (res.statusCode != 200) {
    stdout.writeln('GAGAL daftar   : ${res.statusCode} $badan');
    exit(1);
  }
  final token = (jsonDecode(badan) as Map)['token'] as String;
  stdout.writeln('daftar         : 200 ok');

  // 2) Pakai KlienAkun SUNGGUHAN (tanpa menyuntik pengirim) -> jaringan nyata.
  final akun = KlienAkun();

  await akun.simpanAmplopMdek(
    token: token,
    uid: 'amplop-$perangkat',
    jenis: 'mdek-device',
    epoch: 1,
    perangkatUid: perangkat,
    kdf: 'argon2id',
    algo: 'AES-256-GCM',
    nonce: 'AAAAAAAAAAAAAAAA',
    amplop: 'plop1:UJIAN_LIVE_DART',
  );
  stdout.writeln('simpan amplop  : ok');

  final daftar = await akun.ambilAmplopMdek(token: token);
  final uidku = daftar.map((a) => a['uid']).toList();
  if (!uidku.contains('amplop-$perangkat')) {
    stdout.writeln('GAGAL: amplop tidak terbaca kembali -> $uidku');
    exit(1);
  }
  stdout.writeln('ambil amplop   : ok ($uidku)');

  final cabut = await akun.cabutPerangkat(token: token, deviceUid: perangkat);
  stdout.writeln('cabut perangkat: ${cabut['ok'] == true ? 'ok' : cabut}');

  // 3) Sesudah dicabut, perangkat itu HARUS ditolak (gagal-tertutup).
  var ditolak = false;
  try {
    await akun.ambilAmplopMdek(token: token);
  } catch (e) {
    ditolak = true;
    stdout.writeln('sesudah dicabut: ditolak -> $e');
  }
  if (!ditolak) {
    stdout.writeln('GAGAL: perangkat yang sudah dicabut MASIH bisa mengambil amplop');
    exit(1);
  }
  stdout.writeln('HASIL          : SEMUA LULUS (alamat bawaan + kode KlienAkun asli)');
}
