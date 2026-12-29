/// Klien API akun & sinkron — SAM Life OS.
///
/// Sengaja TIDAK memakai paket tambahan: cukup `dart:io` + `dart:convert`.
/// Pengiriman HTTP bisa diganti (disuntik) supaya bisa diuji tanpa jaringan.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Alamat server akun (server sendiri, lewat HTTPS).
///
/// Alamatnya TIDAK ditulis tetap di kode supaya snapshot publik tidak
/// memuat alamat server pribadi (hasil audit 23 Sep 2026, P2-4). Saat
/// membangun untuk perangkat, arahkan lewat:
///
/// ```
/// flutter build apk --release \
///   --dart-define=LIFEOS_API=https://server-anda.example/lifeos-api
/// ```
///
/// Tanpa `--dart-define`, nilai bawaan di bawah yang dipakai.
const String alamatServerBawaan = String.fromEnvironment(
  'LIFEOS_API',
  defaultValue: 'https://coder.sam.university/lifeos-api',
);

/// Alamat API v2 (gelombang 3: amplop MDEK & pencabutan perangkat).
///
/// Kenapa dipisah dari [alamatServerBawaan]: sinkron isi data masih memakai API
/// lama (`/masuk`, `/sinkron`), sedangkan jalur `/v1/...` sudah hidup di server
/// baru. Menyatukan keduanya belum bisa dilakukan tanpa memindahkan sinkron —
/// jadi untuk sekarang keduanya berdampingan, dan alamat v2 bisa diarahkan
/// lewat `--dart-define=LIFEOS_API_V2=...` saat membangun APK.
///
/// Nilai bawaan = alamat publik resmi (9 Okt 2026), diuji penuh dari luar:
/// nginx `lifeos.sam.university` → 127.0.0.1:8095, port 8095 sendiri tetap
/// tertutup dari internet. Domain ini sengaja "DNS only" (bukan proxied
/// Cloudflare) supaya aplikasi tidak kena challenge bot seperti aaron.my.id.
/// Bisa diarahkan lain lewat `--dart-define=LIFEOS_API_V2=...` saat membangun APK.
const String alamatServerV2Bawaan = String.fromEnvironment(
  'LIFEOS_API_V2',
  defaultValue: 'https://lifeos.sam.university',
);

/// Sesi akun yang tersimpan di perangkat.
class AkunSesi {
  const AkunSesi({required this.token, required this.email, required this.nama});

  final String token;
  final String email;
  final String nama;

  Map<String, dynamic> keJson() => {'token': token, 'email': email, 'nama': nama};

  static AkunSesi? dariJson(Map<String, dynamic> j) {
    final token = j['token'] as String?;
    final email = j['email'] as String?;
    final nama = j['nama'] as String?;
    if (token == null || token.isEmpty || email == null) return null;
    return AkunSesi(token: token, email: email, nama: nama ?? email);
  }

  @override
  String toString() => 'AkunSesi($email)';
}

/// Kegagalan yang pesannya sudah ramah untuk pengguna.
class AkunGagal implements Exception {
  AkunGagal(this.pesan, {this.kode});

  final String pesan;
  final int? kode;

  @override
  String toString() => pesan;
}

/// Bentuk pengiriman: metode, jalur, isi, token → balasan JSON.
typedef Pengirim = Future<Map<String, dynamic>> Function(
  String metode,
  String jalur, {
  Map<String, dynamic>? isi,
  String? token,
});

class KlienAkun {
  KlienAkun({
    this.alamat = alamatServerBawaan,
    this.alamatV2 = alamatServerV2Bawaan,
    this.namaPerangkat = '',
    Pengirim? pengirim,
  }) {
    _pengirim = pengirim ?? _kirimLewatInternet;
  }

  final String alamat;

  /// Alamat API v2 — dipakai untuk jalur `/v1/...` (amplop kunci, perangkat).
  final String alamatV2;
  final String namaPerangkat;
  late final Pengirim _pengirim;

  Future<AkunSesi> daftar({
    required String email,
    required String nama,
    required String sandi,
  }) async {
    final data = await _pengirim('POST', '/daftar', isi: {
      'email': email.trim(),
      'nama': nama.trim(),
      'sandi': sandi,
      'perangkat': namaPerangkat,
    });
    return _sesi(data);
  }

  Future<AkunSesi> masuk({required String email, required String sandi}) async {
    final data = await _pengirim('POST', '/masuk', isi: {
      'email': email.trim(),
      'sandi': sandi,
      'perangkat': namaPerangkat,
    });
    return _sesi(data);
  }

