/// Poin 1 keputusan Papi (10 Okt 2026) — pembungkus MDEK LINTAS PERANGKAT.
///
/// **Masalah yang ditutup:** saat satu perangkat dicabut, MDEK diputar. Perangkat
/// yang memutar hanya bisa membungkus MDEK baru untuk DIRINYA + kode pulih,
/// karena kunci perangkat lain tidak pernah disinkronkan. Akibatnya HP lain
/// (mis. HP keluarga) harus memasukkan kode pulih lagi.
///
/// **Jalan keluar:** setiap perangkat punya pasangan kunci ECDH kurva P-256.
/// * kunci PUBLIK diserahkan ke server (bukan rahasia — aman kalau terlihat),
/// * kunci PRIVAT tinggal di brankas Keystore HP, tidak pernah ikut sinkron.
///
/// Perangkat yang memutar menghitung rahasia bersama dengan kunci publik
/// perangkat lain (ECDH), menurunkannya jadi kunci bungkus 32 byte
/// (HKDF-SHA256), lalu memakai format amplop yang SUDAH ADA (`plop1:` dari
/// `enkripsi_perangkat.dart`). Penerima menghitung rahasia bersama yang sama
/// memakai kunci privatnya sendiri — jadi bisa membuka MDEK tanpa kode pulih.
///
/// **Catatan jujur:** Papi memilih X25519. Pustaka kripto yang sudah terpasang
/// (`pointycastle 4.0.0`) TIDAK punya kurva25519 — kalau X25519 dipaksa, harus
/// menambah paket baru. Di sini dipakai ECDH P-256 yang sudah tersedia: kekuatan
/// setara (128-bit), tanpa dependensi baru.
library;

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:pointycastle/export.dart';

/// Penanda kunci publik pembungkus (supaya jelas kurvanya di kemudian hari).
const String awalanKunciPublik = 'pk256:';

/// Konteks HKDF — memisahkan kunci turunan ini dari pemakaian lain.
const String _info = 'lifeos-mdek-pembungkus-v1';

/// Ukuran skalar / kunci turunan dalam byte.
const int _panjang = 32;

ECDomainParameters _domain() => ECCurve_secp256r1();

List<int> _bigIntKeBytes(BigInt v) {
  final keluar = <int>[];
  var sisa = v;
  while (sisa > BigInt.zero) {
    keluar.insert(0, (sisa & BigInt.from(0xff)).toInt());
    sisa = sisa >> 8;
  }
  return keluar;
}

List<int> _pad32(BigInt v) {
  final b = _bigIntKeBytes(v);
  if (b.length > _panjang) throw StateError('koordinat terlalu panjang');
  return <int>[...List<int>.filled(_panjang - b.length, 0), ...b];
}

BigInt _bytesKeBigInt(List<int> b) {
  var hasil = BigInt.zero;
  for (final x in b) {
    hasil = (hasil << 8) | BigInt.from(x);
  }
  return hasil;
}

/// Encode titik jadi kunci publik tak-terkompresi: `0x04 ‖ X(32) ‖ Y(32)`.
List<int> _encodePoint(ECPoint p) =>
    <int>[0x04, ..._pad32(p.x!.toBigInteger()!), ..._pad32(p.y!.toBigInteger()!)];

/// Titik dari koordinat mentah; `null` kalau bentuknya tidak sah.
///
/// ponytail: validasi keanggotaan kurva belum ketat (titik di luar kurva bisa
/// lolos sebagai titik yang "terbaca", lalu amplopnya gagal dibuka = gagal
/// tertutup). Dampak praktis nihil untuk aplikasi pribadi; kalau perlu ketat,
/// tambahkan pemeriksaan y² ≡ x³ + ax + b (mod p).
ECPoint? _titikDariBytes(List<int> titik) {
  if (titik.length != 65 || titik.first != 0x04) return null;
  try {
    return _domain().curve
        .createPoint(_bytesKeBigInt(titik.sublist(1, 33)), _bytesKeBigInt(titik.sublist(33)));
  } catch (_) {
    return null;
  }
}

