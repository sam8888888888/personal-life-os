/// Gelombang 3 (7 Okt 2026) — amplop MDEK per perangkat & recovery key.
///
/// Yang ditutup berkas ini: sebelum ini kunci data hanya dibungkus **sandi akun**
/// (`plok1:` di `enkripsi_sinkron.dart`). Konsekuensinya:
/// * setiap HP harus mengetik sandi akun untuk membuka data, dan
/// * **tidak ada jalur pemulihan** kalau sandi lupa perangkatnya hilang —
///   dan **tidak ada cara mencabut satu perangkat**, karena semua perangkat
///   memakai bungkus yang sama.
///
/// Skema gelombang 3 (sesuai ADR, keputusan Papi #5):
///
/// ```
///   MDEK (32 byte acak)  ── sandikan data: 'plo1:...'
///     ├─ dibungkus K_perangkat (32 byte, di brankas Keystore, tidak disinkronkan)
///     ├─ dibungkus K_recovery  (32 byte, ditampilkan sekali sebagai kode pulih)
///     └─ (tetap) dibungkus sandi akun → 'plok1:'
/// ```
///
/// Server hanya menyimpan **amplop** (`plop1:…`). Server tidak pernah menerima
/// MDEK, K_perangkat, maupun K_recovery dalam bentuk polos.
///
/// Aturan gagal-tertutup: kunci salah, amplop rusak, atau kode pulih salah
/// **selalu** menghasilkan `null` — bukan kunci asal-asalan dan bukan data kosong.
library;

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:pointycastle/export.dart';

/// Penanda amplop MDEK (dibungkus kunci 32 byte: perangkat atau recovery).
const String awalanAmplopMdek = 'plop1:';

const int _panjangKunci = 32; // AES-256
const int _panjangNonce = 12; // GCM
const int _panjangTag = 16;
final Random _acak = Random.secure();

/// Kunci perangkat baru (disimpan di brankas Keystore, TIDAK ikut sinkron).
List<int> kunciPerangkatBaru() =>
    List<int>.generate(_panjangKunci, (_) => _acak.nextInt(256));

/// Kunci pemulihan baru (ditampilkan sekali ke pengguna sebagai kode pulih).
List<int> kunciRecoveryBaru() =>
    List<int>.generate(_panjangKunci, (_) => _acak.nextInt(256));

List<int> _nonceAcak() =>
    List<int>.generate(_panjangNonce, (_) => _acak.nextInt(256));

/// AES-256-GCM. `null` = kunci/tag tidak cocok atau data rusak.
Uint8List? _gcm(List<int> kunci, List<int> nonce, List<int> masukan) {
  try {
    final cipher = GCMBlockCipher(AESEngine())
      ..init(
        true,
        AEADParameters(
          KeyParameter(Uint8List.fromList(kunci)),
          128,
          Uint8List.fromList(nonce),
          Uint8List(0),
        ),
      );
    return cipher.process(Uint8List.fromList(masukan));
  } catch (_) {
    return null;
  }
}

Uint8List? _gcmBuka(List<int> kunci, List<int> nonce, List<int> masukan) {
  try {
    final cipher = GCMBlockCipher(AESEngine())
      ..init(
        false,
        AEADParameters(
          KeyParameter(Uint8List.fromList(kunci)),
          128,
          Uint8List.fromList(nonce),
          Uint8List(0),
        ),
      );
    return cipher.process(Uint8List.fromList(masukan));
  } catch (_) {
    return null;
  }
}

/// Bungkus MDEK memakai kunci 32 byte: `plop1:` + base64(nonce ‖ ciphertext ‖ tag).
///
/// [nonce] hanya untuk uji supaya hasil bisa diulang; produksi membiarkannya acak.
String bungkusMdek({
  required List<int> mdek,
  required List<int> kunci,
  List<int>? nonce,
}) {
  if (mdek.length != _panjangKunci) {
    throw ArgumentError('MDEK harus $_panjangKunci byte.');
  }
  if (kunci.length != _panjangKunci) {
    throw ArgumentError('Kunci pembungkus harus $_panjangKunci byte.');
  }
  final nonceDipakai = nonce ?? _nonceAcak();
  final keluaran = _gcm(kunci, nonceDipakai, mdek);
  if (keluaran == null) throw StateError('Gagal membungkus MDEK.');
  return '$awalanAmplopMdek${base64Encode(<int>[...nonceDipakai, ...keluaran])}';
}

