/// AUDIT SIMPAN & HAPUS (12 Jan 2027).
///
/// Tiga lapis bukti:
/// 1. Semua 28 method `hapus*` repository yang belum pernah dipanggil uji
///    dijalankan dengan id yang tidak ada → harus selesai tanpa galat
///    (SQL & nama kolom benar).
/// 2. Siklus NYATA simpan → ada di basis data → hapus → hilang, untuk
///    Tidur, Suasana Hati, dan Puasa (data layer).
/// 3. Hapus dari LAYAR (tekan tombol hapus di layar Tidur) benar-benar
///    menghilangkan barisnya dari basis data.
library;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_life_os/app_router.dart';
import 'package:personal_life_os/core/keluarga/sub_akses.dart';
import 'package:personal_life_os/core/providers/app_providers.dart';
import 'package:personal_life_os/core/theme/app_tema.dart';
import 'package:personal_life_os/data/database/database.dart';
import 'package:personal_life_os/data/repository/aksi_repository.dart';
import 'package:personal_life_os/data/repository/copilot_repository.dart';
import 'package:personal_life_os/data/repository/dana_persiapan_repository.dart';
import 'package:personal_life_os/data/repository/ibadah_lanjutan_repository.dart';
import 'package:personal_life_os/data/repository/kesehatan_repository.dart';
import 'package:personal_life_os/data/repository/kesehatan_ringkas_repository.dart';
import 'package:personal_life_os/data/repository/medis_repository.dart';
import 'package:personal_life_os/data/repository/obat_repository.dart';
import 'package:personal_life_os/data/repository/patungan_repository.dart';
import 'package:personal_life_os/data/repository/pengetahuan_repository.dart';
import 'package:personal_life_os/data/repository/perjalanan_repository.dart';
import 'package:personal_life_os/data/repository/rencana_ibadah_repository.dart';
import 'package:personal_life_os/data/repository/rumah_repository.dart';
import 'package:personal_life_os/data/repository/rumah_tangga_repository.dart';
import 'package:personal_life_os/data/repository/sub_akses_repository.dart';
import 'package:personal_life_os/data/repository/tautan_repository.dart';

