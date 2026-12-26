/// Audit OTOMATIS semua jalur SIMPAN-BARU (Aaron, 12 Okt 2026).
///
/// Menguji **jalur input data baru** (tanpa `id`) pada setiap fungsi simpan
/// repositori — inilah yang dijalani pengguna ketika menekan Simpan di menu.
/// Galat FOREIGN KEY / "tidak ditemukan" di sini = butuh baris induk dulu, BUKAN
/// bug. Yang dianggap bug: exception tak terduga (null check, No element,
/// constraint pada kolom wajib, dsb).
///
/// Pakai: flutter test tool/audit_simpan_semua_test.dart
library;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_life_os/core/ibadah/rencana_ibadah.dart';
import 'package:personal_life_os/core/keluarga/sub_akses.dart';
import 'package:personal_life_os/core/notifikasi/delegasi_whatsapp.dart';
import 'package:personal_life_os/core/perjalanan/perjalanan.dart';
import 'package:personal_life_os/core/rumah/aset_fisik.dart';
import 'package:personal_life_os/data/database/database.dart';
import 'package:personal_life_os/data/database/enkripsi_basisdata.dart';
import 'package:personal_life_os/data/model/enums.dart';
import 'package:personal_life_os/data/repository/aksi_repository.dart';
import 'package:personal_life_os/data/repository/anggaran_repository.dart';
import 'package:personal_life_os/data/repository/aset_repository.dart';
import 'package:personal_life_os/data/repository/catatan_harian_repository.dart';
import 'package:personal_life_os/data/repository/copilot_repository.dart';
import 'package:personal_life_os/data/repository/dana_persiapan_repository.dart';
import 'package:personal_life_os/data/repository/delegasi_repository.dart';
import 'package:personal_life_os/data/repository/dokumen_repository.dart';
import 'package:personal_life_os/data/repository/energi_repository.dart';
import 'package:personal_life_os/data/repository/gejala_repository.dart';
import 'package:personal_life_os/data/repository/hasil_lab_repository.dart';
import 'package:personal_life_os/data/repository/ibadah_lanjutan_repository.dart';
import 'package:personal_life_os/data/repository/imunisasi_repository.dart';
import 'package:personal_life_os/data/repository/jurnal_perjalanan_repository.dart';
import 'package:personal_life_os/data/repository/kategori_transaksi_repository.dart';
import 'package:personal_life_os/data/repository/kebiasaan_repository.dart';
import 'package:personal_life_os/data/repository/keluarga_repository.dart';
import 'package:personal_life_os/data/repository/kesehatan_repository.dart';
import 'package:personal_life_os/data/repository/kesehatan_ringkas_repository.dart';
import 'package:personal_life_os/data/repository/kotak_masuk_repository.dart';
import 'package:personal_life_os/data/repository/lampiran_repository.dart';
import 'package:personal_life_os/data/repository/langganan_repository.dart';
import 'package:personal_life_os/data/repository/medis_repository.dart';
import 'package:personal_life_os/data/repository/notifikasi_riwayat_repository.dart';
import 'package:personal_life_os/data/repository/obat_repository.dart';
import 'package:personal_life_os/data/repository/orang_repository.dart';
import 'package:personal_life_os/data/repository/patungan_repository.dart';
import 'package:personal_life_os/data/repository/pembayaran_kewajiban_repository.dart';
import 'package:personal_life_os/data/repository/pengaturan_repository.dart';
import 'package:personal_life_os/data/repository/pengeluaran_terencana_repository.dart';
import 'package:personal_life_os/data/repository/pengetahuan_repository.dart';
import 'package:personal_life_os/data/repository/perawatan_repository.dart';
import 'package:personal_life_os/data/repository/perjalanan_repository.dart';
import 'package:personal_life_os/data/repository/rencana_ibadah_repository.dart';
import 'package:personal_life_os/data/repository/rumah_repository.dart';
import 'package:personal_life_os/data/repository/rumah_tangga_repository.dart';
import 'package:personal_life_os/data/repository/sorotan_repository.dart';
import 'package:personal_life_os/data/repository/sub_akses_repository.dart';
import 'package:personal_life_os/data/repository/tagihan_repository.dart';
import 'package:personal_life_os/data/repository/tanggung_jawab_repository.dart';
import 'package:personal_life_os/data/repository/tautan_repository.dart';
import 'package:personal_life_os/data/repository/tinjauan_repository.dart';
import 'package:personal_life_os/data/repository/tumbuh_kembang_repository.dart';
import 'package:personal_life_os/data/repository/visi_repository.dart';

