/// Koneksi database utama — Drift + SQLite lokal (offline-first, PRD §8.2).
library;

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:drift/drift.dart';

import '../../core/utils/waktu.dart';
import '../repository/template_kategori_transaksi.dart';
import 'enkripsi_basisdata.dart';
import 'executor_pulih.dart';
import 'tabel.dart';

part 'database.g.dart';
part 'migrasi_database.dart';

/// UID TETAP untuk 10 kategori bawaan (sama di semua HP) — v23.
/// Dipakai migrasi & seed supaya kategori bawaan tidak berlipat ganda saat
/// sinkron, dan supaya kaitan `tagihan.kategori_id` menemukan induknya.
const Map<String, String> uidKategoriBawaan = <String, String>{
  'PLN': 'kat_bawaan_pln',
  'PDAM': 'kat_bawaan_pdam',
  'BPJS': 'kat_bawaan_bpjs',
  'Internet & TV': 'kat_bawaan_internet_tv',
  'Ponsel': 'kat_bawaan_ponsel',
  'Kartu kredit': 'kat_bawaan_kartu_kredit',
  'Langganan': 'kat_bawaan_langganan',
  'Kendaraan': 'kat_bawaan_kendaraan',
  'Sekolah': 'kat_bawaan_sekolah',
  'Rumah tangga': 'kat_bawaan_rumah_tangga',
};

@DriftDatabase(tables: [
  Kategori,
  Tagihan,
  RiwayatPembayaran,
  PemasukanBulanan,
  Pengaturan,
  SinkronKotor,
  // Skema v3 — fondasi V1.5 (FR-68/71/72/76), ditambahkan Aaron 15 Sep 2026.
  KategoriTransaksi,
  Transaksi,
  AnggaranBulanan,
  Langganan,
  Aset,
  Kewajiban,
  NilaiAsetBulanan,
  NilaiKewajibanBulanan,
  // Skema v5 — Rantai rencana (FR-82), ditambahkan Aaron 19 Sep 2026:
  // Visi -> Area hidup -> (Tujuan v4) -> Proyek -> Tugas.
  Visi,
  AreaHidup,
  // Skema v4 — Pilar Kehidupan (V2), ditambahkan Dinda 15 Sep 2026.
  // Aksi & tujuan (FR-78/79/80/83)
  Tujuan,
  Proyek,
  Tugas,
  Kebiasaan,
  LogKebiasaan,
  Perawatan,
  // Kesehatan (FR-101/102/103/106/111)
  UkuranTubuh,
  Aktivitas,
  Tidur,
  Obat,
  JadwalObat,
  MinumObat,
  CatatanAir,
  // Dokumen (FR-128/129)
  Dokumen,
  // Platform (FR-136/137/138/139/147/148)
  AuditLog,
  NotifikasiRiwayat,
  TundaPengingat,
  // Uang lanjutan (FR-73/74/75/77)
  PembayaranKewajiban,
  PengeluaranTerencana,
  // Ibadah lanjutan (FR-91/92/93/95/100)
  LogPuasa,
  LogQuran,
  LogDzikir,
  RefleksiMuhasabah,
  // Kesehatan lanjutan (FR-105/FR-109) & kas informal (FR-51),
  // hafalan (FR-94), zakat & sedekah (FR-96)
  CatatanKesehatan,
  JanjiKesehatan,
  KasInformal,
  Hafalan,
  ZakatSedekah,
  // Skema v9 — Pengetahuan (FR-118/119/120/121/122/123) & kesehatan ringkas
  // (FR-110 makan, FR-112 suasana hati), ditambahkan Aaron 21 Sep 2026.
  CatatanPengetahuan,
  Keputusan,
  Pembelajaran,
  KartuUlangan,
  Bacaan,
  TautanPengetahuan,
  CatatanMakan,
  SuasanaHati,
  // Skema v10 — pendukung sinkron semua modul (FR-150), Aaron 22 Sep 2026.
  SinkronSidik,
  SinkronTautanBelum,
  // Skema v11 — lampiran foto & rekaman suara (FR-118).
  Lampiran,
  // Skema v12 — Home & Asset OS (FR-124/125/126/127), Aaron 22 Sep 2026.
  RiwayatPerawatanAset,
  // Skema v13 — Family OS (FR-131), profil kesehatan (FR-117),
  // brankas catatan medis (FR-108).
  AnggotaKeluarga,
  ProfilKesehatan,
  CatatanMedis,
  TinjauanMingguan,
  ArsipLaporanBulanan,
  // Skema v15 — energi harian (FR-84, kolom pada `tidur`) & rencana
  // haji/umrah (FR-97), ditambahkan Aaron 22 Sep 2026.
  RencanaIbadah,
  PersiapanIbadah,
  // Skema v16 — Travel OS (FR-134/135) & kas rumah tangga (FR-133).
  Perjalanan,
  ItemPerjalanan,
  CatatanPerjalanan,
  TanggungJawabRumah,
  // Skema v17 — dana persiapan (FR-48), grup patungan (FR-47), dan
  // delegasi pengingat (FR-55). Jadwal obat FR-54 MEMAKAI tabel obat
  // yang sudah ada sejak FR-106 (`Obat`, `JadwalObat`, `MinumObat`).
  DanaPersiapan,
  SetoranDana,
  GrupPatungan,
  AnggotaPatungan,
  BelanjaPatungan,
  BagianPatungan,
  DelegasiPengingat,
  // Skema v18 — rumah tangga (FR-43), sub-akses keluarga (FR-56),
  // pemindaian bank (FR-39).
  RumahTangga,
  TagihanRumahBersama,
  BagianTagihanRumah,
  IzinSubAksesKeluarga,
  PemindaianBank,
  KotakMasuk,
  CatatanHarian,
  Tautan,
  Sorotan,
  Orang,
  Temuan,
  HasilLab,
  AnalitLab,
  Gejala,
  Imunisasi,
  TumbuhKembang,
  // Skema v24 — siklus haid (12 Okt 2026).
  CatatanSiklus,
])
class AppDatabase extends _$AppDatabase {
  /// [nama] = nama berkas basis data. FR-44 (multi-profil) memakai nama
  /// berbeda per profil; bawaan tetap nama lama supaya data pengguna yang
  /// sudah ada tidak hilang.
  AppDatabase({String nama = 'personal_life_os'}) : super(_buka(nama));
  AppDatabase.forTesting(super.e);