  /// Lupa sandi — langkah 1: minta petunjuk. Server menjawab netral (tidak
  /// membocorkan apakah email terdaftar).
  Future<String> lupaSandi({required String email}) async {
    final data = await _pengirim('POST', '/lupa-sandi',
        isi: {'email': email.trim()});
    return (data['pesan'] as String?) ?? '';
  }

  /// Pulihkan sandi dengan kode pulih. Sandi lama tidak diperlukan.
  /// Semua sesi lama di server diputus; jawaban berisi token baru.
  Future<AkunSesi> pulihSandi({
    required String email,
    required String kodePulih,
    required String sandiBaru,
  }) async {
    final data = await _pengirim('POST', '/pulih-sandi', isi: {
      'email': email.trim(),
      'kode_pulih': kodePulih.trim(),
      'sandi_baru': sandiBaru,
      'perangkat': namaPerangkat,
    });
    return _sesi(data);
  }

  /// Daftarkan verifier kode pulih di server (supaya lupa sandi bisa dipakai).
  /// Server hanya menyimpan hash-nya — kode asli tidak disimpan.
  Future<void> aturKodePulih({
    required String token,
    required String sandi,
    required String kodePulih,
  }) =>
      _pengirim('PUT', '/kode-pulih',
          isi: {'sandi': sandi, 'kode_pulih': kodePulih.trim()}, token: token);

  /// Hapus akun + seluruh datanya (syarat Google Play). Perlu sandi ulang.
  Future<void> hapusAkun({required String token, required String sandi}) =>
      _pengirim('DELETE', '/akun', isi: {'sandi': sandi}, token: token);

  Future<void> keluar(String token) =>
      _pengirim('POST', '/keluar', isi: const {}, token: token);

  /// Info akun + jumlah catatan & revisi tertinggi di server.
  Future<Map<String, dynamic>> infoAkun(String token) =>
      _pengirim('GET', '/akun', token: token);

  /// Sinkron dua arah (dipakai tahap berikutnya: isi data).
  Future<Map<String, dynamic>> sinkron({
    required String token,
    int sejak = 0,
    List<Map<String, dynamic>> perubahan = const [],
  }) =>
      _pengirim('POST', '/sinkron',
          isi: {'sejak': sejak, 'perubahan': perubahan}, token: token);

  // ------------------------------------------------ gelombang 3: kunci & perangkat
  //
  // Jalur di bawah ini milik API v2 (`/v1/...`) dan otomatis diarahkan ke
  // `alamatV2` (lihat `dasarUntuk`). Sinkron isi data (`/masuk`, `/sinkron`)
  // masih memakai API lama; penyatuannya menyusul.
  // Uji live: `dart run tool/uji_live_api_v2.dart`.

  /// Simpan amplop MDEK di server (server hanya menyimpan blok terbungkus).
  Future<void> simpanAmplopMdek({
    required String token,
    required String uid,
    required String jenis,
    required int epoch,
    required String perangkatUid,
    required String kdf,
    required String algo,
    required String nonce,
    required String amplop,
    String? kdfParam,
  }) =>
      _pengirim('PUT', '/v1/kunci/amplop', isi: {
        'uid': uid,
        'jenis': jenis,
        'epoch': epoch,
        'perangkat_uid': perangkatUid,
        'kdf': kdf,
        'kdf_param': kdfParam,
        'algo': algo,
        'nonce': nonce,
        'amplop': amplop,
      }, token: token);

  /// Amplop milik perangkat ini + amplop pemulihan (perangkat lain tidak dilihat).
  Future<List<Map<String, dynamic>>> ambilAmplopMdek({
    required String token,
    int? epoch,
  }) async {
    final jalur = epoch == null ? '/v1/kunci/amplop' : '/v1/kunci/amplop?epoch=$epoch';
    final data = await _pengirim('GET', jalur, token: token);
    final daftar = data['amplop'];
    if (daftar is! List) return const [];
    return daftar.whereType<Map>().map((e) => e.cast<String, dynamic>()).toList();
  }

  /// Cabut satu perangkat. Setelah ini perangkat itu tidak bisa masuk lagi,
  /// dan pemanggil WAJIB memutar MDEK (lihat `rotasi_kunci.dart`).
  Future<Map<String, dynamic>> cabutPerangkat({
    required String token,
    required String deviceUid,
  }) =>
      _pengirim('POST', '/v1/perangkat/cabut',
          isi: {'device_uid': deviceUid}, token: token);