void main() {
  late AppDatabase db;
  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() async => db.close());

  test('semua jalur simpan-baru repositori', () async {
    final bug = <String>[];
    final aturan = <String>[];
    final lolos = <String>[];

    Future<void> coba(String label, Future<Object?> Function() aksi) async {
      try {
        await aksi();
        lolos.add(label);
      } catch (e) {
        final pesan = e.toString().split('\n').first;
        final teks = pesan.toLowerCase();
        final ramah = e is GalatBasisData ||
            teks.contains('belum') ||
            teks.contains('tidak masuk akal') ||
            teks.contains('bukan tabel yang dikenal') ||
            teks.contains('sudah tidak ada') ||
            pesan.contains('Invalid argument') ||
            pesan.contains('ArgumentError') ||
            pesan.contains('tidak ditemukan') ||
            pesan.contains('harus') ||
            pesan.contains('FOREIGN KEY') ||
            pesan.contains('belum') ||
            pesan.contains('Berkasnya tidak');
        (ramah ? aturan : bug).add('$label :: $pesan');
      }
    }

    await coba('AksiRepository.simpanTujuan', () => AksiRepository(db).simpanTujuan(nama: 'uji', targetTeks: 'uji', targetAngka: 1, satuan: 'uji', tanggalTarget: DateTime(2026, 10, 12), catatan: 'uji'));
    await coba('AksiRepository.simpanProyek', () => AksiRepository(db).simpanProyek(tujuanId: 1, nama: 'uji', catatan: 'uji', tenggat: DateTime(2026, 10, 12)));
    await coba('AksiRepository.simpanTugas', () => AksiRepository(db).simpanTugas(tujuanId: 1, proyekId: 1, nama: 'uji', catatan: 'uji', jatuhTempo: DateTime(2026, 10, 12), jamPengingat: 'uji', kustomHariN: 1));
    await coba('AksiRepository.simpanTugasCepat', () => AksiRepository(db).simpanTugasCepat('uji', jatuhTempo: DateTime(2026, 10, 12), jamPengingat: 'uji'));
    await coba('AksiRepository.tandaiSelesai', () => AksiRepository(db).tandaiSelesai(1));
    await coba('AnggaranRepository.simpan', () => AnggaranRepository(db).simpan(periode: 'uji', kategoriId: 1, batasSen: 1, catatan: 'uji'));
    await coba('AsetRepository.tambahAset', () => AsetRepository(db).tambahAset(nama: 'uji', institusi: 'uji', catatan: 'uji', idAset: 'uji'));
    await coba('AsetRepository.tambahKewajiban', () => AsetRepository(db).tambahKewajiban(nama: 'uji', sukuBungaPersenTahun: 1.0, minimumBayarSen: 1, tanggalJatuhTempoHari: 1, catatan: 'uji', idKewajiban: 'uji'));
    await coba('AsetRepository.simpanNilaiAset', () => AsetRepository(db).simpanNilaiAset(asetId: 1, bulan: 'uji', nilaiSen: 1, alasan: 'uji'));
    await coba('AsetRepository.simpanNilaiKewajiban', () => AsetRepository(db).simpanNilaiKewajiban(kewajibanId: 1, bulan: 'uji', nilaiSen: 1, alasan: 'uji'));
    await coba('CatatanHarianRepository.simpanIsi', () => CatatanHarianRepository(db).simpanIsi(DateTime(2026, 10, 12), 'uji', waktu: DateTime(2026, 10, 12)));
    await coba('CatatanHarianRepository.simpanRingkasanMesin', () => CatatanHarianRepository(db).simpanRingkasanMesin(DateTime(2026, 10, 12), 'uji', waktu: DateTime(2026, 10, 12)));
    await coba('CatatanHarianRepository.simpanSorotan', () => CatatanHarianRepository(db).simpanSorotan(DateTime(2026, 10, 12), <String>['uji'], waktu: DateTime(2026, 10, 12)));
    await coba('CatatanHarianRepository.simpanDenormalisasi', () => CatatanHarianRepository(db).simpanDenormalisasi(DateTime(2026, 10, 12), suasana: 1, tidurMenit: 1, energi: 1, waktu: DateTime(2026, 10, 12)));
    await coba('CopilotRepository.simpanKonfig', () => CopilotRepository(db).simpanKonfig(endpoint: 'uji', model: 'uji', kunci: 'uji', izin: false));
    await coba('DanaPersiapanRepository.tambah', () => DanaPersiapanRepository(db).tambah(nama: 'uji', targetSen: 1, tanggalTarget: DateTime(2026, 10, 12), catatan: 'uji'));
    await coba('DanaPersiapanRepository.tambahSetoran', () => DanaPersiapanRepository(db).tambahSetoran(danaUid: 'uji', jumlahSen: 1, tanggal: DateTime(2026, 10, 12), catatan: 'uji'));
    await coba('DelegasiRepository.catat', () => DelegasiRepository(db).catat(judul: 'uji', keNama: 'uji', nomor: 'uji', kanal: KanalDelegasi.values.first, teks: 'uji', waktu: DateTime(2026, 10, 12)));
    await coba('DokumenRepository.simpan', () => DokumenRepository(db).simpan(nama: 'uji', nomor: 'uji', pemilik: 'uji', terbit: DateTime(2026, 10, 12), berlakuSampai: DateTime(2026, 10, 12), berkasNama: 'uji', catatan: 'uji', idDokumen: 'uji'));
    await coba('DokumenRepository.tandaiDiperpanjang', () => DokumenRepository(db).tandaiDiperpanjang(1, berlakuSampaiBaru: DateTime(2026, 10, 12), kapan: DateTime(2026, 10, 12)));
    await coba('DokumenRepository.tandaiArsip', () => DokumenRepository(db).tandaiArsip(1));
    await coba('DokumenRepository.tandaiAktif', () => DokumenRepository(db).tandaiAktif(1, aktif: false));
    await coba('EnergiRepository.simpanEnergi', () => EnergiRepository(db).simpanEnergi(tanggal: DateTime(2026, 10, 12), energi: 1, fokus: 1, jamProduktifMenit: 1));
    await coba('GejalaRepository.tambah', () => GejalaRepository(db).tambah(nama: 'uji', mulai: DateTime(2026, 10, 12), selesai: DateTime(2026, 10, 12), berat: 1, durasiMenit: 1, lokasiTubuh: 'uji', anggotaId: 1, catatan: 'uji'));
    await coba('GejalaRepository.tandaiSelesai', () => GejalaRepository(db).tandaiSelesai(1, DateTime(2026, 10, 12)));
    await coba('HasilLabRepository.tambah', () => HasilLabRepository(db).tambah(tanggal: DateTime(2026, 10, 12), namaPanel: 'uji', laboratorium: 'uji', dokter: 'uji', anggotaId: 1, lampiranUid: 'uji', catatan: 'uji'));
    await coba('HasilLabRepository.tambahAnalit', () => HasilLabRepository(db).tambahAnalit(hasilLabId: 1, nama: 'uji', nilai: 1.0, nilaiTeks: 'uji', rujukanBawah: 1.0, rujukanAtas: 1.0, bendera: 'uji', catatan: 'uji'));
    await coba('IbadahLanjutanRepository.simpanPuasa', () => IbadahLanjutanRepository(db).simpanPuasa(tanggal: DateTime(2026, 10, 12), jenis: JenisPuasa.values.first, catatan: 'uji'));
    await coba('IbadahLanjutanRepository.tambahQuran', () => IbadahLanjutanRepository(db).tambahQuran(tanggal: DateTime(2026, 10, 12), jenis: JenisQuran.values.first, jumlah: 1.0, bagian: 'uji', catatan: 'uji'));
    await coba('IbadahLanjutanRepository.catatDzikir', () => IbadahLanjutanRepository(db).catatDzikir(tanggal: DateTime(2026, 10, 12), jenis: JenisDzikir.values.first, nama: 'uji', catatan: 'uji'));
    await coba('ImunisasiRepository.tambah', () => ImunisasiRepository(db).tambah(anggotaId: 1, namaVaksin: 'uji', tanggal: DateTime(2026, 10, 12), nomorBatch: 'uji', tempat: 'uji', pemberi: 'uji', reaksi: 'uji', berikutnyaPada: DateTime(2026, 10, 12), catatan: 'uji'));
    await coba('JurnalPerjalananRepository.tambah', () => JurnalPerjalananRepository(db).tambah(perjalananUid: 'uji', idPerjalanan: 'uji', tanggal: DateTime(2026, 10, 12), judul: 'uji', tempat: 'uji', cerita: 'uji', penilaian: 1));
    await coba('KategoriTransaksiRepository.tambah', () => KategoriTransaksiRepository(db).tambah(nama: 'uji', jenis: JenisArus.values.first, kode: 'uji', urutan: 1));
    await coba('KebiasaanRepository.simpan', () => KebiasaanRepository(db).simpan(idKebiasaan: 'uji', nama: 'uji', catatan: 'uji'));
    await coba('KebiasaanRepository.catat', () => KebiasaanRepository(db).catat(1, DateTime(2026, 10, 12), 1.0, catatan: 'uji'));
    await coba('KeluargaRepository.simpanAnggota', () => KeluargaRepository(db).simpanAnggota(nama: 'uji', tanggalLahir: DateTime(2026, 10, 12), catatan: 'uji'));
    await coba('KesehatanRepository.catatUkuran', () => KesehatanRepository(db).catatUkuran(jenis: 'uji', nilai: 1.0, tanggal: DateTime(2026, 10, 12), catatan: 'uji'));
    await coba('KesehatanRepository.catatTekananDarah', () => KesehatanRepository(db).catatTekananDarah(sistolik: 1, diastolik: 1, tanggal: DateTime(2026, 10, 12), catatan: 'uji'));
    await coba('KesehatanRepository.catatAktivitas', () => KesehatanRepository(db).catatAktivitas(jenis: 'uji', durasiMenit: 1, jarakKm: 1.0, tanggal: DateTime(2026, 10, 12), catatan: 'uji'));
    await coba('KesehatanRepository.simpanTidur', () => KesehatanRepository(db).simpanTidur(tanggal: DateTime(2026, 10, 12), jamTidur: DateTime(2026, 10, 12), jamBangun: DateTime(2026, 10, 12), durasiMenit: 1, kualitas: 1, catatan: 'uji'));
    await coba('KesehatanRepository.catatAir', () => KesehatanRepository(db).catatAir(waktu: DateTime(2026, 10, 12), catatan: 'uji'));
    await coba('KesehatanRepository.simpanTargetAirMl', () => KesehatanRepository(db).simpanTargetAirMl(1));
    await coba('KesehatanRepository.simpanUkuranGelasMl', () => KesehatanRepository(db).simpanUkuranGelasMl(1));
    await coba('KesehatanRingkasRepository.simpanMakan', () => KesehatanRingkasRepository(db).simpanMakan(jenis: 'uji', isi: 'uji', porsi: 'uji', mutu: 'uji', catatan: 'uji', waktu: DateTime(2026, 10, 12), sekarang: DateTime(2026, 10, 12)));
    await coba('KesehatanRingkasRepository.simpanSuasana', () => KesehatanRingkasRepository(db).simpanSuasana(skor: 1, energi: 1, stres: 1, pemicu: 'uji', catatan: 'uji', waktu: DateTime(2026, 10, 12), sekarang: DateTime(2026, 10, 12)));
    await coba('KotakMasukRepository.tambah', () => KotakMasukRepository(db).tambah(tautan: 'uji', lampiranUid: 'uji', anggotaId: 1, jenisTebakan: 'uji', waktu: DateTime(2026, 10, 12)));
    await coba('KotakMasukRepository.tandaiDiproses', () => KotakMasukRepository(db).tandaiDiproses(1, tujuanTabel: 'uji', tujuanUid: 'uji', waktu: DateTime(2026, 10, 12)));
    await coba('LampiranRepository.simpan', () => LampiranRepository(db).simpan(indukTabel: 'uji', indukUid: 'uji', jenis: 'uji', jalurSumber: 'uji'));
    await coba('LampiranRepository.simpanTerenkripsi', () => LampiranRepository(db).simpanTerenkripsi(indukTabel: 'uji', indukUid: 'uji', jalurSumber: 'uji'));
    await coba('LanggananRepository.tambah', () => LanggananRepository(db).tambah(nama: 'uji', nominalSen: 1, tanggalMulai: DateTime(2026, 10, 12), idLangganan: 'uji', tagihanId: 1, kategoriId: 1, metodeBayar: 'uji', tautanBayar: 'uji', catatan: 'uji'));
    await coba('LanggananRepository.tandaiDipakai', () => LanggananRepository(db).tandaiDipakai(1, kapan: DateTime(2026, 10, 12)));
    await coba('MedisRepository.simpanCatatan', () => MedisRepository(db).simpanCatatan(jenis: 'uji', judul: 'uji', tanggal: DateTime(2026, 10, 12), tenagaKesehatan: 'uji', fasilitas: 'uji', hasil: 'uji', ringkasan: 'uji', catatan: 'uji', uid: 'uji'));
    await coba('MedisRepository.simpanProfil', () => MedisRepository(db).simpanProfil(golonganDarah: 'uji', alergi: 'uji', kondisi: 'uji', obatPenting: 'uji', kontakNama: 'uji', kontakHubungan: 'uji', kontakTelepon: 'uji', catatan: 'uji', sembunyikanRincianDikunci: false));
    await coba('NotifikasiRiwayatRepository.catat', () => NotifikasiRiwayatRepository(db).catat(pengingatId: 1, judul: 'uji', isi: 'uji', waktu: DateTime(2026, 10, 12)));
    await coba('NotifikasiRiwayatRepository.tandaiDibaca', () => NotifikasiRiwayatRepository(db).tandaiDibaca(1));
    await coba('NotifikasiRiwayatRepository.tandaiDibacaSemua', () => NotifikasiRiwayatRepository(db).tandaiDibacaSemua());
    await coba('NotifikasiRiwayatRepository.tandaiSelesai', () => NotifikasiRiwayatRepository(db).tandaiSelesai(1, pada: DateTime(2026, 10, 12)));
    await coba('NotifikasiRiwayatRepository.tandaiDitunda', () => NotifikasiRiwayatRepository(db).tandaiDitunda(1));
    await coba('TundaPengingatRepository.simpan', () => TundaPengingatRepository(db).simpan(pengingatId: 1, kapan: DateTime(2026, 10, 12), alasan: 'uji'));
    await coba('ObatRepository.tambahObat', () => ObatRepository(db).tambahObat(nama: 'uji', dosisTeks: 'uji', mulai: DateTime(2026, 10, 12), selesai: DateTime(2026, 10, 12), catatan: 'uji'));
    await coba('ObatRepository.tambahJadwal', () => ObatRepository(db).tambahJadwal(1, 'uji', urutan: 1));
    await coba('ObatRepository.catatMinum', () => ObatRepository(db).catatMinum(obatId: 1, waktuRencana: DateTime(2026, 10, 12), jadwalId: 1, waktuMinum: DateTime(2026, 10, 12), catatan: 'uji'));
    await coba('ObatRepository.catatanMinum', () => ObatRepository(db).catatanMinum(obatId: 1, waktuRencana: DateTime(2026, 10, 12)));
    await coba('OrangRepository.tambah', () => OrangRepository(db).tambah(nama: 'uji', peran: 'uji', telepon: 'uji', email: 'uji', ulangTahun: DateTime(2026, 10, 12), anggotaId: 1, catatan: 'uji'));
    await coba('OrangRepository.tandaiDihubungi', () => OrangRepository(db).tandaiDihubungi(1));
    await coba('PatunganRepository.tambahGrup', () => PatunganRepository(db).tambahGrup(nama: 'uji', catatan: 'uji'));
    await coba('PatunganRepository.tambahAnggota', () => PatunganRepository(db).tambahAnggota('uji', 'uji'));
    await coba('PembayaranKewajibanRepository.catatPembayaran', () => PembayaranKewajibanRepository(db).catatPembayaran(kewajibanId: 1, tanggal: DateTime(2026, 10, 12), jumlahSen: 1, pokokSen: 1, bungaSen: 1, catatan: 'uji'));
    await coba('PengaturanRepository.simpanPemasukan', () => PengaturanRepository(db).simpanPemasukan(DateTime(2026, 10, 12), 1));
    await coba('PengaturanRepository.simpan', () => PengaturanRepository(db).simpan('uji', 'uji'));
    await coba('PengeluaranTerencanaRepository.tambah', () => PengeluaranTerencanaRepository(db).tambah(nama: 'uji', jumlahSen: 1, tanggal: DateTime(2026, 10, 12), kategoriId: 1, catatan: 'uji'));
    await coba('PengeluaranTerencanaRepository.tandaiSudahTerjadi', () => PengeluaranTerencanaRepository(db).tandaiSudahTerjadi(1));
    await coba('PengetahuanRepository.simpanCatatan', () => PengetahuanRepository(db).simpanCatatan(judul: 'uji', isi: 'uji', tag: 'uji', sekarang: DateTime(2026, 10, 12)));
    await coba('PengetahuanRepository.simpanKeputusan', () => PengetahuanRepository(db).simpanKeputusan(judul: 'uji', konteks: 'uji', pilihan: 'uji', dipilih: 'uji', alasan: 'uji', harapan: 'uji', risiko: 'uji', biaya: 'uji', diputuskanPada: DateTime(2026, 10, 12), tinjauPada: DateTime(2026, 10, 12), sekarang: DateTime(2026, 10, 12)));
    await coba('PengetahuanRepository.simpanPembelajaran', () => PengetahuanRepository(db).simpanPembelajaran(topik: 'uji', sumber: 'uji', tanggal: DateTime(2026, 10, 12), catatan: 'uji', sekarang: DateTime(2026, 10, 12)));
    await coba('PengetahuanRepository.simpanKartu', () => PengetahuanRepository(db).simpanKartu(pertanyaan: 'uji', jawaban: 'uji', topik: 'uji', sekarang: DateTime(2026, 10, 12)));
    await coba('PengetahuanRepository.simpanBacaan', () => PengetahuanRepository(db).simpanBacaan(judul: 'uji', penulis: 'uji', halamanTotal: 1, nilai: 1, catatan: 'uji', sekarang: DateTime(2026, 10, 12)));
    await coba('PerawatanRepository.simpan', () => PerawatanRepository(db).simpan(nama: 'uji', intervalHari: 1, terakhirDilakukan: DateTime(2026, 10, 12), berikutnya: DateTime(2026, 10, 12), catatan: 'uji'));
    await coba('PerawatanRepository.tandaiDilakukan', () => PerawatanRepository(db).tandaiDilakukan(1, kapan: DateTime(2026, 10, 12)));
    await coba('PerjalananRepository.tambah', () => PerjalananRepository(db).tambah(nama: 'uji', tujuan: 'uji', mulai: DateTime(2026, 10, 12), sampai: DateTime(2026, 10, 12), catatan: 'uji'));
    await coba('PerjalananRepository.tambahItem', () => PerjalananRepository(db).tambahItem(perjalananUid: 'uji', jenis: JenisItemPerjalanan.values.first, judul: 'uji', waktu: DateTime(2026, 10, 12), tempat: 'uji', dokumenUid: 'uji', catatan: 'uji'));
    await coba('RencanaIbadahRepository.tambahRencana', () => RencanaIbadahRepository(db).tambahRencana(jenis: JenisRencanaIbadah.values.first, nama: 'uji', targetSen: 1, targetTanggal: DateTime(2026, 10, 12), catatan: 'uji'));
    await coba('RencanaIbadahRepository.tambahDana', () => RencanaIbadahRepository(db).tambahDana(1, 1));
    await coba('RencanaIbadahRepository.tambahPersiapan', () => RencanaIbadahRepository(db).tambahPersiapan(1, 'uji', tanggalTarget: DateTime(2026, 10, 12)));
    await coba('RencanaIbadahRepository.tandaiPersiapan', () => RencanaIbadahRepository(db).tandaiPersiapan(1, false));
    await coba('RumahRepository.simpanAsetFisik', () => RumahRepository(db).simpanAsetFisik(nama: 'uji', jenis: JenisAsetFisik.values.first, tanggalBeli: DateTime(2026, 10, 12), hargaBeliSen: 1, nomorSeri: 'uji', garansiSampai: DateTime(2026, 10, 12), masaPakaiBulan: 1, lokasi: 'uji', catatan: 'uji'));
    await coba('RumahRepository.tambahJadwalAset', () => RumahRepository(db).tambahJadwalAset(asetId: 1, nama: 'uji', berikutnya: DateTime(2026, 10, 12), catatan: 'uji'));
    await coba('RumahRepository.tandaiJadwalSelesai', () => RumahRepository(db).tandaiJadwalSelesai(1, tanggal: DateTime(2026, 10, 12), berikutnyaBaru: DateTime(2026, 10, 12)));
    await coba('RumahRepository.tambahRiwayat', () => RumahRepository(db).tambahRiwayat(asetId: 1, uraian: 'uji', tanggal: DateTime(2026, 10, 12), transaksiId: 1, catatan: 'uji'));
    await coba('RumahTanggaRepository.tambahRumah', () => RumahTanggaRepository(db).tambahRumah(nama: 'uji', catatan: 'uji'));
    await coba('RumahTanggaRepository.catatBayar', () => RumahTanggaRepository(db).catatBayar(tagihanUid: 'uji', anggota: 'uji', jumlahSen: 1, waktu: DateTime(2026, 10, 12)));
    await coba('SorotanRepository.tambah', () => SorotanRepository(db).tambah(entitas: 'uji', entitasUid: 'uji', kutipan: 'uji', mulai: 1, akhir: 1, warna: 'uji', catatan: 'uji', waktu: DateTime(2026, 10, 12)));
    await coba('SorotanRepository.simpanCatatan', () => SorotanRepository(db).simpanCatatan(1, 'uji'));
    await coba('SubAksesRepository.simpanIzin', () => SubAksesRepository(db).simpanIzin(anggotaId: 1, modul: ModulKeluarga.values.first));
    await coba('TagihanRepository.tandaiUidDari', () => TagihanRepository(db).tandaiUidDari(1));
    await coba('TagihanRepository.tandaiKotor', () => TagihanRepository(db).tandaiKotor('uji'));
    await coba('TagihanRepository.tandaiLunas', () => TagihanRepository(db).tandaiLunas(1, tanggalBayar: DateTime(2026, 10, 12), jumlahOverrideSen: 1, periodeYangDibayar: DateTime(2026, 10, 12)));
    await coba('TanggungJawabRepository.tambah', () => TanggungJawabRepository(db).tambah(nama: 'uji', jumlahSen: 1, jatuhTempo: DateTime(2026, 10, 12), pemilikNama: 'uji', penanggungJawabNama: 'uji', catatan: 'uji'));
    await coba('TanggungJawabRepository.tandaiLunas', () => TanggungJawabRepository(db).tandaiLunas(1, catatanPelunasan: 'uji', tanggalBayar: DateTime(2026, 10, 12)));
    await coba('TanggungJawabRepository.catatDiingatkan', () => TanggungJawabRepository(db).catatDiingatkan(1, DateTime(2026, 10, 12)));
    await coba('TautanRepository.tambah', () => TautanRepository(db).tambah(entitasA: 'uji', uidA: 'uji', entitasB: 'uji', uidB: 'uji', label: 'uji', kekuatan: 1.0, waktu: DateTime(2026, 10, 12)));
    await coba('TinjauanRepository.simpanPekan', () => TinjauanRepository(db).simpanPekan(pekanMulai: DateTime(2026, 10, 12), membaik: 'uji', perluPerhatian: 'uji', fokusPekanDepan: 'uji'));
    await coba('TumbuhKembangRepository.simpan', () => TumbuhKembangRepository(db).simpan(anggotaId: 1, tanggal: DateTime(2026, 10, 12), umurBulan: 1, beratKg: 1.0, tinggiCm: 1.0, lingkarKepalaCm: 1.0, catatan: 'uji'));
    await coba('VisiRepository.simpanVisi', () => VisiRepository(db).simpanVisi(nama: 'uji', keterangan: 'uji'));
    await coba('VisiRepository.simpanArea', () => VisiRepository(db).simpanArea(nama: 'uji', visiId: 1, keterangan: 'uji'));

    // ignore: avoid_print
    print('=== RINGKASAN: lolos=${lolos.length} bug=${bug.length} ditolak_aturan=${aturan.length} ===');
    // ignore: avoid_print
    print('=== BUG (${bug.length}) ===');
    for (final g in bug) {
      // ignore: avoid_print
      print(g);
    }
    // ignore: avoid_print
    print('=== DITOLAK ATURAN/INDUK (${aturan.length}) ===');
    for (final g in aturan) {
      // ignore: avoid_print
      print(g);
    }
    expect(bug, isEmpty, reason: bug.join('\n'));
  });
}