  @override
  int get schemaVersion => 26;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await _pasangIndeksUnik();
          await _pasangIndeksUnikV3();
          await _pasangIndeksUnikV4();
          await _pasangIndeksUnikV5();
          await _pasangIndeksV19();
          await _pasangIndeksV20();
          await _pasangIndeksV21();
          await _pasangIndeksV22();
          await _pasangIndeksV23();
          await _pasangIndeksV24();
          await _seedKategori();
          await seedKategoriTransaksi();
          await _seedPerawatanV4();
        },
        onUpgrade: (m, dari, ke) async {
          if (dari < 2) {
            // PB-05/PB-07: rapikan data lama SEBELUM indeks unik dibuat,
            // supaya migrasi tidak gagal di perangkat yang sudah punya duplikat.
            final hapusRiwayat = await customUpdate('''
DELETE FROM riwayat_pembayaran WHERE id NOT IN (
  SELECT MIN(id) FROM riwayat_pembayaran GROUP BY tagihan_id, periode_jatuh_tempo
)''');
            final hapusPemasukan = await customUpdate('''
DELETE FROM pemasukan_bulanan WHERE id NOT IN (
  SELECT MAX(id) FROM pemasukan_bulanan GROUP BY bulan
)''');
            await _pasangIndeksUnik();
            debugPrint('migrasi v2 selesai (baris dibersihkan: '
                '$hapusRiwayat riwayat / $hapusPemasukan pemasukan)');
          }

          if (dari < 3) {
            // v3: tabel BARU saja — tidak ada kolom tabel lama yang diubah,
            // jadi data pengguna tidak tersentuh oleh migrasi ini.
            await _buatTabelV3(m);
            await _pasangIndeksUnikV3();
            await seedKategoriTransaksi();
            final jml = await (selectOnly(kategoriTransaksi)
                  ..addColumns([kategoriTransaksi.id]))
                .get();
            debugPrint('migrasi v3 selesai (tabel kas & kekayaan dibuat, '
                'kategori transaksi: ${jml.length})');
          }

          if (dari < 4) {
            // v4: 23 tabel BARU untuk V2 (pilar kehidupan). Tidak ada kolom
            // tabel lama yang diubah, jadi data pengguna tidak tersentuh.
            await _buatTabelV4(m);
            await _pasangIndeksUnikV4();
            await _seedPerawatanV4();
            debugPrint('migrasi v4 selesai (tabel pilar kehidupan dibuat)');
          }

          if (dari < 5) {
            // v5 (FR-82): dua tabel BARU (visi, area hidup) + satu kolom BARU
            // pada `tujuan` (area_id). Kolom nullable, jadi tujuan lama tetap
            // utuh tanpa diisi apa pun.
            await m.createTable(visi);
            await m.createTable(areaHidup);
            // Kolom area_id hanya ditambahkan bila tabel `tujuan` SUDAH ada
            // (perangkat yang datang dari v4). Bila perangkat datang dari v2/v3,
            // tabel tujuan baru saja dibuat oleh blok v4 di atas dan sudah
            // memuat kolom ini — menambahkannya lagi = galat "duplicate column".
            if (dari >= 4) {
              await m.addColumn(tujuan, tujuan.areaId);
            }
            await _pasangIndeksUnikV5();
            debugPrint('migrasi v5 selesai (visi & area hidup dibuat, '
                'kolom tujuan.area_id ditambahkan)');
          }

          if (dari < 6) {
            // v6 (sinkron antar HP): kolom uid di tagihan + tabel jejak hapus.
            // Baris lama diberi uid unik per baris, jadi tidak ada yang bentrok
            // dan data pengguna tidak berubah isinya.
            await m.createTable(sinkronKotor);
            // Sebagian basis data lama (dibuat dari definisi tabel terbaru)
            // sudah punya kolom uid walau versinya masih di bawah 6 — jadi
            // kolomnya diperiksa dulu supaya migrasi tidak gagal di HP mana pun.
            final kolomTagihan =
                await customSelect("PRAGMA table_info(tagihan)").get();
            final sudahAdaUid = kolomTagihan
                .any((r) => (r.data['name'] as String?) == 'uid');
            if (!sudahAdaUid) {
              await m.addColumn(tagihan, tagihan.uid);
            }
            await customStatement(
                "UPDATE tagihan SET uid = lower(hex(randomblob(8))) "
                "WHERE uid IS NULL OR uid = ''");
            await customStatement(
                'CREATE UNIQUE INDEX IF NOT EXISTS idx_tagihan_uid '
                'ON tagihan(uid)');
            debugPrint('migrasi v6 selesai (uid tagihan terisi, catatan perubahan siap)');
          }

          if (dari < 7) {
            // v7: lima tabel BARU (kesehatan lanjutan, janji dokter, kas
            // informal, hafalan, zakat & sedekah). Tidak ada kolom tabel lama
            // yang diubah, jadi data pengguna tidak tersentuh.
            await _buatTabelV7(m);
            debugPrint('migrasi v7 selesai (catatan kesehatan, janji dokter, '
                'kas informal, hafalan, zakat & sedekah dibuat)');
          }

          if (dari < 8) {
            // v8 (FR-107): kolom sisa obat. Kolom BARU boleh kosong, jadi data
            // obat yang sudah ada tidak berubah.
            await _tambahKolomV8(m);
            debugPrint('migrasi v8 selesai (kolom sisa obat ditambahkan)');
          }

          if (dari < 9) {
            // v9: delapan tabel BARU (pengetahuan + makan & suasana hati).
            // Tanpa mengubah tabel lama, jadi data pengguna tidak tersentuh.
            await _buatTabelV9(m);
            debugPrint('migrasi v9 selesai (tabel pengetahuan & catatan makan/'
                'suasana hati dibuat)');
          }

          if (dari < 10) {
            // v10 (FR-150): pengenal `uid` untuk tabel lama + dua tabel
            // pendukung sinkron. Kolom baru bersifat nullable, jadi data
            // pengguna tidak tersentuh.
            await _buatTabelV10(m);
            debugPrint('migrasi v10 selesai (uid sinkron + tabel pendukung)');
          }

          if (dari < 11) {
            // v11 (FR-118): lampiran foto & rekaman suara pada catatan.
            if (!await _tabelAda('lampiran')) await m.createTable(lampiran);
            debugPrint('migrasi v11 selesai (tabel lampiran dibuat)');
          }

          if (dari < 12) {
            // v12 (FR-124…FR-127): aset fisik + perawatan aset.
            await _buatTabelV12(m);
            debugPrint('migrasi v12 selesai (aset fisik & riwayat perawatan)');
          }

          if (dari < 13) {
            // v13 (FR-108/117/131): keluarga, profil kesehatan, catatan medis.
            await _buatTabelV13(m);
            debugPrint('migrasi v13 selesai (keluarga, profil & catatan medis)');
          }

          if (dari < 14) {
            // v14 (FR-144/145): tinjauan mingguan & arsip laporan bulanan.
            await _buatTabelV14(m);
            debugPrint('migrasi v14 selesai (tinjauan mingguan & arsip laporan)');
          }

          if (dari < 15) {
            // v15 (FR-84/97): energi & fokus harian, serta rencana haji/umrah.
            await _buatTabelV15(m);
            debugPrint('migrasi v15 selesai (energi harian & rencana ibadah)');
          }

          if (dari < 16) {
            // v16 (FR-133/134/135): perjalanan, jurnal perjalanan, kas rumah
            // tangga, dan kolom transaksi.perjalanan_uid.
            await _buatTabelV16(m);
            debugPrint('migrasi v16 selesai (perjalanan, jurnal, rumah tangga)');
          }

          if (dari < 17) {
            // v17 (FR-47/48/54/55): dana persiapan, setoran dana, jadwal obat,
            // catatan minum, grup/anggota/belanja/bagian patungan, delegasi.
            await _buatTabelV17(m);
            debugPrint('migrasi v17 selesai (dana persiapan, obat, patungan, '
                'delegasi)');
          }

          if (dari < 18) {
            // v18 (FR-43/56/39): rumah tangga & tagihan bersama, izin
            // sub-akses keluarga, hasil pemindaian SMS bank.
            await _buatTabelV18(m);
            debugPrint('migrasi v18 selesai (rumah tangga, sub-akses, '
                'pemindai bank)');
          }
          if (dari < 19) {
            // v19 (SDD v19 Gelombang 1): kotak masuk, catatan harian, tautan,
            // sorotan — tabel "jaringan ikat" + pindahkan tautan pengetahuan
            // lama ke graf baru (uid, bukan id angka).
            await _buatTabelV19(m);
            await _pasangIndeksV19();
            await _backfillTautanV19();
            debugPrint('migrasi v19 selesai (kotak masuk, catatan harian, '
                'tautan, sorotan)');
          }

          if (dari < 20) {
            // v20 (SDD v19 Gelombang 2): lima tabel kesehatan — hasil lab
            // (+ analitnya), gejala, imunisasi, tumbuh kembang.
            await _buatTabelV20(m);
            await _pasangIndeksV20();
          }
          if (dari < 21) {
            await _buatTabelV21(m);
            await _pasangIndeksV21();
          }
          if (dari < 22) {
            // v22 (FR-150): kolom `uid` untuk tabel obat, jadwal_obat, minum_obat.
            // Kolom baru nullable, jadi data lama tidak tersentuh. Uid diisi acak
            // untuk baris yang sudah ada supaya bisa disinkronkan.
            final List<String> tabelUid = <String>['obat', 'jadwal_obat', 'minum_obat'];
            for (final t in tabelUid) {
              final kolom = await customSelect('PRAGMA table_info($t)').get();
              final sudahAdaUid = kolom.any((r) => (r.data['name'] as String?) == 'uid');
              if (!sudahAdaUid) {
                await customStatement('ALTER TABLE $t ADD COLUMN uid TEXT');
              }
              await customStatement(
                  "UPDATE $t SET uid = lower(hex(randomblob(16))) WHERE uid IS NULL OR uid = ''");
            }
            await _pasangIndeksV22();
            debugPrint('migrasi v22 selesai (uid obat/jadwal_obat/minum_obat ditambahkan)');
          }

          if (dari < 23) {
            // v23 (27 Des 2026): kolom `uid` untuk kategori tagihan (tabel v1)
            // supaya ikut sinkron. Kategori BAWAAN memakai uid TETAP supaya
            // HP kedua tidak menciptakan kategori kembar (tiap HP men-seed 10
            // kategori yang sama); kategori buatan pengguna memakai uid acak.
            final adaTabel = await customSelect(
                    "SELECT name FROM sqlite_master WHERE type='table' "
                    "AND name='kategori'")
                .get();
            if (adaTabel.isEmpty) {
              debugPrint('migrasi v23: tabel kategori tidak ada — dilewati');
            } else {
            final kolom = await customSelect('PRAGMA table_info(kategori)').get();
            final sudahAdaUid =
                kolom.any((r) => (r.data['name'] as String?) == 'uid');
            if (!sudahAdaUid) {
              await customStatement('ALTER TABLE kategori ADD COLUMN uid TEXT');
            }
            for (final e in uidKategoriBawaan.entries) {
              await customStatement(
                'UPDATE kategori SET uid = ? WHERE id = ('
                'SELECT MIN(id) FROM kategori WHERE nama = ? '
                "AND (uid IS NULL OR uid = '')) "
                'AND NOT EXISTS (SELECT 1 FROM kategori WHERE uid = ?)',
                <Object?>[e.value, e.key, e.value],
              );
            }
            await customStatement(
                "UPDATE kategori SET uid = lower(hex(randomblob(16))) "
                "WHERE uid IS NULL OR uid = ''");
            await _pasangIndeksV23();
            debugPrint('migrasi v23 selesai (uid kategori ditambahkan)');
            }
          }

          if (dari < 24) {
            // v24 (12 Okt 2026): tabel BARU `catatan_siklus` (siklus haid).
            // Tidak ada tabel lama yang diubah, jadi data pengguna utuh.
            if (!await _tabelAda('catatan_siklus')) {
              await m.createTable(catatanSiklus);
            }
            await _pasangIndeksV24();
            debugPrint('migrasi v24 selesai (tabel siklus haid dibuat)');
          }

          if (dari < 25) {
            // v25 (12 Okt 2026): kolom `konteks` pada `catatan_kesehatan`
            // (konteks bacaan gula darah: puasa / sesudah makan / ...).
            // Nullable, jadi baris lama tetap utuh tanpa diisi apa pun.
            if (await _tabelAda('catatan_kesehatan')) {
              final kolom = await customSelect(
                      'PRAGMA table_info(catatan_kesehatan)')
                  .get();
              final sudahAda =
                  kolom.any((r) => (r.data['name'] as String?) == 'konteks');
              if (!sudahAda) {
                await m.addColumn(catatanKesehatan, catatanKesehatan.konteks);
              }
            }
            debugPrint('migrasi v25 selesai (kolom konteks gula darah)');
          }

          if (dari < 26) {
            // v26 (12 Okt 2026): menu Kalori — kolom hitungan pada `aktivitas`
            // (kalori, met, ulangan, satuan_hitung) dan kolom `kalori` pada
            // `catatan_makan`. Semuanya nullable: baris lama tetap utuh.
            Future<void> tambahKolom(
              String tabel,
              String kolom,
              Future<void> Function() aksi,
            ) async {
              if (!await _tabelAda(tabel)) return;
              final ada = await customSelect('PRAGMA table_info($tabel)').get();
              final sudah =
                  ada.any((r) => (r.data['name'] as String?) == kolom);
              if (!sudah) await aksi();
            }

            await tambahKolom('aktivitas', 'kalori',
                () => m.addColumn(aktivitas, aktivitas.kalori));
            await tambahKolom('aktivitas', 'met',
                () => m.addColumn(aktivitas, aktivitas.met));
            await tambahKolom('aktivitas', 'ulangan',
                () => m.addColumn(aktivitas, aktivitas.ulangan));
            await tambahKolom('aktivitas', 'satuan_hitung',
                () => m.addColumn(aktivitas, aktivitas.satuanHitung));
            await tambahKolom('catatan_makan', 'kalori',
                () => m.addColumn(catatanMakan, catatanMakan.kalori));
            debugPrint('migrasi v26 selesai (kolom kalori)');
          }
        },
      );

  // ── v19 (SDD v19 Gelombang 1) ────────────────────────────────────────────










  /// Kategori kas bawaan (FR-71/FR-72) — 11 pengeluaran + 12 pemasukan,
  /// mengikuti `KATEGORI_KEUANGAN_ID.md` (rancangan Dinda).
  ///
  /// Idempoten: `INSERT OR IGNORE` + indeks unik `kode`, jadi aman dipanggil
  /// saat migrasi maupun saat pengguna mengganti nama kategori (kode tetap,
  /// kategori tidak berganda). BOLEH dipanggil ulang kapan pun.
  Future<void> seedKategoriTransaksi() async {
    for (final t in daftarKategoriTransaksi) {
      await into(kategoriTransaksi).insert(
        KategoriTransaksiCompanion.insert(
          kode: t.kode,
          nama: t.nama,
          jenis: Value(t.jenis),
          ikon: Value(t.ikon),
          warna: Value(t.warna),
          urutan: Value(t.urutan),
          sifatArus: Value(t.sifatArus),
          bawaanSistem: const Value(true),
        ),
        mode: InsertMode.insertOrIgnore,
      );
    }
  }
























  static QueryExecutor _buka(String nama) => LazyDatabase(() async {
        final File berkas = await berkasBasisData(nama);
        final String? kunci = await siapkanKunciBasisData(berkas);
        // Temuan pengguna 26 Sep 2026: koneksi panjang bisa jadi "tidak sah"
        // ketika berkas basis datanya berpindah di luar aplikasi
        // (`SqliteException(1032): attempt to write a readonly database`), dan
        // setelah itu SEMUA penyimpanan gagal sampai aplikasi ditutup. Lapisan
        // ini menutup koneksi lama, membuka koneksi baru, lalu mengulang
        // perintah yang gagal — lihat `executor_pulih.dart`.
        return ExecutorPulih(
          () => executorBasisData(nama, kunci),
          jalur: berkas.path,
        );
      });
}
