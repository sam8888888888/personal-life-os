/// Uji penjaga — "baris sudah tidak ada" harus memberi pesan yang jelas,
/// bukan `Bad state: No element` (audit simpan, 12 Okt 2026).
///
/// Latar: beberapa jalur simpan menulis dulu lalu membaca ulang barisnya
/// dengan `.getSingle()`. Kalau barisnya sudah tidak ada di HP ini (mis. sudah
/// dihapus di perangkat lain lewat sinkron), pembacaan itu melempar StateError
/// mentah — layar bilang "gagal menyimpan" tanpa menjelaskan apa pun.
/// Sekarang jalur itu memakai `barisWajibAda(...)` → `GalatBasisData` dengan
/// kalimat yang bisa dibaca pengguna.
library;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_life_os/data/database/database.dart';
import 'package:personal_life_os/data/database/enkripsi_basisdata.dart';
import 'package:personal_life_os/data/repository/aksi_repository.dart';
import 'package:personal_life_os/data/repository/kebiasaan_repository.dart';
import 'package:personal_life_os/data/repository/pengetahuan_repository.dart';
import 'package:personal_life_os/data/repository/rencana_ibadah_repository.dart';
import 'package:personal_life_os/data/repository/tagihan_repository.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() async => db.close());

  Future<void> harusRamah(Future<Object?> Function() aksi) async {
    try {
      await aksi();
      fail('seharusnya melempar GalatBasisData (baris tidak ada)');
    } on GalatBasisData catch (e) {
      expect(e.pesan, contains('sudah tidak ada'),
          reason: 'pesan harus menjelaskan keadaan, bukan kode SQL');
    } catch (e) {
      fail('galat salah jenis: $e (harus GalatBasisData yang ramah)');
    }
  }

  test('tagihan: tandai lunas pada baris yang sudah tidak ada → pesan ramah',
      () async {
    await harusRamah(() => TagihanRepository(db).tandaiLunas(999999));
  });

  test('kebiasaan: simpan (ubah) pada baris yang sudah tidak ada → pesan ramah',
      () async {
    await harusRamah(
        () => KebiasaanRepository(db).simpan(id: 999999, nama: 'Uji'));
  });

  test('aksi: simpan tujuan (ubah) pada baris yang sudah tidak ada → pesan ramah',
      () async {
    await harusRamah(
        () => AksiRepository(db).simpanTujuan(id: 999999, nama: 'Uji'));
  });

  test('lampiran catatan: pastikanUidCatatan pada id yang sudah tidak ada → pesan ramah',
      () async {
    await harusRamah(() => PengetahuanRepository(db).pastikanUidCatatan(999999));
  });

  test('kartu ulangan: jawabKartu pada kartu yang sudah tidak ada → pesan ramah',
      () async {
    await harusRamah(
        () => PengetahuanRepository(db).jawabKartu(999999, benar: true));
  });

  test('bacaan: majukanHalaman pada bacaan yang sudah tidak ada → pesan ramah',
      () async {
    await harusRamah(() => PengetahuanRepository(db).majukanHalaman(999999, 3));
  });

  test('rencana ibadah: tambahDana pada rencana yang sudah tidak ada → pesan ramah',
      () async {
    await harusRamah(() => RencanaIbadahRepository(db).tambahDana(999999, 5000));
  });

  test('tagihan: duplikat pada tagihan yang sudah tidak ada → pesan ramah',
      () async {
    await harusRamah(() => TagihanRepository(db).duplikat(999999));
  });

  test('jalur simpan BARU tetap bekerja seperti biasa', () async {
    final tagihan = await TagihanRepository(db).tambah(
      TagihanCompanion.insert(
        nama: 'Listrik',
        jatuhTempo: DateTime(2026, 10, 25),
      ),
    );
    expect(tagihan.nama, 'Listrik');

    final kebiasaan =
        await KebiasaanRepository(db).simpan(nama: 'Minum air');
    expect(kebiasaan.nama, 'Minum air');

    final tujuan = await AksiRepository(db).simpanTujuan(nama: 'Uji baru');
    expect(tujuan.nama, 'Uji baru');
  });
}
