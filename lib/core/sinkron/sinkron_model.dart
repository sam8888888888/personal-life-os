// Model bantu sinkron — dipecah dari sinkron_semua.dart (audit P3-5).
// Berkas ini bagian dari pustaka sinkron_semua.dart.
part of 'sinkron_semua.dart';

/// Batas per baris tetap jauh di bawah server's 64 KiB JSON limit after AES-GCM.
const int ukuranPotonganLampiranSinkron = 24 * 1024;
const String tabelPotonganLampiranSinkron = 'lampiran_biner';
const String _kunciShaLampiran = 'lampiran_sha256';
const String _kunciByteLampiran = 'lampiran_bytes';
const String _kunciJumlahPotonganLampiran = 'lampiran_chunks';

class _SumberLampiranSinkron {
  const _SumberLampiranSinkron({
    required this.uid,
    required this.file,
    required this.bytes,
    required this.sha256,
    required this.shaPotongan,
  });

  final String uid;
  final File file;
  final int bytes;
  final String sha256;
  final List<String> shaPotongan;

  int get jumlahPotongan => shaPotongan.length;
}

class _PotonganLampiranKeluar {
  const _PotonganLampiranKeluar({required this.sumber, required this.indeks});

  final _SumberLampiranSinkron sumber;
  final int indeks;

  Future<List<int>> baca() async {
    final RandomAccessFile raf = await sumber.file.open();
    try {
      final int posisi = indeks * ukuranPotonganLampiranSinkron;
      await raf.setPosition(posisi);
      final int sisa = sumber.bytes - posisi;
      return await raf.read(min(ukuranPotonganLampiranSinkron, sisa));
    } finally {
      await raf.close();
    }
  }
}

class _PotonganLampiranMasuk {
  const _PotonganLampiranMasuk({
    required this.file,
    required this.sha256,
    required this.sha256Potongan,
    required this.jumlah,
    required this.sidik,
    required this.revisi,
  });

  final File file;
  final String sha256;
  final String sha256Potongan;
  final int jumlah;
  final String sidik;
  final int revisi;
}

class _BarisMasuk {
  const _BarisMasuk(this.jalur, this.uid, this.butir, this.isi);

  final JalurSinkron jalur;
  final String uid;
  final Map<String, dynamic> butir;
  final Map<String, Object?> isi;
}

class _PersiapanImporLampiran {
  final Map<String, Map<String, Object?>> sidikMetadata =
      <String, Map<String, Object?>>{};
  final Map<String, Map<String, String>> sidikPotongan =
      <String, Map<String, String>>{};
  final Map<String, String> berkasLama = <String, String>{};
  final Set<String> uidDihapus = <String>{};
  final List<File> berkasBaru = <File>[];
}
