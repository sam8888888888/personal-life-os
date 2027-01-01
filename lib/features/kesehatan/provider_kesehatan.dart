/// Provider khusus modul kesehatan (FR-101/102/103/106/111).
///
/// Sengaja ditaruh di folder fitur ini — bukan di `lib/core/providers/` —
/// supaya berkas bersama tidak perlu disentuh saat modul kesehatan bertambah.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/kesehatan/health_connect.dart';
import '../../core/kesehatan/impor_kesehatan.dart';
import '../../core/providers/app_providers.dart';
import '../../data/repository/kesehatan_repository.dart';
import '../../data/repository/kalori_repository.dart';
import '../../data/repository/obat_repository.dart';
import 'pengingat_jadwal_obat.dart';

/// Penyimpanan & hitungan kesehatan (ukuran tubuh, aktivitas, tidur, air).
final kesehatanRepoProvider = Provider<KesehatanRepository>(
  (ref) => KesehatanRepository(ref.watch(databaseProvider)),
);

/// Penyimpanan obat, jadwal minum & catatan minum.
final obatRepoProvider = Provider<ObatRepository>(
  (ref) => ObatRepository(ref.watch(databaseProvider)),
);

/// FR-54 — izin pengingat obat (saklar tersimpan di tabel `pengaturan`).
final izinPengingatObatProvider = Provider<IzinPengingatObat>(
  (ref) => IzinPengingatObat(ref.watch(databaseProvider)),
);

/// Jemhatan Health Connect (hanya membaca). Bisa diganti tiruan saat uji.
final healthConnectProvider = Provider<HealthConnect>(
  (ref) => const HealthConnect(),
);

/// Penyimpan hasil impor Health Connect ke basis data lokal.
final imporKesehatanProvider = Provider<ImporKesehatan>(
  (ref) => ImporKesehatan(
    db: ref.watch(databaseProvider),
    kesehatan: ref.watch(kesehatanRepoProvider),
  ),
);

/// Menu Kalori: profil (BMR), pembakaran aktivitas, kalori makanan.
final kaloriRepoProvider = Provider<KaloriRepository>(
  (ref) => KaloriRepository(
    ref.watch(databaseProvider),
    ref.watch(pengaturanRepoProvider),
  ),
);
