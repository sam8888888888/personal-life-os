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

## Keadaan sekarang (baseline 2 Jan 2027)

- layar memakai Riverpod (`ConsumerWidget` / `ConsumerStatefulWidget`): **146**
- layar `StatefulWidget` biasa (murni tampilan): **12**
- layar yang memakai **`setState` + `ref.read`** (kandidat migrasi bertahap): **136**
- berkas yang sudah memakai provider asinkron (`FutureProvider` / `StreamProvider` /
  `NotifierProvider`): **21**

## Rencana bertahap (belum selesai)

Migrasi 136 layar tidak dikerjakan sekaligus — tiap layar punya uji sendiri dan risiko
regresi tampilan. Urutan yang dipakai: layar yang datanya juga dipakai layar lain lebih dulu
(mis. layar daftar → layar detail → layar formulir), satu gelombang = satu commit, dan
angkanya diperiksa dengan `tool/hitung_state.sh` supaya kemajuan bisa diukur.

Menulis "selesai" untuk P3-6 hanya boleh kalau angka kandidat (136) benar-benar turun
sampai 0 — bukan karena aturannya sudah ditulis.
