# Uji di HP nyata — daftar periksa (2 Jan 2027)

Dokumen ini untuk butir yang **tidak bisa dibuktikan di server/emulator** tanpa
WorkManager + Keystore sungguhan: **FR-128** (brankas dokumen), **FR-137**
(cadangan otomatis), **Health Connect** (impor langkah/detak/tidur), dan
**notifikasi terjadwal**. Semua yang bisa diuji otomatis sudah diuji
(`flutter test`, 1.735 uji).

Cara pakai: pasang APK rilis, lalu jalankan butir di bawah. Catat tanggal &
hasil apa adanya. Status fitur di `docs/STATUS_FITUR.md` baru boleh dinaikkan
ke SELESAI setelah butirnya terbukti.

## FR-137 · Cadangan otomatis (WorkManager)

1. Pengaturan → Cadangan → **nyalakan** "Cadangan otomatis", jeda **1 hari**.
2. Pastikan langsung ada satu berkas `plo_backup_YYYYMMDD_HHMM.json` di folder
   dokumen aplikasi (tekan "Cadangan sekarang" untuk melihat daftarnya).
3. Tutup aplikasi (keluarkan dari daftar recent), lalu **kunci layar** dan
   biarkan HP diam ± 30 menit (Android menjalankan pekerjaan berkala paling
   cepat ± 15 menit setelah didaftarkan).
4. Buka aplikasi → "Terakhir dibuat" harus bertambah (bukan tanggal kemarin).
5. **Reboot HP**, tunggu ± 30 menit tanpa membuka aplikasi, lalu buka →
   "Terakhir dibuat" lagi-lagi bertambah.
6. Periksa keutuhan manual: hasilnya harus "utuh", jumlah baris > 0.
7. Nyalakan lewat 4 hari dengan jeda 1 hari → **hanya 3 cadangan otomatis
   terbaru** yang tersisa; cadangan buatan Anda sendiri tidak terhapus.

Yang gagal ditandai apa adanya: kalau berkas tidak bertambah, laporkan ke
Aaron — kemungkinan pembatasan baterai/WorkManager pada ROM itu.

## FR-128 · Brankas dokumen + masa berlaku

1. Dokumen → tambah dokumen (mis. "STNK", berlaku sampai bulan depan) →
   simpan.
2. Buka dokumen → **Lampirkan foto** → pilih gambar. Berkas harus tersimpan
   **terenkripsi** (di folder `lampiran/` berekstensi `.enc`).
3. Tutup & buka lagi aplikasi → **buka lampiran** harus menampilkan gambar
   yang sama persis.
4. Hapus dokumen → lampiran & berkasnya harus ikut hilang (tidak ada sisa
   berkas yatim di folder).
5. Nyalakan pengingat masa berlaku → harus muncul pengingat H-30/H-7/H-1 dan
   lagi setelah aplikasi ditutup (itu pekerja latar `plo.pengingat.sinkron`).

## Health Connect (impor langkah / detak jantung / tidur)

1. Pasang Health Connect (Play Store) dan isi izin dari aplikasi.
2. Kesehatan → Impor kesehatan → pilih "Langkah" → setujui 3 izin.
3. Data langkah 7 hari harus masuk; **impor kedua** harus idempoten (tidak
   menggandakan baris).

## Notifikasi terjadwal (pengingat)

1. Buat pengingat tagihan/obat 2 menit lagi.
2. Tutup aplikasi → notifikasi harus berbunyi pada jam itu.
3. Reboot HP tanpa membuka aplikasi → notifikasi tetap berbunyi.
4. Cabut izin "alarm & pengingat" (Android 14+) → layar Pengingat harus
   mengatakan "waktunya bisa bergeser beberapa menit" dan notifikasi tetap
   muncul (mode inexact, bukan hilang).

## Keamanan data lama (SQLCipher)

1. Pasang APK baru **di atas** pemasangan lama → data lama harus terbaca
   (migrasi basis data terenkripsi).
2. Tutup paksa aplikasi → buka lagi → masih bisa masuk (PIN tidak hilang).
