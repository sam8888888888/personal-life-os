/// Jemhatan baca Health Connect (langkah, detak jantung, tidur).
///
/// Sifatnya HANYA MEMBACA: tidak ada perintah tulis ke Health Connect. Semua
/// penguraian data mentah dari kanal Android dilakukan fungsi murni di berkas
/// ini supaya bisa diuji tanpa HP.
library;

import 'package:flutter/services.dart';

const MethodChannel kanalKesehatan = MethodChannel('lifeos/kesehatan');

/// Kode status Health Connect (sama dengan `HealthConnectClient.getSdkStatus`).
const int hcTidakTersedia = 1;
const int hcPerluPerbarui = 2;
const int hcTersedia = 3;

class StatusKesehatan {
  const StatusKesehatan({required this.kode, required this.tersedia});

  final int kode;
  final bool tersedia;

  /// Alasan yang bisa ditampilkan ke pengguna; null = siap dipakai.
  String? get alasan {
    if (tersedia) return null;
    if (kode == hcPerluPerbarui) return 'perlu_perbarui';
    if (kode == hcTidakTersedia) return 'tidak_ada';
    return 'tidak_diketahui';
  }
}

class BacaanLangkah {
  const BacaanLangkah({required this.tanggal, required this.jumlah});

  final DateTime tanggal;
  final int jumlah;
}

class BacaanDetak {
  const BacaanDetak({required this.tanggal, required this.rerata});

  final DateTime tanggal;
  final double rerata;
}

class SesiTidur {
  const SesiTidur({
    required this.tanggal,
    required this.mulai,
    required this.selesai,
  });

  /// Hari bangun (tanggal lokal).
  final DateTime tanggal;
  final DateTime mulai;
  final DateTime selesai;

  int get durasiMenit => selesai.difference(mulai).inMinutes;
}

class HasilBacaKesehatan {
  const HasilBacaKesehatan({
    required this.tersedia,
    this.langkah = const <BacaanLangkah>[],
    this.detak = const <BacaanDetak>[],
    this.tidur = const <SesiTidur>[],
  });

  final bool tersedia;
  final List<BacaanLangkah> langkah;
  final List<BacaanDetak> detak;
  final List<SesiTidur> tidur;

  bool get kosong => langkah.isEmpty && detak.isEmpty && tidur.isEmpty;
}

/// "2026-10-12" → DateTime lokal tengah malam; null bila bentuknya salah.
DateTime? tanggalDariTeks(Object? teks) {
  if (teks is! String) return null;
  final bagian = teks.split('-');
  if (bagian.length != 3) return null;
  final t = int.tryParse(bagian[0]);
  final b = int.tryParse(bagian[1]);
  final h = int.tryParse(bagian[2]);
  if (t == null || b == null || h == null) return null;
  if (b < 1 || b > 12 || h < 1 || h > 31) return null;
  return DateTime(t, b, h);
}

double? _angka(Object? v) {
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v);
  return null;
}

int? _bulat(Object? v) {
  if (v is int) return v;
  if (v is num) return v.round();
  if (v is String) return int.tryParse(v) ?? double.tryParse(v)?.round();
  return null;
}

/// Uraikan balasan kanal Android menjadi objek Dart. Baris rusak dilewati,
/// tidak pernah dikarang.
HasilBacaKesehatan uraikanHasilBaca(Object? mentah) {
  if (mentah is! Map) {
    return const HasilBacaKesehatan(tersedia: false);
  }
  final tersedia = mentah['tersedia'] == true;

  final langkah = <BacaanLangkah>[];
  final mentahLangkah = mentah['langkah'];
  if (mentahLangkah is List) {
    for (final baris in mentahLangkah) {
      if (baris is! Map) continue;
      final tgl = tanggalDariTeks(baris['tanggal']);
      final jumlah = _bulat(baris['jumlah']);
      if (tgl == null || jumlah == null || jumlah <= 0) continue;
      langkah.add(BacaanLangkah(tanggal: tgl, jumlah: jumlah));
    }
  }

  final detak = <BacaanDetak>[];
  final mentahDetak = mentah['detak'];
  if (mentahDetak is List) {
    for (final baris in mentahDetak) {
      if (baris is! Map) continue;
      final tgl = tanggalDariTeks(baris['tanggal']);
      final rerata = _angka(baris['rerata']);
      if (tgl == null || rerata == null || rerata <= 0) continue;
      detak.add(BacaanDetak(tanggal: tgl, rerata: rerata));
    }
  }

  final tidur = <SesiTidur>[];
  final mentahTidur = mentah['tidur'];
  if (mentahTidur is List) {
    for (final baris in mentahTidur) {
      if (baris is! Map) continue;
      final tgl = tanggalDariTeks(baris['tanggal']);
      final mulai = _bulat(baris['mulai']);
      final selesai = _bulat(baris['selesai']);
      if (tgl == null || mulai == null || selesai == null) continue;
      if (selesai <= mulai) continue;
      tidur.add(SesiTidur(
        tanggal: tgl,
        mulai: DateTime.fromMillisecondsSinceEpoch(mulai),
        selesai: DateTime.fromMillisecondsSinceEpoch(selesai),
      ));
    }
  }

  langkah.sort((a, b) => a.tanggal.compareTo(b.tanggal));
  detak.sort((a, b) => a.tanggal.compareTo(b.tanggal));
  tidur.sort((a, b) => a.tanggal.compareTo(b.tanggal));
  return HasilBacaKesehatan(
    tersedia: tersedia,
    langkah: langkah,
    detak: detak,
    tidur: tidur,
  );
}

/// Penanda baris hasil impor: `hc_langkah_20261012`.
String uidImpor(String jenis, DateTime tanggal) {
  String dua(int n) => n.toString().padLeft(2, '0');
  return 'hc_${jenis}_${tanggal.year}${dua(tanggal.month)}${dua(tanggal.day)}';
}

/// Kelas pemanggil kanal (bisa diganti tiruan saat uji).
class HealthConnect {
  const HealthConnect();

  Future<StatusKesehatan> status() async {
    final peta = await kanalKesehatan.invokeMethod<Object?>('status');
    if (peta is! Map) {
      return const StatusKesehatan(kode: 0, tersedia: false);
    }
    return StatusKesehatan(
      kode: _bulat(peta['kode']) ?? 0,
      tersedia: peta['tersedia'] == true,
    );
  }

  Future<List<String>> izinDiberikan() async {
    final daftar = await kanalKesehatan.invokeMethod<Object?>('izinDiberikan');
    if (daftar is! List) return const <String>[];
    return daftar.whereType<String>().toList();
  }

  Future<List<String>> mintaIzin() async {
    final daftar = await kanalKesehatan.invokeMethod<Object?>('mintaIzin');
    if (daftar is! List) return const <String>[];
    return daftar.whereType<String>().toList();
  }

  Future<HasilBacaKesehatan> baca({
    required DateTime sejak,
    required DateTime sampai,
  }) async {
    final mentah = await kanalKesehatan.invokeMethod<Object?>('baca', <String, Object>{
      'sejak': sejak.millisecondsSinceEpoch,
      'sampai': sampai.millisecondsSinceEpoch,
    });
    return uraikanHasilBaca(mentah);
  }
}
