/// Uji NYATA hapus akun: daftar → masuk → hapus → tidak bisa dipakai lagi.
///
/// Menembak server sungguhan (`lifeos.sam.university` / API akun). Hanya jalan
/// saat diminta, supaya rangkaian uji biasa tidak membuat akun tiap kali:
///
/// ```bash
/// flutter test --dart-define=LIFEOS_UJI_LIVE=1 test/v3_hapus_akun_live_test.dart
/// ```
///
/// Akun uji memakai alamat unik dan DIHAPUS di uji ini juga — jadi tidak
/// menumpuk akun di server.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:personal_life_os/core/akun/klien_akun.dart';

/// `bool.fromEnvironment` hanya benar bila nilainya persis `true`, jadi
/// `=1` juga diterima di sini (cara yang tertulis di panduan uji).
bool get _mintaUjiLive {
  const String nilai = String.fromEnvironment('LIFEOS_UJI_LIVE');
  return nilai == '1' || nilai == 'true';
}

void main() {
  final bool jalankanLive = _mintaUjiLive;

  setUpAll(() {
    // Binding uji Flutter menahan jaringan (semua permintaan dijawab 400).
    // Uji ini memang harus menembak server sungguhan, jadi tahanan dilepas.
    HttpOverrides.global = null;
  });
  final klien = KlienAkun(namaPerangkat: 'uji-hapus-akun');

  test('hapus akun sungguhan menghilangkan akun', () async {
    if (!jalankanLive) {
      markTestSkipped('uji hapus akun sungguhan hanya saat LIFEOS_UJI_LIVE=1');
      return;
    }
    final cap = DateTime.now().millisecondsSinceEpoch;
    final email = 'hapus.$cap@lifeos.test';
    const sandi = 'sandi-uji-contoh-01';

    final AkunSesi sesi;
    try {
      sesi = await klien.daftar(
        email: email,
        nama: 'Uji Hapus Akun',
        sandi: sandi,
      );
    } on AkunGagal catch (e) {
      if (e.pesan.contains('Tidak bisa menghubungi server') ||
          e.pesan.contains('Server tidak menjawab')) {
        markTestSkipped('Server tidak terjangkau dari sini: ${e.pesan}');
        return;
      }
      rethrow;
    }
    expect(sesi.token, isNotEmpty);

    // Masuk sekali lagi: sandi memang benar dan akun hidup.
    final masuk = await klien.masuk(email: email, sandi: sandi);
    expect(masuk.token, isNotEmpty);

    // Hapus permanen — inilah jalur yang dipakai tombol "Hapus permanen".
    await klien.hapusAkun(token: masuk.token, sandi: sandi);

    // 1) Sandi yang tadinya benar sekarang ditolak.
    await expectLater(
      klien.masuk(email: email, sandi: sandi),
      throwsA(isA<AkunGagal>()),
      reason: 'akun masih bisa dimasuki setelah dihapus',
    );

    // 2) Token lama juga tidak berlaku lagi.
    await expectLater(
      klien.infoAkun(masuk.token),
      throwsA(isA<AkunGagal>()),
      reason: 'token lama masih diterima server setelah akun dihapus',
    );
  });
}
