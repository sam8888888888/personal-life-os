/// FR-146 — Annual Life Review ("Your Year in Life").
///
/// Kriteria terima PRD: "Membutuhkan data ≥6 bulan; hasil hanya ditampilkan bila
/// datanya cukup (**bukan dibuat-buat**)". Karena itu [TinjauanTahun.cukupData]
/// diperiksa lebih dulu, dan bila belum cukup hanya pesan jujur yang diberikan —
/// angka tidak dipaksa muncul.
///
/// Angka diambil dari [BahanAnalitik] yang sama dengan analitik (FR-141),
/// tinjauan pekan (FR-144) dan laporan bulanan (FR-145), supaya tidak ada angka
/// berbeda antar layar.
library;

import 'bahan_analitik.dart';
import '../utils/bahasa.dart';

/// Satu fakta pada sebuah pilar.
class FaktaTahun {
  const FaktaTahun({required this.label, required this.nilai, this.satuanUangSen});

  final String label;
  final String nilai;

  /// Bila terisi, [nilai] diabaikan tampilan dan yang dipakai angka sen ini.
  final int? satuanUangSen;
}

/// Satu pilar kehidupan (Keuangan, Kesehatan, Ibadah, …).
class PilarTahun {
  const PilarTahun({
    required this.nama,
    required this.ikon,
    required this.fakta,
    this.catatan,
  });

  final String nama;
  final String ikon;
  final List<FaktaTahun> fakta;

  /// Catatan jujur bila ada bagian yang belum bisa dihitung.
  final String? catatan;

  bool get adaIsi => fakta.any((f) => f.nilai != '—' || f.satuanUangSen != null);
}

/// Hasil tinjauan satu tahun.
class TinjauanTahun {
  const TinjauanTahun({
    required this.tahun,
    required this.cukupData,
    required this.pesan,
    required this.pilar,
    required this.bulanTercatat,
  });

  final int tahun;
  final bool cukupData;

  /// Pesan yang selalu ada: alasannya bila belum cukup, atau ringkasannya.
  final String pesan;
  final List<PilarTahun> pilar;
  final int bulanTercatat;
}