/// Buka amplop MDEK. `null` = bukan amplop, kunci salah, atau rusak.
List<int>? bukaBungkusMdek({required String amplop, required List<int> kunci}) {
  if (!amplop.startsWith(awalanAmplopMdek)) return null;
  if (kunci.length != _panjangKunci) return null;
  List<int> mentah;
  try {
    mentah = base64Decode(amplop.substring(awalanAmplopMdek.length));
  } on FormatException {
    return null;
  }
  // Harus PERSIS nonce + 32 byte + tag. Panjang lain = amplop cacat.
  if (mentah.length != _panjangNonce + _panjangKunci + _panjangTag) return null;
  final nonce = mentah.sublist(0, _panjangNonce);
  final isi = mentah.sublist(_panjangNonce);
  final keluaran = _gcmBuka(kunci, nonce, isi);
  if (keluaran == null || keluaran.length != _panjangKunci) return null;
  return keluaran;
}

// --------------------------------------------------------------------------
// Kode pulih (recovery) — Crockford Base32 supaya bisa dibaca & ditulis manusia
// tanpa bingung huruf I/L/O vs angka 1/0.
// --------------------------------------------------------------------------

const String _abjadCrockford = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';
const int _panjangKode = 52; // 32 byte = 256 bit → 52 karakter (bit terakhir 4 bit cadangan)
const int _kelompokKode = 4;

/// Jumlah karakter pemeriksa di ujung kode pulih (Poin 4, keputusan Papi
/// 10 Okt 2026). Salah ketik satu huruf dulu baru ketahuan setelah gagal
/// membuka data ("kode tidak cocok"); sekarang ketahuan langsung.
const int _panjangKodeV2 = _panjangKode + 1;

/// Nilai pemeriksa: jumlah byte kunci modulo 32 → satu karakter Crockford.
int _pemeriksa(List<int> kunci) {
  var jumlah = 0;
  for (final b in kunci) {
    jumlah = (jumlah + b) % 32;
  }
  return jumlah;
}

/// Ubah kunci pemulihan menjadi kode pulih yang bisa dicatat pengguna:
/// 13 kelompok 4 karakter + 1 karakter pemeriksa, mis. `ABCD-EFGH-...-X`.
String kodeRecoveryDariKunci(List<int> kunci) {
  if (kunci.length != _panjangKunci) {
    throw ArgumentError('Kunci pemulihan harus $_panjangKunci byte.');
  }
  final bit = StringBuffer();
  for (final b in kunci) {
    bit.write(b.toRadixString(2).padLeft(8, '0'));
  }
  final karakter = StringBuffer();
  for (var i = 0; i < _panjangKode; i++) {
    final mulai = i * 5;
    var potongan = bit.toString().substring(
          mulai,
          mulai + 5 > bit.length ? bit.length : mulai + 5,
        );
    if (potongan.length < 5) potongan = potongan.padRight(5, '0');
    karakter.write(_abjadCrockford[int.parse(potongan, radix: 2)]);
  }
  karakter.write(_abjadCrockford[_pemeriksa(kunci)]);
  final teks = karakter.toString();
  final kelompok = <String>[];
  for (var i = 0; i < teks.length; i += _kelompokKode) {
    kelompok.add(teks.substring(
        i, i + _kelompokKode > teks.length ? teks.length : i + _kelompokKode));
  }
  return kelompok.join('-');
}

/// Baca kode pulih kembali menjadi kunci. `null` = kode tidak sah.
///
/// Toleran terhadap cara penulisan: huruf kecil, spasi, dan pemisah apa pun
/// diabaikan; `I`/`L` dibaca `1`, `O` dibaca `0` (kebiasaan salah tulis).
///
/// Menerima kode LAMA (52 karakter, tanpa pemeriksa) dan kode BARU (53
/// karakter). Kode 53 karakter dengan pemeriksa salah → ditolak lebih awal.
List<int>? kunciDariKodeRecovery(String kode) {
  final bersih = kode
      .toUpperCase()
      .replaceAll(RegExp(r'[^0-9A-Z]'), '')
      .replaceAll('I', '1')
      .replaceAll('L', '1')
      .replaceAll('O', '0');
  if (bersih.length != _panjangKode && bersih.length != _panjangKodeV2) {
    return null;
  }
  final inti = bersih.substring(0, _panjangKode);
  final bit = StringBuffer();
  for (final c in inti.split('')) {
    final nilai = _abjadCrockford.indexOf(c);
    if (nilai < 0) return null; // mis. huruf U — bukan bagian abjad
    bit.write(nilai.toRadixString(2).padLeft(5, '0'));
  }
  final semua = bit.toString().substring(0, 256);
  final keluaran = <int>[];
  for (var i = 0; i < 256; i += 8) {
    keluaran.add(int.parse(semua.substring(i, i + 8), radix: 2));
  }
  if (bersih.length == _panjangKodeV2) {
    final diperiksa = _abjadCrockford.indexOf(bersih.substring(_panjangKode));
    if (diperiksa < 0 || diperiksa != _pemeriksa(keluaran)) return null;
  }
  return keluaran;
}
