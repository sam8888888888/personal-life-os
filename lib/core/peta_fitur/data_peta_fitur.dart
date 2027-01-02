/// Peta 152 fitur PRD v3.1 beserta statusnya — dipakai layar "Semua Fitur".
///
/// Sumber: PRD_PERSONAL_LIFE_OS_MASTER_v3.1.md + SISA_FITUR_PRD_v3_1.md,
/// ditambah pekerjaan Ron 19–21 Sep 2026. Ditandai JUJUR: SELESAI hanya
/// untuk yang ada kode + uji dan sudah diverifikasi.
library;

import '../utils/bahasa.dart';

part 'peta/peta_fitur_01.dart';
part 'peta/peta_fitur_02.dart';
part 'peta/peta_fitur_03.dart';

enum StatusFitur { selesai, sebagian, belum }

class ButirFitur {
  const ButirFitur({
    required this.id,
    required this.nama,
    required this.modul,
    required this.fase,
    required this.status,
    this.catatan = '',
    this.rincian = '',
    this.rute,
  });

  final String id;
  final String nama;
  final String modul;
  final String fase;
  final StatusFitur status;
  final String catatan;

  /// Keterangan panjang dari PRD (ditampilkan saat butir dibuka).
  final String rincian;

  /// Rute layar, bila fiturnya sudah punya layar di aplikasi.
  final String? rute;
}

/// Seluruh butir PRD, urut per modul lalu per nomor fitur.
List<ButirFitur> petaFitur = <ButirFitur>[
  ..._peta01,
  ..._peta02,
  ..._peta03,
];

/// Ringkasan jumlah per status (dihitung dari daftar di atas).
Map<StatusFitur, int> ringkasanPetaFitur() {
  final hasil = <StatusFitur, int>{
    StatusFitur.selesai: 0,
    StatusFitur.sebagian: 0,
    StatusFitur.belum: 0,
  };
  for (final b in petaFitur) {
    hasil[b.status] = (hasil[b.status] ?? 0) + 1;
  }
  return hasil;
}

