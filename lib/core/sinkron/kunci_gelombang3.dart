/// Gelombang 3 — penyiapan & pemulihan MDEK (orkestrasi HP ⇄ server).
///
/// Tiga keadaan yang ditangani, semuanya dilaporkan apa adanya ke pemanggil:
///
/// | Keadaan | Yang terjadi |
/// |---|---|
/// | Perangkat baru, akun baru | MDEK dibuat, amplop perangkat + amplop pemulihan dikirim, **kode pulih ditampilkan sekali** |
/// | Perangkat baru, akun lama | Perangkat **belum** punya amplop → minta **kode pulih**; tanpa kode itu data TIDAK bisa dibuka (gagal-tertutup) |
/// | Perangkat sudah pernah dipakai | MDEK dibuka dari brankas; tidak perlu jaringan |
///
/// Kunci disimpan di brankas Keystore (`lifeos/rahasia`), tidak pernah ikut sinkron.
library;

import 'dart:convert';

import '../akun/klien_akun.dart';
import '../platform/brankas_rahasia.dart';
import 'enkripsi_perangkat.dart';
import 'enkripsi_sinkron.dart' show kunciDataBaru;
import 'rotasi_kunci.dart';

/// Apa yang harus dilakukan pemanggil setelah [KunciGelombang3.siapkan].
enum StatusKunci {
  /// MDEK siap dipakai (dari brankas atau dibuka dengan amplop perangkat).
  siap,

  /// Perangkat ini belum punya amplop; butuh kode pulih dari pengguna.
  perluKodePulih,

  /// Kode pulih salah / amplop pemulihan tidak ada.
  pulihGagal,
}

class HasilKunci {
  const HasilKunci({
    required this.status,
    this.mdek,
    this.kodePulihBaru,
    this.pesan,
  });

  final StatusKunci status;
  final List<int>? mdek;

  /// Kode pulih yang WAJIB ditampilkan ke pengguna (hanya saat pertama dibuat).
  final String? kodePulihBaru;

  final String? pesan;
}

const String _jenisPerangkat = 'mdek-device';
const String _jenisPulih = 'mdek-recovery';

/// Server memakai KDF untuk amplop berbasis sandi; amplop kunci acak 32 byte
/// tidak memakai KDF — nilai ini ditulis supaya server tahu bedanya.
const String _kdfTanpaTurunan = 'tidak-ada';

class KunciGelombang3 {
  KunciGelombang3({
    required this.rahasia,
    required this.klien,
    required this.email,
    required this.deviceUid,
  });

  final PenyimpanRahasia rahasia;
  final KlienAkun klien;
  final String email;

  /// Id perangkat dari server (`/v1/auth/masuk` → `device_uid`).
  final String deviceUid;

  static String namaRahasiaPerangkat(String email) =>
      'sinkron.mdek.perangkat.${email.trim().toLowerCase()}';

  static String namaRahasiaPulih(String email) =>
      'sinkron.mdek.pulih.${email.trim().toLowerCase()}';

  static String namaRahasiaMdek(String email) =>
      'sinkron.mdek.utama.${email.trim().toLowerCase()}';

  /// Kunci data LAMA (sebelum rotasi terakhir). Dipakai sebagai jaring pengaman:
  /// kalau baris hasil putaran gagal terkirim, baris lama yang masih memakai
  /// kunci lama tetap bisa dibuka. (Temuan audit 10 Okt 2026.)
  static String namaRahasiaMdekLama(String email) =>
      'sinkron.mdek.lama.${email.trim().toLowerCase()}';

  /// Kunci data lama yang masih tersimpan (kalau ada) — untuk penyelamatan.
  Future<List<int>?> mdekLamaTersimpan() => _baca(namaRahasiaMdekLama(email));

  Future<List<int>?> _baca(String nama) async {
    final teks = await rahasia.baca(nama);
    if (teks == null || teks.isEmpty) return null;
    try {
      final kunci = _dariBase64(teks);
      return kunci != null && kunci.length == 32 ? kunci : null;
    } on FormatException {
      return null;
    }
  }

  /// Simpan/ambil kunci perangkat; dibuat sekali per HP.
  Future<List<int>> kunciPerangkat() async {
    final ada = await _baca(namaRahasiaPerangkat(email));
    if (ada != null) return ada;
    final baru = kunciPerangkatBaru();
    await rahasia.simpan(namaRahasiaPerangkat(email), _keBase64(baru));
    return baru;
  }

  Future<List<int>> _kunciPulih() async {
    final ada = await _baca(namaRahasiaPulih(email));
    if (ada != null) return ada;
    final baru = kunciRecoveryBaru();
    await rahasia.simpan(namaRahasiaPulih(email), _keBase64(baru));
    return baru;
  }

