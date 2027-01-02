# Arsitektur state: satu aturan, dua alat (P3-6)

Status: **aturan ditulis 2 Jan 2027** (audit P3-3 / P3-6 "dua paradigma state bercampur").
Angka di bawah dihitung dari kode, bukan perkiraan — jalankan `tool/hitung_state.sh`.

## Aturannya

| Jenis state | Alat | Contoh |
|---|---|---|
| Data aplikasi (basis data, repo, sinkron, akun, pengaturan) | **Riverpod provider** | `ref.watch(daftarTagihanProvider)` |
| State UI lokal yang mati bersama layarnya | **`setState` di `ConsumerStatefulWidget`** | isi `TextEditingController`, tab terpilih, dialog terbuka, `_memuat` sesaat |
| Widget murni tampilan tanpa data aplikasi | `StatelessWidget` / `StatefulWidget` biasa | kartu, dialog, animasi |

Yang **tidak** boleh: memuat data repositori ke dalam `setState` lalu menyimpannya sebagai
field layar, bila data itu juga dipakai layar lain (itulah pencampuran yang dicatat audit).
Layar seperti itu seharusnya `ref.watch` sebuah provider (`FutureProvider` / `NotifierProvider`),
sehingga data tidak disalin dua kali dan tidak basi saat layar lain mengubahnya.

## Keadaan sekarang (diperiksa 2 Jan 2027, setelah gelombang 1)

- layar memakai Riverpod (`ConsumerWidget` / `ConsumerStatefulWidget`): **146**
- layar `StatefulWidget` biasa (murni tampilan): **12**
- layar yang memakai **`setState` + `ref.read`** (kandidat migrasi bertahap): **118**
  (baseline sebelum gelombang 1: 136)
- berkas yang sudah memakai provider asinkron (`FutureProvider` / `StreamProvider` /
  `NotifierProvider`): **45** (baseline 21)

## Rencana bertahap (belum selesai)

Migrasi 136 layar tidak dikerjakan sekaligus — tiap layar punya uji sendiri dan risiko
regresi tampilan. Urutan yang dipakai: layar yang datanya juga dipakai layar lain lebih dulu
(mis. layar daftar → layar detail → layar formulir), satu gelombang = satu commit, dan
angkanya diperiksa dengan `tool/hitung_state.sh` supaya kemajuan bisa diukur.

Menulis "selesai" untuk P3-6 hanya boleh kalau angka kandidat (136) benar-benar turun
sampai 0 — bukan karena aturannya sudah ditulis.

## Gelombang 1 — 2 Jan 2027 (6 layar)

Data yang dulu dimuat `initState` → `setState` sekarang lewat `FutureProvider.autoDispose`:

| Layar | Provider |
|---|---|
| `laporan/proyeksi_arus_kas_screen.dart` | `proyeksiArusKasProvider` (family: acuan, jumlahBulan) |
| `laporan/skor_disiplin_screen.dart` | `skorDisiplinProvider` (family: acuan) |
| `laporan/kenaikan_tagihan_screen.dart` | `kenaikanTagihanProvider` (family: ambangPersen) |
| `kesehatan/rekap_obat_screen.dart` | `rekapObatProvider` (family: hari) |
| `pengetahuan/pengetahuan_hub_screen.dart` | `ringkasanPengetahuanProvider` (family: kini) |
| `kesehatan/temuan_screen.dart` | `temuanKesehatanProvider` (family: kini) |

Semua kunci widget (`Key('rekap_kosong')`, `proyeksi_total`, `temuan_…`) dipertahankan;
keadaan galat ditampilkan sebagai kartu/teks, bukan layar kosong. Bukti: analyze bersih,
suite 1.730 lulus / 4 dilewati / 0 gagal, `tool/hitung_state.sh` → 136 → 130 kandidat.

