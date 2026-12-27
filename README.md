# Personal Life OS

Aplikasi Android (Flutter) — pencatat tagihan, keuangan, aset, kesehatan, ibadah, dokumen,
dan rutinitas keluarga. **Offline-first**: seluruh data tinggal di perangkat dalam SQLite
terenkripsi; sinkron antar-perangkat memakai isi tersandi (AES-256-GCM) sehingga server
tidak pernah bisa membaca catatan pengguna.

- Versi rilis terakhir: **1.16.6 (build 32)** — `versionCode 32`
- Paket: `com.personallifeos.personal_life_os`
- PRD: `docs/PRD_PERSONAL_LIFE_OS_MASTER_v3.1.md` · status fitur: `docs/STATUS_FITUR.md`
- Sinkron: `docs/SINKRON_SERVER.md`

## Keadaan kode (27 Des 2026)

| Pemeriksaan | Hasil |
|---|---|
| Layar (`lib/features/**/*_screen.dart`) | 139 berkas, **131 rute** unik |
| Rute dijelajah otomatis (DB kosong + berisi contoh) | **131/131 ok** |
| Butir PRD (152) | 150 selesai · 1 sebagian (FR-59) · 1 belum (FR-39) |
| Skema basis data | **v23** — 90 tabel |
| Jalur sinkron (`JalurSinkron`) | **83** (77 + 6 yang ditutup di v1.16.6) |
| Suite uji | **1585 lulus · 1 dilewati · 0 gagal** |
| `flutter analyze lib test` | No issues found |
| APK rilis | 135.060.074 byte, ditandatangani keystore rilis |

Alat audit yang ikut di repo:

```bash
flutter test tool/audit_semua_layar_test.dart   # buka 131 rute satu per satu (2 putaran)
flutter test tool/audit_simpan_semua_test.dart  # 105 fungsi simpan: lolos / ditolak aturan / bug
```

## Menjalankan

```bash
export PATH=/home/aaron/flutter-sdk/bin:$PATH
export ANDROID_HOME=/opt/android-sdk

flutter pub get
flutter analyze lib test         # harus: No issues found
flutter test                     # harus: All tests passed
flutter build apk --release      # build/app/outputs/flutter-apk/app-release.apk
```

Rilis bertanda tangan memerlukan `android/key.properties` + keystore — **tidak ada di repo**
(lihat `android/key.properties.example` untuk bentuk berkasnya).

### Kalau mengubah tabel basis data (codegen Drift)

```bash
flutter pub run build_runner build --build-filter="lib/data/database/database.g.dart"
```

> **Jebakan mahal:** jangan menyisipkan deklarasi top-level di antara anotasi
> `@DriftDatabase(tables: [...])` dan `class AppDatabase`. Anotasinya akan menempel ke
> deklarasi itu, drift_dev lalu menghasilkan **nol output** tanpa pesan galat, dan
> `database.g.dart` hilang. Setiap perubahan skema wajib menaikkan `schemaVersion` **dan**
> menambah blok `if (dari < N)` di `onUpgrade` yang tahan bila tabelnya belum ada.

## Struktur

| Jalur | Isi |
|---|---|
| `lib/core/` | akun, sinkron (registri jalur, mesin sinkron, enkripsi), notifikasi, waktu, tema, versi |
| `lib/data/database/` | `tabel.dart` (Drift), `database.dart` (migrasi + seed + indeks), `database.g.dart` (terbangkit) |
| `lib/data/repository/` | aturan bisnis per fitur |
| `lib/features/` | layar per fitur (26 folder: uang, tagihan, kesehatan, ibadah, aset, keluarga, …) |
| `lib/widgets/` | widget bersama |
| `packages/lifeos_brankas/` | plugin kanal Keystore Android (kunci enkripsi) |
| `test/` | 107 berkas uji unit + UI (`v*_test.dart` per batch fitur) |
| `tool/` | alat audit + uji live (bukan bagian aplikasi) |
| `android/` | proyek Android (Gradle KTS, proguard, contoh key.properties) |
| `docs/` | PRD, status fitur, panduan sinkron, laporan audit keamanan |
| `web/` | **kerangka bawaan Flutter saja — tidak dipakai.** Tidak ada versi web aplikasi ini |
| `demo/` | tangkapan layar untuk dokumen |

## Sengaja TIDAK ada di repo

- `android/key.properties`, keystore rilis (`*.jks`) — rahasia tanda tangan rilis.
- APK rilis dan pecahannya (dibagikan lewat halaman unduh, bukan repo).
- Kode server API (`/v1/...` — daftar akun, amplop kunci, pencabutan perangkat) dan server
  sinkron: keduanya berjalan di server terpisah, sumbernya tidak di repo ini.
- Catatan kerja internal (`.gitignore`: `AARON_NOTES.md`, `RENCANA_AARON_V3.md`,
  `docs/HANDOVER_*`, `docs/SERAHAN_TOTAL_*`) — memuat nama orang dan alamat server.

## Aturan emas

1. Semua aturan tanggal memakai day-clamping (31 Jan → 28/29 Feb) dan sumber waktu tunggal
   `lib/core/utils/waktu.dart` (bisa dikunci saat uji — uji tidak boleh bergantung tanggal nyata).
2. Data pengguna tinggal di perangkat; sinkron bersifat pilihan, isinya tersandi di perangkat.
3. Kaitan `*_uid` antar-tabel mengikuti urutan jalur sinkron (induk sebelum anak).
4. Teks untuk pengguna memakai sapaan netral ("Anda") — tanpa nama pribadi, supaya layak
   diunggah ke Play Store.
5. Setiap rilis: naikkan versi di **dua** tempat (`pubspec.yaml` + `lib/core/versi.dart`),
   analyze bersih, suite hijau, sidik SHA-256 APK dicatat.