  /// Serahkan kunci pembungkus PUBLIK perangkat ini (Poin 1, 10 Okt 2026).
  /// Kunci publik bukan rahasia; kunci privat tetap di brankas Keystore.
  Future<void> simpanKunciPembungkus({
    required String token,
    required String kunciPublik,
  }) =>
      _pengirim('PUT', '/v1/perangkat/kunci-publik',
          isi: {'kunci_publik': kunciPublik}, token: token);

  /// Daftar perangkat satu akun + kunci pembungkus publiknya (untuk rotasi).
  Future<List<Map<String, dynamic>>> daftarPerangkat({
    required String token,
  }) async {
    final data = await _pengirim('GET', '/v1/perangkat', token: token);
    final daftar = data['perangkat'];
    if (daftar is! List) return const [];
    return daftar.whereType<Map>().map((e) => e.cast<String, dynamic>()).toList();
  }

  AkunSesi _sesi(Map<String, dynamic> data) {
    final akun = data['akun'] as Map<String, dynamic>? ?? const {};
    final sesi = AkunSesi.dariJson({
      'token': data['token'],
      'email': akun['email'],
      'nama': akun['nama'],
    });
    if (sesi == null) {
      throw AkunGagal('Jawaban server tidak dikenali.');
    }
    return sesi;
  }

  // --------------------------------------------------------------- pengiriman

  /// Alamat mana yang dipakai untuk sebuah jalur: `/v1/...` → API v2, sisanya
  /// → API lama. Dipisah sebagai fungsi murni supaya bisa diuji tanpa jaringan.
  static String dasarUntuk(
    String jalur, {
    required String alamat,
    required String alamatV2,
  }) =>
      jalur.startsWith('/v1/') ? alamatV2 : alamat;

  Future<Map<String, dynamic>> _kirimLewatInternet(
    String metode,
    String jalur, {
    Map<String, dynamic>? isi,
    String? token,
  }) async {
    // Jalur `/v1/...` (amplop kunci, perangkat) hidup di API v2; jalur lama
    // (`/masuk`, `/sinkron`) tetap di alamat lama. Dipilih dari awal jalur.
    final dasar = dasarUntuk(jalur, alamat: alamat, alamatV2: alamatV2);
    final uri = Uri.parse('$dasar$jalur');
    final klien = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final permintaan = await klien
          .openUrl(metode, uri)
          .timeout(const Duration(seconds: 20));
      permintaan.headers.contentType = ContentType.json;
      permintaan.headers.set(HttpHeaders.acceptHeader, 'application/json');
      if (token != null && token.isNotEmpty) {
        permintaan.headers.set(
            HttpHeaders.authorizationHeader, 'Bearer $token');
      }
      if (isi != null) permintaan.write(jsonEncode(isi));
      final balasan =
          await permintaan.close().timeout(const Duration(seconds: 30));
      final teks = await balasan.transform(utf8.decoder).join();
      Map<String, dynamic> data = const {};
      if (teks.isNotEmpty) {
        final terurai = jsonDecode(teks);
        if (terurai is Map<String, dynamic>) data = terurai;
      }
      if (balasan.statusCode >= 400) {
        throw AkunGagal(
          _pesanRamah(data['detail'], balasan.statusCode),
          kode: balasan.statusCode,
        );
      }
      return data;
    } on SocketException {
      throw AkunGagal('Tidak bisa menghubungi server. Periksa koneksi internet.');
    } on TimeoutException {
      throw AkunGagal('Server tidak menjawab. Coba lagi sebentar.');
    } on FormatException {
      throw AkunGagal('Jawaban server tidak dikenali.');
    } finally {
      klien.close(force: true);
    }
  }

  /// Pesan dari server diteruskan bila ada; kalau tidak, dipetakan ke bahasa Indonesia.
  static String _pesanRamah(Object? detail, int kode) {
    if (detail is String && detail.isNotEmpty) return detail;
    switch (kode) {
      case 400:
        return 'Data yang dikirim belum benar.';
      case 401:
        return 'Email atau sandi salah.';
      case 409:
        return 'Email ini sudah terdaftar. Silakan masuk.';
      case 429:
        return 'Terlalu banyak percobaan. Tunggu beberapa menit.';
      default:
        return 'Terjadi gangguan di server ($kode). Coba lagi.';
    }
  }
}
