/// Angka kartu pilar Kesehatan & Keluarga di layar Hari Ini.
///
/// Sebelumnya kedua kartu menulis "Modul kesehatan/keluarga menyusul" padahal
/// modulnya sudah ada. Berkas ini membaca modul yang sudah ada supaya kartu
/// menampilkan angka nyata (air, aktivitas, obat hari ini; anggota keluarga &
/// tugas terbuka). Kalau memang belum ada catatan, kartu tetap menulis
/// "Belum ada data" — tidak pernah angka contoh.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/hari_ini/model_hari_ini.dart';
import '../../core/hari_ini/penyusun_hari_ini.dart';
import '../../core/utils/waktu.dart';
import '../../data/repository/kesehatan_repository.dart';
import '../kesehatan/provider_kesehatan.dart';
import '../keluarga/keluarga_providers.dart';

/// Kesehatan: berapa dari 3 catatan hari ini (air, aktivitas, obat) yang ada.
final pilarKesehatanProvider = FutureProvider<NilaiPilar?>((ref) async {
  try {
    final kes = ref.watch(kesehatanRepoProvider);
    final obat = ref.watch(obatRepoProvider);
    final kini = waktuSekarang();
    final air = await kes.ringkasanAir(acuan: kini);
    final aktivitas = await kes.ringkasanAktivitas(acuan: kini);
    final obatHariIni = await obat.ringkasanHariIni(hari: kini);

    final bagian = <String>[];
    if (air.adaCatatan) bagian.add('Air ${formatMl(air.totalMl)}');
    if (aktivitas.menitHariIni > 0) {
      bagian.add('Aktivitas ${formatDurasiMenit(aktivitas.menitHariIni)}');
    }
    if (obatHariIni.adaJadwal) {
      bagian.add(
          'Obat ${obatHariIni.jumlahDiminum}/${obatHariIni.jumlahJadwal}');
    }
    if (bagian.isEmpty) {
      return const NilaiPilar(
        pilar: Pilar.health,
        angka: 'Belum ada data',
        keterangan: 'Belum ada catatan air, aktivitas, atau obat hari ini',
        belumAdaData: true,
        rute: '/kesehatan',
      );
    }
    return NilaiPilar(
      pilar: Pilar.health,
      angka: 'Catatan hari ini: ${bagian.length} dari 3',
      keterangan: bagian.join(' · '),
      tingkat: TingkatPrioritas.hijau,
      rute: '/kesehatan',
    );
  } catch (_) {
    return null;
  }
});

/// Keluarga: jumlah anggota aktif + tugas yang belum selesai.
final pilarKeluargaProvider = FutureProvider<NilaiPilar?>((ref) async {
  try {
    final repo = ref.watch(repoKeluargaProvider);
    final beban = await repo.ringkasBeban();
    final anggota = beban.length;
    if (anggota == 0) {
      return const NilaiPilar(
        pilar: Pilar.family,
        angka: 'Belum ada data',
        keterangan: 'Belum ada anggota keluarga tercatat',
        belumAdaData: true,
        rute: '/keluarga',
      );
    }
    final tugasTerbuka =
        beban.fold<int>(0, (jumlah, a) => jumlah + a.jumlahTugas);
    return NilaiPilar(
      pilar: Pilar.family,
      angka: '$anggota anggota · $tugasTerbuka tugas belum selesai',
      keterangan: 'dari modul Keluarga',
      tingkat: tugasTerbuka == 0
          ? TingkatPrioritas.hijau
          : TingkatPrioritas.kuning,
      rute: '/keluarga',
    );
  } catch (_) {
    return null;
  }
});