Jebakan yang kena: Riverpod 3 memakai `async.value` (bukan `valueOrNull`), dan variabel
lokal tidak boleh diawali `_` (aturan lint) — nama field lama `_baris`/`_temuan` harus
diganti saat jadi variabel lokal.

## Sisa (belum)

130 layar kandidat belum dimigrasi. Gelombang berikutnya mengikuti urutan yang sama:
satu gelombang = satu commit, angka diperiksa dengan `tool/hitung_state.sh`.

## Gelombang 2 — 2 Jan 2027 (4 layar)

| Layar | Provider |
|---|---|
| `kesehatan/kartu_darurat_screen.dart` | `profilDaruratProvider` (status kunci perangkat tetap state UI) |
| `laporan/statistik_pembayaran_screen.dart` | `statistikPembayaranProvider` (family: acuan) |
| `laporan/denda_terhindarkan_screen.dart` | `dendaTerhindarkanProvider` (family: acuan) + invalidate setelah simpan aturan |
| `tagihan/pola_bayar_screen.dart` | `polaBayarProvider` (family: db) + invalidate setelah ubah saklar/terapkan usul |

Kandidat 130 → 126, berkas provider asinkron 27 → 31. Suite 1.730 lulus / 4 dilewati / 0 gagal.

Jebakan penting gelombang ini (sudah dicatat di skill):
- **Provider di dalam `ProviderScope` yang widget-nya dipakai ulang tidak otomatis disegarkan.**
  Bila data bisa berubah di layar lain, layar perlu `ref.invalidate(provider)` saat dibuka
  (`addPostFrameCallback` di `initState`) atau setelah aksi yang mengubah data.
- Metode bantu (`_kartu…`, getter) yang dulu membaca field layar kini membaca provider sendiri
  lewat `ref.watch(...).requireValue` — atau menerima nilai lewat parameter.
- Rencana awal 10 layar; `pembelajaran_screen.dart` dibatalkan setelah rename otomatis bentrok
  dengan identifier lain — dikembalikan ke keadaan sebelumnya (tidak diklaim).

## Gelombang 3 — 2 Jan 2027 (3 layar)

| Layar | Provider |
|---|---|
| `pengetahuan/pembelajaran_screen.dart` | `pembelajaranProvider` (family: kini) |
| `pengetahuan/tautan_screen.dart` | `tautanPengetahuanProvider` (family: kini) — `_butir` dibaca dari provider |
| `kesehatan/suasana_screen.dart` | `suasanaProvider` (family: kini) |

Kandidat 126 → 123, berkas provider asinkron 31 → 34. Suite 1.730 lulus / 4 dilewati / 0 gagal.

Catatan: `pembelajaran_screen.dart` yang gagal di gelombang 2 dikerjakan ulang dengan
penggantian teks tepat (tanpa rename regex) — berhasil. Semua layar gelombang ini memakai
`ref.invalidate` saat dibuka + setelah simpan/hapus (pelajaran gelombang 2).

## Gelombang 4 — 2 Jan 2027 (3 layar) + ukuran yang lebih jujur

| Layar | Provider |
|---|---|
| `pengetahuan/bacaan_screen.dart` | `bacaanProvider` (family: kini); saringan tetap state UI |
| `kesehatan/gejala_screen.dart` | `gejalaProvider` (daftar + paling sering) |
| `kesehatan/makan_screen.dart` | `makanProvider` (family: kini); `_catatan` di dialog dibaca lewat provider |

Angka kasar `setState + ref.read` hanya turun 123 → 122 walau 3 layar dimigrasi: layar yang
masih punya dialog/formulir tetap memakai `setState` (state UI) dan `ref.read` (aksi) — itu sah
menurut aturan. Karena itu ukuran kemajuan yang dipakai sekarang:

**`pola lama (_muat + setState)` = 65 berkas** (dihitung `tool/hitung_state.sh`).
Angka inilah yang harus turun ke 0 sebelum P3-6 boleh disebut SELESAI.

