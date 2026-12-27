# Panduan audit eksternal (untuk auditor / model lain)

Dokumen ini menjelaskan cara memeriksa repo ini dengan cepat dan jujur: apa yang bisa
diverifikasi sendiri, di mana kodenya, dan **celah mana yang sudah diketahui** supaya
tidak dilaporkan sebagai temuan baru.

## 1 · Batas audit

- **Isi repo:** aplikasi Android (Dart/Flutter) + plugin kanal Keystore + uji + alat audit.
- **Bukan isi repo:** kode server API (`/v1/...` — pendaftaran, masuk, amplop kunci,
  pencabutan perangkat) dan server sinkron (`/sinkron`). Keduanya layanan terpisah.
- **Tidak ada versi web.** `web/` hanya kerangka bawaan Flutter (`index.html` + ikon) dan
  tidak ada satu pun `kIsWeb` di `lib/`. Basis data dibuka lewat berkas native (`dart:io`).
- Keystore rilis dan `android/key.properties` memang tidak ada (rahasia tanda tangan).

## 2 · Peta kode yang paling penting

| Berkas | Alasan dibaca |
|---|---|
| `lib/data/database/tabel.dart` | definisi 90 tabel Drift (sumber kebenaran skema) |
| `lib/data/database/database.dart` | `schemaVersion` (23), `onUpgrade`, indeks, seed, peta `uidKategoriBawaan` |
| `lib/core/sinkron/registri_sinkron.dart` | 83 jalur sinkron: urutan induk→anak, kolom uid, `saring` |
| `lib/core/sinkron/sinkron_semua.dart` | mesin sinkron: tarik/kirim, kaitan `*_uid`, penahanan, konflik |
| `lib/core/sinkron/enkripsi_perangkat.dart` | AES-256-GCM isi catatan sebelum naik ke server |
| `lib/core/sinkron/kunci_sinkron.dart`, `pembungkus_perangkat.dart` | amplop kunci (MDEK) & pembungkusan per sandi akun |
| `lib/core/akun/klien_akun.dart` | titik sambungan API v2 (`/v1/...`) |
| `lib/app_router.dart` | 131 rute go_router (dasar alat audit layar) |
| `lib/features/**` | 139 layar; 26 folder fitur |
| `packages/lifeos_brankas/` | kanal Android Keystore untuk menyimpan kunci |

## 3 · Perintah verifikasi (semua bisa dijalankan auditor)

```bash
flutter pub get
flutter analyze lib test                        # harus: No issues found
flutter test                                    # harus: 1585 lulus, 1 dilewati
flutter test tool/audit_semua_layar_test.dart   # 131 rute × 2 putaran → 131/131 ok
flutter test tool/audit_simpan_semua_test.dart  # 105 jalur simpan: lolos / ditolak aturan / bug

# hitung sendiri angka di README
ls lib/features/**/*_screen.dart | wc -l            # 139 layar
grep -c "JalurSinkron(" lib/core/sinkron/registri_sinkron.dart
grep -n "schemaVersion" lib/data/database/database.dart
```

Uji tidak boleh bergantung tanggal nyata: sumber waktu tunggal ada di
`lib/core/utils/waktu.dart` (`waktuSekarang()`, `pakaiSumberWaktu(...)`).

## 4 · Celah yang SUDAH diketahui (jangan dilaporkan sebagai temuan baru)

1. **26 dari 139 layar belum punya uji kelas-langsung** (keberadaan rute & rendernya sudah
   diuji alat jelajah 131 rute, tetapi logika tiap layar belum diuji satu per satu).
2. **PRD: 1 butir belum (FR-39), 1 sebagian (FR-59)** — rinciannya di `docs/STATUS_FITUR.md`.
   Catatan: angka di dokumen itu disusun 6 Okt 2026 (147 selesai · 4 sebagian · 1 belum);
   penilaian ulang 27 Des 2026 menjadi **150 selesai · 1 sebagian · 1 belum**.
3. **2 butir peta fitur** kolom `rute`-nya masih berupa kalimat, bukan nama rute.
4. **61 `DateTime.now()`** masih ada di layar (belum semuanya lewat `waktuSekarang()`).
5. **1 `catch` kosong** di kode produksi.
6. **Server sinkron tidak punya daftar putih nama tabel** — `/sinkron` menerima nama tabel
   apa pun per akun (dibatasi kuota ukuran & jumlah catatan). Ini keputusan sadar supaya
   menambah tabel cukup di aplikasi; validasi nama tabel adalah rencana lanjutan.
7. **Sinkron hanya menguji di memori** (dua basis data + server tiruan). Uji lawan server
   sungguhan ada di `tool/uji_live_*.dart` dan dijalankan manual.
8. **`web/` tidak dipakai** dan `demo/` hanya tangkapan layar.

## 5 · Yang bukan temuan (jangan salah tuduh)

- `127.0.0.1` di `klien_akun.dart` / `network_security_config.xml` → alamat lokal untuk
  pengembangan, bukan server produksi yang bocor.
- `1.000.000.099` di `perencana_pengingat.dart` → penanda uji, bukan nomor telepon asli.
- `database.g.dart` (2,9 MB) → berkas terbangkit Drift, sengaja ikut supaya repo bisa
  dibangun tanpa menjalankan build_runner lebih dulu.
- `android/key.properties.example` → hanya contoh, berisi `GANTI_SANDI_...`.

## 6 · Keamanan repo

Repo bersifat **privat**. Sudah diperiksa: tidak ada token, kunci privat, keystore,
maupun berkas `.env` di 666 berkas terlacak; `android/key.properties` diabaikan lewat
`android/.gitignore`; artefak build (`build/`, `*.apk`) dan `.dart_tool/` diabaikan.
