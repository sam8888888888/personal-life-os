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

import '../utils/bahasa.dart';

import 'dart:convert';

import '../akun/klien_akun.dart';
import '../platform/brankas_rahasia.dart';
import 'enkripsi_perangkat.dart';
import 'enkripsi_sinkron.dart' show kunciDataBaru;
import 'kunci_sinkron.dart';
import 'pembungkus_perangkat.dart';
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

/// Amplop perangkat ini yang dibungkus perangkat LAIN (Poin 1, 10 Okt 2026).
const String _jenisPerangkatLain = 'mdek-device-lain';
const String _jenisPulih = 'mdek-recovery';

/// Penanda KDF untuk amplop hasil ECDH P-256 + HKDF-SHA256.
const String _kdfP256 = 'p256-hkdf-sha256';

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

  /// Nomor putaran (epoch) kunci yang dipegang HP ini.
  static String namaRahasiaEpoch(String email) =>
      'sinkron.mdek.epoch.${email.trim().toLowerCase()}';

  /// Belum tercatat = 1 (belum pernah diputar).
  Future<int> epochTersimpan() async =>
      int.tryParse(await rahasia.baca(namaRahasiaEpoch(email)) ?? '') ?? 1;

  Future<void> _simpanEpoch(int epoch) =>
      rahasia.simpan(namaRahasiaEpoch(email), '$epoch');

  /// Penanda putaran = amplop PEMULIHAN (selalu ditulis saat memutar). Amplop
  /// perangkat tidak dihitung, supaya satu amplop rusak tidak mengunci HP.
  static int _epochTertinggi(List<Map<String, dynamic>> daftar) {
    var tertinggi = 0;
    for (final a in daftar.where((a) => a['jenis'] == _jenisPulih)) {
      final e = a['epoch'];
      if (e is int && e > tertinggi) tertinggi = e;
    }
    return tertinggi;
  }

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

  /// Nama rahasia kunci pembungkus privat (Poin 1, 10 Okt 2026).
  static String namaRahasiaPembungkus(String email) =>
      'sinkron.pembungkus.privat.${email.trim().toLowerCase()}';

  /// Pasangan kunci pembungkus perangkat ini: privat tinggal di brankas
  /// Keystore, publik diserahkan ke server (bukan rahasia).
  Future<KunciPembungkus> kunciPembungkus() async {
    final tersimpan = await _baca(namaRahasiaPembungkus(email));
    if (tersimpan != null) {
      final ada = KunciPembungkus.dariPrivatBytes(tersimpan);
      if (ada != null) return ada;
    }
    final baru = KunciPembungkus.baru();
    await rahasia.simpan(namaRahasiaPembungkus(email), _keBase64(baru.privatBytes));
    return baru;
  }

  /// Serahkan kunci pembungkus publik ke server. Gagal di sini BUKAN kesalahan
  /// fatal: artinya hanya perangkat ini belum bisa dilayani rotasi otomatis
  /// (masih bisa lewat kode pulih). Dilaporkan apa adanya.
  Future<bool> daftarkanPembungkus(String token) async {
    try {
      final k = await kunciPembungkus();
      await klien.simpanKunciPembungkus(token: token, kunciPublik: k.publikTeks);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Buka amplop MDEK milik perangkat ini.
  ///
  /// Kandidat diurut dari epoch TERTINGGI, dan setiap kandidat dicoba:
  /// 1. dengan kunci Keystore perangkat ini, lalu
  /// 2. kalau ada kunci publik pengirim, dengan kunci hasil ECDH (amplop yang
  ///    dibungkus perangkat lain saat rotasi).
  ///
  /// Amplop yang tidak bisa dibuka TIDAK menggagalkan kandidat lain — jadi
  /// amplop rusak (mis. ditulis pihak lain) tidak bisa mengunci pengguna.
  Future<({List<int> mdek, int epoch})?> _bukaAmplopMilikSaya(
      List<Map<String, dynamic>> daftar, List<int> kunciHp) async {
    final kandidat = daftar
        .where((a) =>
            a['perangkat_uid'] == deviceUid &&
            (a['jenis'] == _jenisPerangkat || a['jenis'] == _jenisPerangkatLain) &&
            a['amplop'] is String)
        .toList()
      ..sort((x, y) => ((y['epoch'] as int?) ?? 0).compareTo((x['epoch'] as int?) ?? 0));
    KunciPembungkus? punyaku;
    for (final a in kandidat) {
      final amplop = a['amplop'] as String;
      final langsung = bukaBungkusMdek(amplop: amplop, kunci: kunciHp);
      final epoch = (a['epoch'] as int?) ?? 1;
      if (langsung != null) return (mdek: langsung, epoch: epoch);
      final nonce = a['nonce'];
      if (nonce is! String || nonce.isEmpty) continue;
      final pengirim = kunciPublikDariTeks(nonce);
      if (pengirim == null) continue;
      punyaku ??= await kunciPembungkus();
      final kunci = kunciBungkus(privat: punyaku.privat, publikLawan: pengirim);
      if (kunci == null) continue;
      final viaEcdh = bukaBungkusMdek(amplop: amplop, kunci: kunci);
      bersihkanKunci(kunci); // jangan tinggalkan kunci turunan di memori
      if (viaEcdh != null) return (mdek: viaEcdh, epoch: epoch);
    }
    return null;
  }

  /// Bungkus MDEK baru untuk SEMUA perangkat lain yang masih terdaftar.
  ///
  /// Inilah inti Poin 1 (keputusan Anda 10 Okt 2026): dulu perangkat lain
  /// dipaksa memakai kode pulih setelah rotasi karena kuncinya tidak dikenal.
  Future<({int dilayani, List<String> gagal})> _bungkusUntukPerangkatLain({
    required String token,
    required List<int> mdekBaru,
    required int epoch,
  }) async {
    final gagal = <String>[];
    var dilayani = 0;
    final punyaku = await kunciPembungkus();
    List<Map<String, dynamic>> daftar;
    try {
      daftar = await klien.daftarPerangkat(token: token);
    } catch (e) {
      return (dilayani: 0, gagal: ['daftar perangkat tidak terbaca: $e']);
    }
    for (final p in daftar) {
      final uid = p['uid'];
      if (uid is! String || uid == deviceUid) continue;
      if (p['dicabut_pada'] != null) continue;
      final nama = (p['nama'] as String?) ?? uid;
      final pubTeks = p['kunci_publik'];
      final publik = pubTeks is String ? kunciPublikDariTeks(pubTeks) : null;
      if (publik == null) {
        gagal.add('$nama: belum menyerahkan kunci pembungkus');
        continue;
      }
      final kunci = kunciBungkus(privat: punyaku.privat, publikLawan: publik);
      if (kunci == null) {
        gagal.add('$nama: kunci pembungkus tidak sah');
        continue;
      }
      try {
        final amplopBaru = bungkusMdek(mdek: mdekBaru, kunci: kunci);
        bersihkanKunci(kunci); // jangan tinggalkan kunci turunan di memori
        await klien.simpanAmplopMdek(
          token: token,
          uid: 'amplop-perangkat-$uid',
          jenis: _jenisPerangkatLain,
          epoch: epoch,
          perangkatUid: uid,
          kdf: _kdfP256,
          algo: 'AES-256-GCM',
          nonce: punyaku.publikTeks,
          amplop: amplopBaru,
        );
        dilayani++;
      } catch (e) {
        gagal.add('$nama: gagal dikirim ($e)');
      }
    }
    return (dilayani: dilayani, gagal: gagal);
  }

  /// Kunci data yang sudah tersimpan di HP ini (tanpa jaringan).
  Future<List<int>?> mdekTersimpan() => _baca(namaRahasiaMdek(email));

  /// Siapkan kunci untuk perangkat ini.
  Future<HasilKunci> siapkan({required String token}) async {
    final tersimpan = await mdekTersimpan();
    if (tersimpan != null) {
      return HasilKunci(status: StatusKunci.siap, mdek: tersimpan);
    }

    final kunciHp = await kunciPerangkat();
    // Serahkan kunci pembungkus publik perangkat ini (kalau gagal, rotasi
    // otomatis nanti melaporkannya; pemulihan lewat kode pulih tetap jalan).
    await daftarkanPembungkus(token);
    final daftar = await klien.ambilAmplopMdek(token: token);

    // 1. Amplop perangkat ini ada → buka (kunci Keystore sendiri, atau hasil
    //    ECDH kalau amplopnya dibungkus perangkat lain saat rotasi).
    final mdekMilikSaya = await _bukaAmplopMilikSaya(daftar, kunciHp);
    // Amplop yang lebih lama dari putaran terbaru tidak dipakai.
    if (mdekMilikSaya != null &&
        mdekMilikSaya.epoch >= _epochTertinggi(daftar)) {
      await _simpanMdek(mdekMilikSaya.mdek);
      await _simpanEpoch(mdekMilikSaya.epoch);
      return HasilKunci(status: StatusKunci.siap, mdek: mdekMilikSaya.mdek);
    }
    final adaAmplopMilikSaya = daftar.any((a) =>
        a['perangkat_uid'] == deviceUid &&
        (a['jenis'] == _jenisPerangkat || a['jenis'] == _jenisPerangkatLain));
    if (adaAmplopMilikSaya) {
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
      return HasilKunci(
        status: StatusKunci.perluKodePulih,
        pesan: tr('HP ini belum terdaftar untuk data Anda. Masukkan kode pulih.'),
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

  /// Periksa apakah kunci sudah diputar dari HP lain, lalu ambil yang baru.
  ///
  /// `null` = tidak ada yang perlu dilakukan (belum ada kunci dan belum pernah
  /// diputar, atau server belum punya layanan amplop).
  Future<HasilKunci?> segarkan({required String token}) async {
    final List<Map<String, dynamic>> daftar;
    try {
      daftar = await klien.ambilAmplopMdek(token: token);
    } on AkunGagal catch (e) {
      if (e.kode == 404) return null;
      rethrow;
    }
    const perluKode = HasilKunci(
      status: StatusKunci.perluKodePulih,
      pesan: 'Kunci data sudah diputar dari HP lain. Keluar lalu Masuk lagi, '
          'kemudian masukkan kode pulih.',
    );
    final tertinggi = _epochTertinggi(daftar);
    final tersimpan = await mdekTersimpan();
    if (tersimpan == null) return tertinggi > 1 ? perluKode : null;

    // HP yang masuk sebelum ada pembungkus kunci ikut didaftarkan di sini.
    await daftarkanPembungkus(token);
    if (tertinggi <= await epochTersimpan()) {
      return HasilKunci(status: StatusKunci.siap, mdek: tersimpan);
    }
    final baru = await _bukaAmplopMilikSaya(daftar, await kunciPerangkat());
    if (baru == null || baru.epoch < tertinggi) return perluKode;
    await rahasia.simpan(namaRahasiaMdekLama(email), _keBase64(tersimpan));
    await _simpanMdek(baru.mdek);
    await _simpanEpoch(baru.epoch);
    return HasilKunci(status: StatusKunci.siap, mdek: baru.mdek);
  }

  /// Kunci yang WAJIB dipakai mesin sinkron saat ini.
  ///
  /// Sebelum pernah diputar: kunci sinkron lama. Sesudah diputar: MDEK terbaru,
  /// yang sekaligus disalin ke tempat kunci sinkron.
  Future<List<int>?> kunciDataSinkron({
    required KunciSinkron sinkron,
    required String token,
  }) async {
    final segar = await segarkan(token: token);
    if (segar != null && segar.status != StatusKunci.siap) {
      throw AkunGagal(segar.pesan!);
    }
    return samakanKunciSinkron(sinkron);
  }

  /// Salin MDEK hasil putaran ke kunci sinkron (tanpa jaringan).
  Future<List<int>?> samakanKunciSinkron(KunciSinkron sinkron) async {
    final mdek = await mdekTersimpan();
    if (mdek == null || await epochTersimpan() <= 1) {
      return sinkron.kunciTersimpan(email);
    }
    await sinkron.simpanKunci(email, mdek);
    return mdek;
  }

  /// Pulihkan data di HP baru memakai kode pulih.
  Future<HasilKunci> pulihkanDenganKode({
    required String token,
    required String kode,
  }) async {
    final kunciPulih = kunciDariKodeRecovery(kode);
    if (kunciPulih == null) {
      return HasilKunci(
        status: StatusKunci.pulihGagal,
        pesan: tr('Kode pulih tidak sah. Periksa penulisannya.'),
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
      return HasilKunci(
        status: StatusKunci.pulihGagal,
        pesan: tr('Server tidak menyimpan amplop pemulihan untuk akun ini.'),
      );
    }
    final mdek = bukaBungkusMdek(
      amplop: amplopPulih['amplop'] as String,
      kunci: kunciPulih,
    );
    if (mdek == null) {
      return HasilKunci(
        status: StatusKunci.pulihGagal,
        pesan: tr('Kode pulih tidak cocok dengan data di server.'),
      );
    }

    // HP ini kini terdaftar sendiri; kunci pemulihan disimpan supaya rotasi
    // berikutnya bisa membungkus ulang tanpa meminta kode lagi.
    await rahasia.simpan(namaRahasiaPulih(email), _keBase64(kunciPulih));
    final kunciHp = await kunciPerangkat();
    final epoch = (amplopPulih['epoch'] as int?) ?? 1;
    await klien.simpanAmplopMdek(
      token: token,
      uid: 'amplop-perangkat-$deviceUid',
      jenis: _jenisPerangkat,
      epoch: epoch,
      perangkatUid: deviceUid,
      kdf: _kdfTanpaTurunan,
      algo: 'AES-256-GCM',
      nonce: '',
      amplop: bungkusMdek(mdek: mdek, kunci: kunciHp),
    );
    await _simpanMdek(mdek);
    await _simpanEpoch(epoch);
    // Perangkat ini sekarang punya kunci pembungkus sendiri → rotasi berikutnya
    // bisa melayaninya tanpa kode pulih (Poin 1, 10 Okt 2026).
    await daftarkanPembungkus(token);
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
    await _simpanEpoch(epoch);

    // Poin 1 (keputusan Anda 10 Okt 2026): layani perangkat LAIN yang masih
    // terdaftar supaya mereka tidak dipaksa memakai kode pulih. Kegagalan per
    // perangkat dilaporkan apa adanya (tidak disembunyikan).
    await daftarkanPembungkus(token);
    final lain = await _bungkusUntukPerangkatLain(
        token: token, mdekBaru: mdekBaru, epoch: epoch);

    return HasilRotasiPerangkat(
      baris: hasil.baris,
      berhasil: hasil.berhasil,
      gagal: hasil.gagal,
      epochBaru: epoch,
      perangkatDilayani: lain.dilayani,
      perangkatGagal: lain.gagal,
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
    this.perangkatDilayani = 0,
    this.perangkatGagal = const [],
  });

  final List<Map<String, Object?>> baris;
  final int berhasil;
  final List<String> gagal;
  final int epochBaru;

  /// Jumlah perangkat LAIN yang berhasil dilayani amplop MDEK baru (Poin 1).
  final int perangkatDilayani;

  /// Perangkat lain yang TIDAK berhasil dilayani, beserta alasannya.
  final List<String> perangkatGagal;

  bool get bersih => gagal.isEmpty;
}