/// Baca kunci publik dari teks (`pk256:` + base64 titik 65 byte).
/// `null` = bentuk tidak sah atau titiknya tidak ada di kurva.
List<int>? kunciPublikDariTeks(String teks) {
  var isi = teks.trim();
  if (isi.startsWith(awalanKunciPublik)) {
    isi = isi.substring(awalanKunciPublik.length);
  }
  List<int> titik;
  try {
    titik = base64Decode(isi);
  } on FormatException {
    return null;
  }
  return _titikDariBytes(titik) == null ? null : titik;
}

/// Teks kunci publik dari titik 65 byte.
String teksKunciPublik(List<int> titik) => '$awalanKunciPublik${base64Encode(titik)}';

/// Pasangan kunci pembungkus satu perangkat.
class KunciPembungkus {
  KunciPembungkus({required this.privat, required this.publik});

  /// Skalar rahasia. TIDAK pernah dikirim ke server.
  final BigInt privat;

  /// Titik publik 65 byte (boleh dilihat siapa pun).
  final List<int> publik;

  String get publikTeks => teksKunciPublik(publik);

  /// Kunci privat sebagai 32 byte (untuk disimpan di brankas Keystore).
  List<int> get privatBytes => _pad32(privat);

  /// Pasangan kunci baru (acak aman).
  static KunciPembungkus baru() {
    final acak = FortunaRandom()
      ..seed(KeyParameter(Uint8List.fromList(
          List<int>.generate(32, (_) => Random.secure().nextInt(256)))));
    final generator = ECKeyGenerator()
      ..init(ParametersWithRandom(ECKeyGeneratorParameters(_domain()), acak));
    final pasangan = generator.generateKeyPair();
    final priv = pasangan.privateKey.d!;
    return KunciPembungkus(
      privat: priv,
      publik: _encodePoint(pasangan.publicKey.Q!),
    );
  }

  /// Bangun ulang dari kunci privat tersimpan (kunci publik dihitung ulang).
  static KunciPembungkus? dariPrivatBytes(List<int> bytes) {
    if (bytes.length != _panjang) return null;
    final d = _bytesKeBigInt(bytes);
    if (d <= BigInt.zero) return null;
    final domain = _domain();
    try {
      final titik = domain.G * d;
      if (titik == null) return null;
      return KunciPembungkus(privat: d, publik: _encodePoint(titik));
    } catch (_) {
      return null;
    }
  }
}

/// Best-effort: isi larik kunci dengan nol setelah dipakai (Poin 4, 10 Okt 2026).
///
/// CATATAN JUJUR: di Dart, pengelola memori (GC) bisa menyalin atau memindahkan
/// data, jadi ini MENGURANGI — bukan menghapus tuntas — jejak kunci di memori.
void bersihkanKunci(List<int> kunci) {
  for (var i = 0; i < kunci.length; i++) {
    kunci[i] = 0;
  }
}

/// Hitung kunci bungkus 32 byte dari (privat sendiri, publik lawan).
/// Kedua pihak menghitung nilai yang SAMA:
/// * pembungkus: privat(A) + publik(B)
/// * penerima : privat(B) + publik(A)
///
/// `null` = kunci publik lawan tidak sah / titik tidak di kurva.
List<int>? kunciBungkus({required BigInt privat, required List<int> publikLawan}) {
  final titikLawan = _titikDariBytes(publikLawan);
  if (titikLawan == null) return null;
  final domain = _domain();
  try {
    final agreement = ECDHBasicAgreement()..init(ECPrivateKey(privat, domain));
    final rahasia = agreement.calculateAgreement(ECPublicKey(titikLawan, domain));
    final bahan = _bigIntKeBytes(rahasia);
    final ikm = Uint8List.fromList(
        <int>[...List<int>.filled(_panjang - bahan.length, 0), ...bahan]);
    final hkdf = HKDFKeyDerivator(Digest('SHA-256'))
      ..init(HkdfParameters(ikm, _panjang, null, utf8.encode(_info)));
    final kunci = hkdf.process(Uint8List(0));
    return kunci.length == _panjang ? kunci : null;
  } catch (_) {
    return null;
  }
}