const int _idHantu = 987654;

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() async => db.close());

  test('28 method hapus repository jalan tanpa galat (id tidak ada)', () async {
    final List<Future<void> Function()> daftar = <Future<void> Function()>[
      () => AksiRepository(db).hapusTugas(_idHantu),
      () => CopilotRepository(db).hapusKunci(),
      () => DanaPersiapanRepository(db).hapusSetoran(_idHantu),
      () => IbadahLanjutanRepository(db).hapusPuasa(_idHantu),
      () => IbadahLanjutanRepository(db).hapusQuran(_idHantu),
      () => IbadahLanjutanRepository(db).hapusDzikir(_idHantu),
      () => IbadahLanjutanRepository(db).hapusRefleksi(_idHantu),
      () => KesehatanRepository(db).hapusUkuran(_idHantu),
      () => KesehatanRepository(db).hapusAktivitas(_idHantu),
      () => KesehatanRepository(db).hapusTidur(_idHantu),
      () => KesehatanRepository(db).hapusAir(_idHantu),
      () => KesehatanRingkasRepository(db).hapusMakan(_idHantu),
      () => KesehatanRingkasRepository(db).hapusSuasana(_idHantu),
      () => MedisRepository(db).hapusCatatan(_idHantu),
      () => ObatRepository(db).hapusObat(_idHantu),
      () => ObatRepository(db).hapusJadwal(_idHantu),
      () => PatunganRepository(db).hapusAnggota(_idHantu),
      () => PengetahuanRepository(db).hapusCatatan(_idHantu),
      () => PengetahuanRepository(db).hapusKeputusan(_idHantu),
      () => PengetahuanRepository(db).hapusPembelajaran(_idHantu),
      () => PengetahuanRepository(db).hapusKartu(_idHantu),
      () => PengetahuanRepository(db).hapusBacaan(_idHantu),
      // hapusTautanButir dilewati: butuh jenis + id dari tabel lain.
      () => PerjalananRepository(db).hapusItem(_idHantu),
      () => RencanaIbadahRepository(db).hapusPersiapan(_idHantu),
      () => RumahRepository(db).hapusJadwal(_idHantu),
      () => RumahRepository(db).hapusRiwayat(_idHantu),
      () => RumahTanggaRepository(db).hapusTagihan(_idHantu),
      () => SubAksesRepository(db).hapusIzin(
            anggotaId: _idHantu,
            modul: ModulKeluarga.tagihan,
          ),
      () => TautanRepository(db).hapusYatim(),
    ];

    final List<String> gagal = <String>[];
    for (int i = 0; i < daftar.length; i++) {
      try {
        await daftar[i]();
      } catch (e) {
        gagal.add('#$i → $e');
      }
    }
    expect(gagal, isEmpty, reason: 'HAPUS GAGAL:\n${gagal.join('\n')}');
  });

  test('siklus simpan → hapus: Tidur, Suasana Hati, Puasa', () async {
    final KesehatanRepository kes = KesehatanRepository(db);
    final KesehatanRingkasRepository ringkas = KesehatanRingkasRepository(db);
    final IbadahLanjutanRepository ibadah = IbadahLanjutanRepository(db);

    final DateTime siang = DateTime(2026, 12, 1, 13);

    // Tidur
    await kes.simpanTidur(
      tanggal: siang,
      jamTidur: DateTime(2026, 11, 30, 22),
      jamBangun: DateTime(2026, 12, 1, 5),
    );
    expect((await db.select(db.tidur).get()).length, 1);
    final int idTidur = (await db.select(db.tidur).get()).single.id;
    await kes.hapusTidur(idTidur);
    expect((await db.select(db.tidur).get()), isEmpty);

    // Suasana hati
    final int idSuasana = await ringkas.simpanSuasana(skor: 4, waktu: siang);
    expect((await db.select(db.suasanaHati).get()).length, 1);
    await ringkas.hapusSuasana(idSuasana);
    expect((await db.select(db.suasanaHati).get()), isEmpty);

    // Puasa
    await ibadah.simpanPuasa(tanggal: siang, jenis: JenisPuasa.sunnah);
    expect((await db.select(db.logPuasa).get()).length, 1);
    final int idPuasa = (await db.select(db.logPuasa).get()).single.id;
    await ibadah.hapusPuasa(idPuasa);
    expect((await db.select(db.logPuasa).get()), isEmpty);
  });

  testWidgets('tombol hapus di layar Tidur menghilangkan baris dari DB',
      (t) async {
    await t.binding.setSurfaceSize(const Size(420, 1200));
    final AppDatabase dbUji = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(() async {
      await t.binding.setSurfaceSize(null);
      await dbUji.close();
    });

    final KesehatanRepository kes = KesehatanRepository(dbUji);
    await kes.simpanTidur(
      tanggal: DateTime.now(),
      jamTidur: DateTime.now().subtract(const Duration(hours: 8)),
      jamBangun: DateTime.now(),
    );
    final int id = (await dbUji.select(dbUji.tidur).get()).single.id;

    final router = buatRouter(awal: '/kesehatan/tidur');
    addTearDown(router.dispose);

    await t.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(dbUji)],
      child: MaterialApp.router(
        theme: AppTema.terang(),
        routerConfig: router,
      ),
    ));
    await t.pump();
    await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 600)));
    await t.pump();
    await t.pump(const Duration(milliseconds: 200));

    final Finder tombol = find.byKey(Key('hapus_tidur_$id'));
    expect(tombol, findsOneWidget,
        reason: 'tombol hapus baris tidur tidak ditemukan di layar');

    await t.tap(tombol);
    await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 600)));
    await t.pump();
    await t.pump(const Duration(milliseconds: 200));

    expect(await dbUji.select(dbUji.tidur).get(), isEmpty,
        reason: 'baris tidur masih ada setelah tombol hapus ditekan');
    expect(t.takeException(), isNull);

    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(milliseconds: 50));
  });
}