  Future<void> _simpanMdek(List<int> mdek) =>
      rahasia.simpan(namaRahasiaMdek(email), _keBase64(mdek));

  /// Kunci data yang sudah tersimpan di HP ini (tanpa jaringan).
  Future<List<int>?> mdekTersimpan() => _baca(namaRahasiaMdek(email));

  /// Siapkan kunci untuk perangkat ini.
  Future<HasilKunci> siapkan({required String token}) async {
    final tersimpan = await mdekTersimpan();
    if (tersimpan != null) {
      return HasilKunci(status: StatusKunci.siap, mdek: tersimpan);
    }

    final kunciHp = await kunciPerangkat();
    final daftar = await klien.ambilAmplopMdek(token: token);

    // 1. Amplop perangkat ini ada → buka dengan kunci Keystore (tanpa kode pulih).
    final milikSaya = daftar.firstWhere(
      (a) => a['jenis'] == _jenisPerangkat && a['perangkat_uid'] == deviceUid,
      orElse: () => const <String, dynamic>{},
    );
    if (milikSaya['amplop'] is String) {
      final mdek = bukaBungkusMdek(
        amplop: milikSaya['amplop'] as String,
        kunci: kunciHp,
      );
      if (mdek != null) {
        await _simpanMdek(mdek);
        return HasilKunci(status: StatusKunci.siap, mdek: mdek);
      }
      // Amplop ada tapi tidak bisa dibuka (kunci HP berubah / amplop rusak).
      return const HasilKunci(
        status: StatusKunci.perluKodePulih,
        pesan: 'Amplop perangkat tidak bisa dibuka di HP ini. '
            'Masukkan kode pulih untuk membuka data Anda.',
      );
    }

    // 2. Ada amplop pemulihan → akun sudah punya data. Jangan buat MDEK baru
    //    (MDEK baru = data lama tidak terbaca). Minta kode pulih.
    final adaAmplopPulih = daftar.any((a) => a['jenis'] == _jenisPulih);
    if (adaAmplopPulih) {
      return const HasilKunci(
        status: StatusKunci.perluKodePulih,
        pesan: 'HP ini belum terdaftar untuk data Anda. Masukkan kode pulih.',
      );
    }

    // 3. Perangkat pertama akun ini → MDEK benar-benar baru.
    final mdek = kunciDataBaru();
    final kunciPulih = await _kunciPulih();
    final kodePulih = kodeRecoveryDariKunci(kunciPulih);

    await klien.simpanAmplopMdek(
      token: token,
      uid: 'amplop-perangkat-$deviceUid',
      jenis: _jenisPerangkat,
      epoch: 1,
      perangkatUid: deviceUid,
      kdf: _kdfTanpaTurunan,
      algo: 'AES-256-GCM',
      nonce: '',
      amplop: bungkusMdek(mdek: mdek, kunci: kunciHp),
    );
    await klien.simpanAmplopMdek(
      token: token,
      uid: 'amplop-pulih-$deviceUid',
      jenis: _jenisPulih,
      epoch: 1,
      perangkatUid: deviceUid,
      kdf: 'kode-pulih',
      algo: 'AES-256-GCM',
      nonce: '',
      amplop: bungkusMdek(mdek: mdek, kunci: kunciPulih),
    );
    await _simpanMdek(mdek);
    return HasilKunci(
      status: StatusKunci.siap,
      mdek: mdek,
      kodePulihBaru: kodePulih,
      pesan: 'Catat kode pulih ini. Tanpa kode ini, data Anda tidak bisa '
          'dibuka di HP lain.',
    );
  }