/// Susun tinjauan tahun [tahun] dari [bahan] (rentang 1 Jan–31 Des tahun itu)
/// dan [bulanTercatat] = jumlah bulan dalam tahun itu yang punya catatan.
TinjauanTahun susunTinjauanTahun({
  required int tahun,
  required BahanAnalitik bahan,
  required int bulanTercatat,
  int minimalBulan = 6,
}) {
  if (bulanTercatat < minimalBulan) {
    return TinjauanTahun(
      tahun: tahun,
      cukupData: false,
      bulanTercatat: bulanTercatat,
      pesan:
          tr('Tinjauan tahunan baru bisa ditampilkan setelah ada data minimal {p1} bulan. Sepanjang {p2} ini baru {p3} bulan yang punya catatan — angkanya belum ditampilkan supaya tidak menyesatkan.', {'p1': minimalBulan.toString(), 'p2': tahun.toString(), 'p3': bulanTercatat.toString()}),
      pilar: const <PilarTahun>[],
    );
  }

  final pengeluaranPerBulan =
      bulanTercatat == 0 ? 0 : (bahan.pengeluaranSen / bulanTercatat).round();
  final menitTidurRata = bahan.tidurRataMenit;

  final keuangan = PilarTahun(
    nama: tr('Keuangan'),
    ikon: 'uang',
    fakta: [
      FaktaTahun(label: tr('Uang keluar'), nilai: '', satuanUangSen: bahan.pengeluaranSen),
      FaktaTahun(label: tr('Uang masuk'), nilai: '', satuanUangSen: bahan.pemasukanSen),
      FaktaTahun(
          label: tr('Selisih masuk − keluar'),
          nilai: '',
          satuanUangSen: bahan.arusKasSen),
      FaktaTahun(label: tr('Pengeluaran rata-rata per bulan'), nilai: '', satuanUangSen: pengeluaranPerBulan),
      FaktaTahun(label: tr('Tagihan dibayar'), nilai: '${bahan.tagihanLunas}'),
      FaktaTahun(label: tr('Transaksi tercatat'), nilai: '${bahan.transaksiBaru}'),
    ],
  );

  final kesehatan = PilarTahun(
    nama: tr('Kesehatan'),
    ikon: 'kesehatan',
    fakta: [
      FaktaTahun(label: tr('Malam tidur tercatat'), nilai: '${bahan.malamTidurTercatat}'),
      FaktaTahun(
        label: tr('Rata-rata tidur per malam'),
        nilai: menitTidurRata == null
            ? '—'
            : '${(menitTidurRata / 60).toStringAsFixed(1)} jam',
      ),
      FaktaTahun(label: tr('Hari beraktivitas'), nilai: '${bahan.hariAktivitas}'),
      FaktaTahun(label: tr('Total menit aktivitas'), nilai: '${bahan.menitAktivitas}'),
      FaktaTahun(label: tr('Catatan medis'), nilai: '${bahan.catatanMedis}'),
    ],
  );

  final ibadah = PilarTahun(
    nama: tr('Ibadah'),
    ikon: 'ibadah',
    fakta: [
      FaktaTahun(label: tr('Hafalan baru'), nilai: '${bahan.hafalanBaru}'),
      FaktaTahun(label: tr('Zakat tersalurkan'), nilai: '', satuanUangSen: bahan.zakatSen),
    ],
  );

  final pengetahuan = PilarTahun(
    nama: tr('Pengetahuan'),
    ikon: 'pengetahuan',
    fakta: [
      FaktaTahun(label: tr('Catatan dibuat'), nilai: '${bahan.catatanPengetahuan}'),
      FaktaTahun(label: tr('Bacaan selesai'), nilai: '${bahan.bacaanSelesai}'),
      FaktaTahun(label: tr('Menit belajar'), nilai: '${bahan.pembelajaranMenit}'),
      FaktaTahun(label: tr('Kartu diulang'), nilai: '${bahan.kartuDiulang}'),
    ],
  );

  final ritme = PilarTahun(
    nama: tr('Ritme & tujuan'),
    ikon: 'ritme',
    fakta: [
      FaktaTahun(label: tr('Tujuan selesai'), nilai: '${bahan.tujuanSelesai}'),
      FaktaTahun(label: tr('Tugas selesai'), nilai: '${bahan.tugasSelesai}'),
      FaktaTahun(label: tr('Tugas masih terbuka'), nilai: '${bahan.tugasTerbuka}'),
    ],
  );

  final rumah = PilarTahun(
    nama: tr('Rumah & aset'),
    ikon: 'rumah',
    fakta: [
      FaktaTahun(label: tr('Perawatan aset'), nilai: '${bahan.perawatanAset}'),
      FaktaTahun(label: tr('Biaya perawatan'), nilai: '', satuanUangSen: bahan.biayaPerawatanSen),
      FaktaTahun(
        label: tr('Kekayaan bersih'),
        nilai: bahan.kekayaanBersihSen == null ? '—' : '',
        satuanUangSen: bahan.kekayaanBersihSen,
      ),
    ],
    catatan: bahan.kekayaanBersihSen == null
        ? 'Kekayaan bersih belum bisa dihitung: aset/kewajiban belum diisi.'
        : null,
  );

  final pilar = [keuangan, kesehatan, ibadah, pengetahuan, ritme, rumah]
      .where((p) => p.adaIsi)
      .toList();

  return TinjauanTahun(
    tahun: tahun,
    cukupData: true,
    bulanTercatat: bulanTercatat,
    pesan:
        tr('Angka sepanjang {p1} dari {p2} bulan yang punya catatan. Sumbernya tabel yang sama dengan analitik & laporan bulanan.', {'p1': tahun.toString(), 'p2': bulanTercatat.toString()}),
    pilar: pilar,
  );
}
