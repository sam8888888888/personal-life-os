/// AUDIT CRUD GELOMBANG 6 — melengkapi tombol yang tadinya belum ada:
/// ubah/hapus tugas, ubah nama rumah tangga, hapus tagihan bersama,
/// ubah/hapus grup patungan, ubah rencana ibadah, hapus butir persiapan,
/// hapus refleksi muhasabah, riwayat + hapus setoran dana persiapan.
library;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:personal_life_os/app_router.dart';
import 'package:personal_life_os/core/ibadah/rencana_ibadah.dart';
import 'package:personal_life_os/core/providers/app_providers.dart';
import 'package:personal_life_os/core/theme/app_tema.dart';
import 'package:personal_life_os/data/database/database.dart';
import 'package:personal_life_os/data/repository/aksi_repository.dart';
import 'package:personal_life_os/data/repository/dana_persiapan_repository.dart';
import 'package:personal_life_os/data/repository/ibadah_lanjutan_repository.dart';
import 'package:personal_life_os/data/repository/patungan_repository.dart';
import 'package:personal_life_os/data/repository/rencana_ibadah_repository.dart';
import 'package:personal_life_os/data/repository/rumah_tangga_repository.dart';

late AppDatabase db;

Future<void> buka(WidgetTester t, String rute) async {
  await t.binding.setSurfaceSize(const Size(420, 3000));
  final GoRouter router = buatRouter(awal: rute);
  addTearDown(router.dispose);
  await t.pumpWidget(ProviderScope(
    overrides: [databaseProvider.overrideWithValue(db)],
    child: MaterialApp.router(theme: AppTema.terang(), routerConfig: router),
  ));
  await t.pump();
  await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 600)));
  await t.pump();
  await t.pump(const Duration(milliseconds: 300));
}

Future<void> tenang(WidgetTester t) async {
  await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
  await t.pump();
  await t.pump(const Duration(milliseconds: 300));
}

Future<void> tekan(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await t.pump();
  await t.pump(const Duration(milliseconds: 300));
}