  /// Pulihkan data di HP baru memakai kode pulih.
  Future<HasilKunci> pulihkanDenganKode({
    required String token,
    required String kode,
  }) async {
    final kunciPulih = kunciDariKodeRecovery(kode);
    if (kunciPulih == null) {
      return const HasilKunci(
        status: StatusKunci.pulihGagal,
        pesan: 'Kode pulih tidak sah. Periksa penulisannya.',
      );
    }
    final daftar = await klien.ambilAmplopMdek(token: token);
    // Pilih amplop pemulihan dengan EPOCH TERTINGGI. Temuan audit 10 Okt 2026:
    // dulu diambil yang pertama ditemukan, padahal tiap perangkat menulis amplop
    // pemulihan dengan uid sendiri — setelah rotasi, yang terambil bisa amplop
    // LAMA (epoch rendah) sehingga kode pulih yang benar pun ditolak.
    final amplopPulih = daftar
        .where((a) => a['jenis'] == _jenisPulih && a['amplop'] is String)
        .fold<Map<String, dynamic>>(const <String, dynamic>{}, (terbaik, a) {
      final e = a['epoch'];
      final t = terbaik['epoch'];
      if (terbaik.isEmpty) return a;
      if (e is int && (t is! int || e > t)) return a;
      return terbaik;
    });
    if (amplopPulih.isEmpty) {
      return const HasilKunci(
        status: StatusKunci.pulihGagal,
        pesan: 'Server tidak menyimpan amplop pemulihan untuk akun ini.',
      );
    }
    final mdek = bukaBungkusMdek(
      amplop: amplopPulih['amplop'] as String,
      kunci: kunciPulih,
    );
    if (mdek == null) {
      return const HasilKunci(
        status: StatusKunci.pulihGagal,
        pesan: 'Kode pulih tidak cocok dengan data di server.',
      );
    }

    // HP ini kini terdaftar sendiri; kunci pemulihan disimpan supaya rotasi
    // berikutnya bisa membungkus ulang tanpa meminta kode lagi.
    await rahasia.simpan(namaRahasiaPulih(email), _keBase64(kunciPulih));
    final kunciHp = await kunciPerangkat();
    await klien.simpanAmplopMdek(
      token: token,
      uid: 'amplop-perangkat-$deviceUid',
      jenis: _jenisPerangkat,
      epoch: 1,
      perangkatUid: deviceUid,
      kdf: _kdfTanpaTurunan,
      algo: 'AES-256-GCM',
      nonce: '',
      amplop: bungkusMdek(mdek: mdek, kunci: kunciHp),
    );
    await _simpanMdek(mdek);
    return HasilKunci(status: StatusKunci.siap, mdek: mdek);
  }

  /// Cabut perangkat lain lalu **putar MDEK** atas seluruh baris yang diberikan.
  ///
  /// Pemanggil menerima baris yang sudah disandikan ulang untuk dikirim ke
  /// server, dan WAJIB menyimpan MDEK baru di brankas sebelum mengirim.
  Future<HasilRotasiPerangkat> cabutDanPutar({
    required String token,
    required String deviceUidDicabut,
    required List<Map<String, Object?>> baris,
  }) async {
    final mdekLama = await mdekTersimpan();
    if (mdekLama == null) {
      throw AkunGagal('Kunci data belum dibuka di HP ini.');
    }

    await klien.cabutPerangkat(token: token, deviceUid: deviceUidDicabut);

    final mdekBaru = kunciDataBaru();
    final hasil = putarUlang(
      kunciLama: mdekLama,
      kunciBaru: mdekBaru,
      daftar: baris,
    );

    final epoch = await _epochBerikutnya(token);
    final kunciHp = await kunciPerangkat();
    final kunciPulih = await _kunciPulih();
    await klien.simpanAmplopMdek(
      token: token,
      uid: 'amplop-perangkat-$deviceUid',
      jenis: _jenisPerangkat,
      epoch: epoch,
      perangkatUid: deviceUid,
      kdf: _kdfTanpaTurunan,
      algo: 'AES-256-GCM',
      nonce: '',
      amplop: bungkusMdek(mdek: mdekBaru, kunci: kunciHp),
    );
    await klien.simpanAmplopMdek(
      token: token,
      uid: 'amplop-pulih-$deviceUid',
      jenis: _jenisPulih,
      epoch: epoch,
      perangkatUid: deviceUid,
      kdf: 'kode-pulih',
      algo: 'AES-256-GCM',
      nonce: '',
      amplop: bungkusMdek(mdek: mdekBaru, kunci: kunciPulih),
    );
    await rahasia.simpan(namaRahasiaMdekLama(email), _keBase64(mdekLama));
    await _simpanMdek(mdekBaru);

    return HasilRotasiPerangkat(
      baris: hasil.baris,
      berhasil: hasil.berhasil,
      gagal: hasil.gagal,
      epochBaru: epoch,
    );
  }

  Future<int> _epochBerikutnya(String token) async {
    final daftar = await klien.ambilAmplopMdek(token: token);
    var tertinggi = 0;
    for (final a in daftar) {
      final e = a['epoch'];
      if (e is int && e > tertinggi) tertinggi = e;
    }
    return tertinggi + 1;
  }

  static String _keBase64(List<int> kunci) => base64Encode(kunci);

  static List<int>? _dariBase64(String teks) {
    try {
      return base64Decode(teks);
    } on FormatException {
      return null;
    }
  }
}

/// Hasil pencabutan + rotasi.
class HasilRotasiPerangkat {
  const HasilRotasiPerangkat({
    required this.baris,
    required this.berhasil,
    required this.gagal,
    required this.epochBaru,
  });

  final List<Map<String, Object?>> baris;
  final int berhasil;
  final List<String> gagal;
  final int epochBaru;

  bool get bersih => gagal.isEmpty;
}
