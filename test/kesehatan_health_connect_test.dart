/// Uraian data mentah Health Connect + simpan ke basis data (tanpa HP).
library;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_life_os/core/kesehatan/health_connect.dart';
import 'package:personal_life_os/core/kesehatan/impor_kesehatan.dart';
import 'package:personal_life_os/data/database/database.dart';
import 'package:personal_life_os/data/repository/kesehatan_repository.dart';

late AppDatabase db;
late ImporKesehatan impor;

void main() {
  final tgl12 = DateTime(2026, 10, 12);
  final tgl13 = DateTime(2026, 10, 13);
  final malam12 = DateTime(2026, 10, 12, 23, 10);
  final pagi13 = DateTime(2026, 10, 13, 6, 30);

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    impor = ImporKesehatan(db: db, kesehatan: KesehatanRepository(db));
  });

  tearDown(() async => db.close());

  group('uraian data mentah', () {
    test('tanggalDariTeks menerima YYYY-MM-DD dan menolak bentuk lain', () {
      expect(tanggalDariTeks('2026-10-12'), DateTime(2026, 10, 12));
      expect(tanggalDariTeks('2026-13-01'), isNull);
      expect(tanggalDariTeks('12/10/2026'), isNull);
      expect(tanggalDariTeks(null), isNull);
    });

    test('uidImpor memakai tanggal tanpa garis', () {
      expect(uidImpor('langkah', DateTime(2026, 10, 5)), 'hc_langkah_20261005');
    });

    test('uraikanHasilBaca membuang baris rusak dan mengurutkan', () {
      final h = uraikanHasilBaca(<String, Object?>{
        'tersedia': true,
        'langkah': <Object?>[
          <String, Object?>{'tanggal': '2026-10-13', 'jumlah': 7001},
          <String, Object?>{'tanggal': 'bukan-tanggal', 'jumlah': 10},
          <String, Object?>{'tanggal': '2026-10-12', 'jumlah': 0},
          <String, Object?>{'tanggal': '2026-10-12', 'jumlah': 5432},
          'baris ngawur',
        ],
        'detak': <Object?>[
          <String, Object?>{'tanggal': '2026-10-12', 'rerata': 72.34},
          <String, Object?>{'tanggal': '2026-10-13', 'rerata': -5},
        ],
        'tidur': <Object?>[
          <String, Object?>{
            'tanggal': '2026-10-13',
            'mulai': malam12.millisecondsSinceEpoch,
            'selesai': pagi13.millisecondsSinceEpoch,
          },
          <String, Object?>{
            'tanggal': '2026-10-14',
            'mulai': 1000,
            'selesai': 1000,
          },
        ],
      });

      expect(h.tersedia, isTrue);
      expect(h.langkah, hasLength(2));
      expect(h.langkah.first.tanggal, DateTime(2026, 10, 12));
      expect(h.langkah.first.jumlah, 5432);
      expect(h.detak, hasLength(1));
      expect(h.detak.first.rerata, closeTo(72.34, 0.001));
      expect(h.tidur, hasLength(1));
      expect(h.tidur.first.durasiMenit, 440);
    });

    test('balasan bukan peta dianggap tidak tersedia', () {
      final h = uraikanHasilBaca('ngawur');
      expect(h.tersedia, isFalse);
      expect(h.kosong, isTrue);
    });

    test('alasan status mengikuti kode Health Connect', () {
      expect(const StatusKesehatan(kode: hcTersedia, tersedia: true).alasan,
          isNull);
      expect(
          const StatusKesehatan(kode: hcPerluPerbarui, tersedia: false).alasan,
          'perlu_perbarui');
      expect(const StatusKesehatan(kode: hcTidakTersedia, tersedia: false)
          .alasan, 'tidak_ada');
    });
  });

  group('simpan hasil impor', () {
    test('menyimpan langkah, detak, tidur lalu impor kedua tidak menggandakan',
        () async {
      final hasil = HasilBacaKesehatan(
        tersedia: true,
        langkah: <BacaanLangkah>[
          BacaanLangkah(tanggal: tgl12, jumlah: 5432),
          BacaanLangkah(tanggal: tgl13, jumlah: 7001),
        ],
        detak: <BacaanDetak>[BacaanDetak(tanggal: tgl12, rerata: 72.34)],
        tidur: <SesiTidur>[
          SesiTidur(tanggal: tgl13, mulai: malam12, selesai: pagi13),
        ],
      );

      final pertama = await impor.simpan(hasil);
      expect(pertama.langkahBaru, 2);
      expect(pertama.detakBaru, 1);
      expect(pertama.tidurBaru, 1);
      expect(pertama.tidurDilewati, 0);

      final ukuran = await db.select(db.ukuranTubuh).get();
      expect(ukuran, hasLength(3));
      final langkah = ukuran.firstWhere((e) => e.jenis == jenisLangkah &&
          e.tanggal == DateTime(2026, 10, 12));
      expect(langkah.nilai, 5432);
      expect(langkah.satuan, 'langkah');
      expect(langkah.uid, 'hc_langkah_20261012');
      final detak = ukuran.firstWhere((e) => e.jenis == jenisDetakHarian);
      expect(detak.nilai, closeTo(72.3, 0.001));
      expect(detak.satuan, 'bpm');

      final tidurRows = await db.select(db.tidur).get();
      expect(tidurRows, hasLength(1));
      expect(tidurRows.first.durasiMenit, 440);
      expect(tidurRows.first.catatan, catatanImpor);

      // Impor ulang dengan angka sama → tidak ada baris baru.
      final kedua = await impor.simpan(hasil);
      expect(kedua.langkahBaru, 0);
      expect(kedua.langkahDiperbarui, 0);
      expect(kedua.detakBaru, 0);
      expect(kedua.tidurBaru, 0);
      expect(kedua.adaPerubahan, isFalse);
      expect(await db.select(db.ukuranTubuh).get(), hasLength(3));
      expect(await db.select(db.tidur).get(), hasLength(1));
    });

    test('angka berubah → baris lama diperbarui, bukan ditambah', () async {
      await impor.simpan(HasilBacaKesehatan(
        tersedia: true,
        langkah: <BacaanLangkah>[
          BacaanLangkah(tanggal: tgl12, jumlah: 1000),
        ],
      ));
      final ubah = await impor.simpan(HasilBacaKesehatan(
        tersedia: true,
        langkah: <BacaanLangkah>[
          BacaanLangkah(tanggal: tgl12, jumlah: 4500),
        ],
      ));
      expect(ubah.langkahBaru, 0);
      expect(ubah.langkahDiperbarui, 1);
      final semua = await db.select(db.ukuranTubuh).get();
      expect(semua, hasLength(1));
      expect(semua.first.nilai, 4500);
    });

    test('tidur yang dicatat pengguna sendiri TIDAK ditimpa', () async {
      final repo = KesehatanRepository(db);
      await repo.simpanTidur(
        tanggal: tgl13,
        jamTidur: DateTime(2026, 10, 12, 22, 0),
        jamBangun: DateTime(2026, 10, 13, 5, 0),
        catatan: 'catatan saya sendiri',
      );
      final r = await impor.simpan(HasilBacaKesehatan(
        tersedia: true,
        tidur: <SesiTidur>[
          SesiTidur(tanggal: tgl13, mulai: malam12, selesai: pagi13),
        ],
      ));
      expect(r.tidurDilewati, 1);
      expect(r.tidurBaru, 0);
      expect(r.tidurDiperbarui, 0);
      final baris = await db.select(db.tidur).get();
      expect(baris, hasLength(1));
      expect(baris.first.catatan, 'catatan saya sendiri');
      expect(baris.first.durasiMenit, 420);
    });

    test('tidur hasil impor sebelumnya boleh diperbarui', () async {
      final a = HasilBacaKesehatan(
        tersedia: true,
        tidur: <SesiTidur>[
          SesiTidur(tanggal: tgl13, mulai: malam12, selesai: pagi13),
        ],
      );
      await impor.simpan(a);
      final b = HasilBacaKesehatan(
        tersedia: true,
        tidur: <SesiTidur>[
          SesiTidur(
            tanggal: tgl13,
            mulai: malam12,
            selesai: DateTime(2026, 10, 13, 7, 30),
          ),
        ],
      );
      final r = await impor.simpan(b);
      expect(r.tidurDiperbarui, 1);
      final baris = await db.select(db.tidur).get();
      expect(baris, hasLength(1));
      expect(baris.first.durasiMenit, 500);
    });
  });
}