## Gelombang 5 — 2 Jan 2027 (2 layar)

| Layar | Provider |
|---|---|
| `kesehatan/peringatan_dini_screen.dart` | `peringatanDiniProvider` (ambang + daftar; simpan ambang → invalidate) |
| `aksi/aksi_hub_screen.dart` | `aksiHubProvider` (6 hitungan; pembacaan tidak berhasil → "Belum ada data") |

Ukuran kemajuan: **pola lama (`_muat` + setState) 65 → 63 berkas**; provider asinkron 37 → 39.

Jebakan baru: uji `v2_aksi_test.dart` memindai kata terlarang III-11 (`kamu`, `gagal`, `skor`, …)
di **seluruh berkas modul aksi, termasuk komentar** — komentar yang memakai kata "gagal" membuat
uji merah. Tulis "pembacaan tidak berhasil", bukan "gagal baca".

## Gelombang 6 — 2 Jan 2027 (3 layar, termasuk 1 formulir)

| Layar | Provider |
|---|---|
| `laporan/kesehatan_laporan_bulanan` → `kesehatan/laporan_kesehatan_bulanan_screen.dart` | `laporanKesehatanBulananProvider` (family: kini, bulan) — daftar bulan + laporan |
| `perjalanan/perjalanan_screen.dart` | `perjalananProvider` (daftar + ringkasan; galat dibawa di record) |
| `kesehatan/profil_kesehatan_screen.dart` **formulir** | `profilKesehatanProvider` + `ref.listenManual(..., fireImmediately: true)` mengisi `TextEditingController` SEKALI |

Ukuran kemajuan: **pola lama (`_muat` + setState) 63 → 60 berkas**; provider asinkron 39 → 42.

Resep untuk layar FORMULIR (pengendali teks): formulir tetap memegang controller-nya; nilai
provider diisikan sekali lewat `ref.listenManual(provider, ..., fireImmediately: true)` dengan
penjaga `bool _terisi` supaya simpul tidak menimpa ketikan pengguna saat provider menyegar ulang.
Setelah simpan: `ref.invalidate(provider)` lalu `await ref.read(provider.future)`.

## Gelombang 7 — 2 Jan 2027 (2 layar/formulir)

| Layar | Provider |
|---|---|
| `pengaturan/fr152_pengaturan.dart` — bagian **Kurs** | `kursProvider`; ambil dari jaringan & isi manual → invalidate |
| `rumah/form_aset_fisik_screen.dart` **formulir** | `asetFisikProvider` (family: id) + `ref.listenManual` mengisi pengendali sekali (`_terisi`) |

Ukuran kemajuan: **pola lama (`_muat` + setState) 60 → 58 berkas**; provider asinkron 42 → 43.

Jebakan: tipe baris Drift (`AsetData`, `ProfilKesehatanData`) harus diimpor dari
`data/database/database.dart` — tidak ikut terekspor lewat repositori.

## Gelombang 8 — 2 Jan 2027 (2 layar)

| Layar | Provider |
|---|---|
| `ibadah/rekap_sholat_screen.dart` | `rekapSholatProvider` (family: simpan, jam, hari) — dulu layar `StatefulWidget` biasa, kini `ConsumerStatefulWidget` |
| `laporan/rekap_tahunan_screen.dart` | `rekapTahunanBarisProvider` (family: `AppDatabase`); pemilihan tahun tetap filter tampilan |

Ukuran kemajuan: **pola lama (`_muat` + setState) 58 → 56 berkas**; provider asinkron 43 → 45.

Jebakan: mengubah layar jadi `ConsumerStatefulWidget` menuntut `ProviderScope` di pengujian yang
memompa layar langsung — 4 uji `test/rekap_sholat_test.dart` merah sampai pembantunya dibungkus
`ProviderScope`. Jam acuan (`late final DateTime _jamAcuan`) wajib, kalau tidak kunci provider
berubah tiap build → baca ulang tanpa henti.