Future<void> tutup(WidgetTester t) async {
  await t.pump(const Duration(seconds: 5));
  await t.pumpWidget(const SizedBox.shrink());
  await t.pump(const Duration(milliseconds: 50));
  await t.binding.setSurfaceSize(null);
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID');
    await initializeDateFormatting('ms_MY');
    await initializeDateFormatting('en_US');
  });

  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() async => db.close());

  testWidgets('ubah lalu hapus tugas', (t) async {
    final AksiRepository repo = AksiRepository(db);
    final BarisTugas tugas = await repo.simpanTugas(nama: 'Tugas Uji');
    await buka(t, '/aksi/tugas');

    await tekan(t, find.byKey(Key('ubah_tugas_${tugas.id}')));
    await t.enterText(find.byKey(const Key('form_nama_tugas')), 'Tugas Diubah');
    await t.pump();
    await t.tap(find.byKey(const Key('simpan_tugas')));
    await t.pump();
    await tenang(t);

    final List<BarisTugas> setelahUbah = await repo.ambilTugas();
    expect(setelahUbah.firstWhere((e) => e.id == tugas.id).nama, 'Tugas Diubah');

    await tekan(t, find.byKey(Key('hapus_tugas_${tugas.id}')));
    await tekan(t, find.byKey(const Key('konfirmasi_hapus_tugas')));
    await tenang(t);

    final List<BarisTugas> sisa = await repo.ambilTugas(tujuanId: null);
    expect(sisa.where((e) => e.id == tugas.id), isEmpty,
        reason: 'tugas masih ada setelah dihapus');
    expect(t.takeException(), isNull);
    await tutup(t);
  });

  testWidgets('ubah nama rumah tangga & hapus tagihan bersama', (t) async {
    final RumahTanggaRepository repo = RumahTanggaRepository(db);
    final int idRumah = await repo.tambahRumah(nama: 'Rumah Uji');
    final RumahTanggaData rumah =
        (await repo.semuaRumah()).firstWhere((r) => r.id == idRumah);
    await repo.tambahTagihan(
      rumahUid: rumah.uid!,
      judul: 'Listrik',
      totalSen: 300000,
      jatuhTempo: DateTime(2026, 12, 20),
    );
    await buka(t, '/rumah/mode-rumah-tangga');

    await tekan(t, find.byKey(Key('ubah_rumah_$idRumah')));
    await t.enterText(find.byKey(const Key('ubah_nama_rumah')), 'Rumah Baru');
    await t.pump();
    await t.tap(find.byKey(const Key('simpan_nama_rumah')));
    await t.pump();
    await tenang(t);
    expect((await repo.semuaRumah()).firstWhere((r) => r.id == idRumah).nama,
        'Rumah Baru');

    final List<TagihanRumahBersamaData> tagihan =
        await repo.tagihan(rumah.uid!);
    expect(tagihan, hasLength(1));
    await tekan(t, find.byKey(Key('hapus_tagihan_${tagihan.first.id}')));
    await tekan(t, find.byKey(const Key('konfirmasi_hapus_tagihan')));
    await tenang(t);

    expect(await repo.tagihan(rumah.uid!), isEmpty,
        reason: 'tagihan masih ada setelah dihapus');
    expect(t.takeException(), isNull);
    await tutup(t);
  });

  testWidgets('ubah nama lalu hapus grup patungan', (t) async {
    final PatunganRepository repo = PatunganRepository(db);
    final int idGrup = await repo.tambahGrup(nama: 'Arisan Uji');
    await buka(t, '/patungan');

    await tekan(t, find.byKey(Key('grup_$idGrup')));
    await tenang(t);
    await tekan(t, find.byKey(const Key('ubah_grup')));
    await t.enterText(find.byKey(const Key('ubah_nama_grup')), 'Arisan Baru');
    await t.pump();
    await t.tap(find.byKey(const Key('simpan_nama_grup')));
    await t.pump();
    await tenang(t);
    expect(
        (await repo.grupSemua(termasukArsip: true))
            .firstWhere((g) => g.id == idGrup)
            .nama,
        'Arisan Baru');

    await tekan(t, find.byKey(const Key('hapus_grup')));
    await tekan(t, find.byKey(const Key('konfirmasi_hapus_grup')));
    await tenang(t);
    expect(
        (await repo.grupSemua(termasukArsip: true))
            .where((g) => g.id == idGrup),
        isEmpty,
        reason: 'grup masih ada setelah dihapus');
    expect(t.takeException(), isNull);
    await tutup(t);
  });

  testWidgets('ubah rencana ibadah & hapus butir persiapan', (t) async {
    final RencanaIbadahRepository repo = RencanaIbadahRepository(db);
    final int id = await repo.tambahRencana(
      jenis: JenisRencanaIbadah.haji,
      nama: 'Haji Uji',
      targetSen: 45000000 * 100,
      targetTanggal: DateTime(2028, 6, 1),
      denganPersiapanBawaan: false,
    );
    await repo.tambahPersiapan(id, 'Paspor');
    await repo.tambahPersiapan(id, 'Vaksin');
    await buka(t, '/ibadah/rencana');

    await tekan(t, find.byKey(Key('ibadah_ubah_$id')));
    await t.enterText(find.byKey(const Key('ibadah_ubah_nama')), 'Haji Diubah');
    await t.pump();
    await t.tap(find.byKey(const Key('ibadah_ubah_simpan')));
    await t.pump();
    await tenang(t);
    final List<RencanaIbadahRingkas> daftar = await repo.semua();
    expect(daftar.firstWhere((r) => r.id == id).nama, 'Haji Diubah');

    await tekan(t, find.byKey(Key('ibadah_butir_hapus_${id}_0')));
    await tenang(t);
    final List<RencanaIbadahRingkas> sesudah = await repo.semua();
    expect(sesudah.firstWhere((r) => r.id == id).jumlahPersiapan, 1,
        reason: 'butir persiapan masih dua setelah dihapus');
    expect(t.takeException(), isNull);
    await tutup(t);
  });

  testWidgets('hapus refleksi muhasabah', (t) async {
    final IbadahLanjutanRepository repo = IbadahLanjutanRepository(db);
    await repo.simpanRefleksi(
      DateTime.now(),
      const NilaiRefleksi(bersyukur: true),
      catatan: 'Uji refleksi',
    );
    expect(await repo.refleksiTanggal(DateTime.now()), isNotNull);

    await buka(t, '/ibadah/muhasabah');
    await tekan(t, find.byKey(const Key('hapus_refleksi')));
    await tekan(t, find.byKey(const Key('konfirmasi_hapus_refleksi')));
    await tenang(t);

    expect(await repo.refleksiTanggal(DateTime.now()), isNull,
        reason: 'refleksi masih ada setelah dihapus');
    expect(t.takeException(), isNull);
    await tutup(t);
  });

  testWidgets('riwayat setoran dana: tampak lalu satu dihapus', (t) async {
    final DanaPersiapanRepository repo = DanaPersiapanRepository(db);
    final int idDana = await repo.tambah(
      nama: 'Dana Umrah',
      targetSen: 30000000 * 100,
      tanggalTarget: DateTime(2028, 1, 1),
    );
    final DanaPersiapanData dana =
        (await db.select(db.danaPersiapan).get()).firstWhere((d) => d.id == idDana);
    await repo.tambahSetoran(danaUid: dana.uid!, jumlahSen: 500000 * 100);
    await repo.tambahSetoran(danaUid: dana.uid!, jumlahSen: 700000 * 100);
    expect(await repo.setoran(dana.uid!), hasLength(2));

    await buka(t, '/laporan/dana-persiapan');
    await tekan(t, find.byKey(Key('dana_riwayat_$idDana')));
    await tenang(t);

    final List<SetoranDanaData> setoran = await repo.setoran(dana.uid!);
    expect(find.byKey(Key('setoran_${setoran.first.id}')), findsOneWidget);

    await tekan(t, find.byKey(Key('hapus_setoran_${setoran.first.id}')));
    await tenang(t);
    expect(await repo.setoran(dana.uid!), hasLength(1),
        reason: 'setoran tidak berkurang setelah dihapus');
    expect(t.takeException(), isNull);

    await t.tap(find.byKey(const Key('tutup_riwayat_setoran')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    await tutup(t);
  });
}
