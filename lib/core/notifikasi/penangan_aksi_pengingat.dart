/// Pelaksana aksi notifikasi (FR-11): "✓ Sudah bayar", "Tunda 1 jam",
/// "Buka aplikasi". Dipakai baik dari isolate utama maupun pekerja latar.
library;

import 'package:drift/drift.dart' show Value;

import '../../data/database/database.dart';
import '../../data/repository/tagihan_repository.dart';
import '../utils/tanggal_utils.dart';
import '../utils/uang_utils.dart';
import 'jejak.dart';
import 'layanan_notifikasi.dart';
import 'model_pengingat.dart';
import 'perencana_pengingat.dart';
import 'penyinkron_pengingat.dart';
import '../utils/bahasa.dart';

class HasilAksi {
  const HasilAksi({
    required this.berhasil,
    required this.pesan,
    this.tagihanId,
    this.aksi = AksiNotifikasi.buka,
  });

  final bool berhasil;
  final String pesan;
  final int? tagihanId;
  final AksiNotifikasi aksi;

  @override
  String toString() => 'HasilAksi(${aksi.id}: $pesan)';
}

/// Jalankan aksi dari payload notifikasi.
///
/// [db] boleh null: fungsi akan membuka database sendiri (kasus pekerja latar).
/// PB-01: [actionId] adalah **sumber kebenaran** aksi (tombol yang ditekan).
/// Payload hanya membawa konteks (tagihanId, notifId, periode). Bila [actionId]
/// null/kosong/tidak dikenal, aksi dianggap "buka aplikasi" — tidak pernah
/// menandai lunas. Dengan begitu menyentuh notifikasi (tanpa tombol) aman.
Future<HasilAksi> tanganiAksiPengingat(
  String? payloadTeks, {
  AksiNotifikasi? actionId,
  AppDatabase? db,
  LayananNotifikasi? layanan,
  DateTime? sekarang,
}) async {
  final aksi = actionId ?? AksiNotifikasi.buka;

  // "Buka aplikasi" tidak pernah menyentuh data, seburuk apa pun payload-nya.
  if (aksi == AksiNotifikasi.buka) {
    final h = HasilAksi(berhasil: true, pesan: tr('Membuka aplikasi'));
    await catatJejak({'jenis': 'aksi', 'hasil': h.pesan});
    return h;
  }

  final p = PayloadPengingat.urai(payloadTeks);
  if (p == null) {
    final h = HasilAksi(
        berhasil: false, pesan: tr('Payload notifikasi tidak dikenal'), aksi: aksi);
    await catatJejak({'jenis': 'aksi', 'hasil': h.pesan, 'payload': payloadTeks});
    return h;
  }

  final dbSendiri = db == null;
  final basis = db ?? AppDatabase();
  try {
    final repo = TagihanRepository(basis);
    final t = await (basis.select(basis.tagihan)
          ..where((x) => x.id.equals(p.tagihanId)))
        .getSingleOrNull();

    if (t == null) {
      final h = HasilAksi(
          berhasil: false, pesan: tr('Tagihan #{p1} tidak ditemukan', {'p1': p.tagihanId.toString()}), aksi: aksi);
      await catatJejak({'jenis': 'aksi', 'hasil': h.pesan, 'tagihanId': p.tagihanId});
      return h;
    }

    switch (aksi) {
      case AksiNotifikasi.sudahBayar:
        // PB-02: tanpa tanggal periode kita tidak tahu periode mana yang dibayar
        // -> jangan pernah menandai lunas.
        if (p.periode == null) {
          final h = HasilAksi(
            berhasil: false,
            pesan: tr('Tidak ada tanggal periode pada notifikasi ini. Buka aplikasi untuk menandai lunas.'),
            tagihanId: p.tagihanId,
            aksi: aksi,
          );
          await catatJejak(
              {'jenis': 'aksi', 'hasil': h.pesan, 'tagihanId': p.tagihanId});
          return h;
        }
        // Notifikasi lama (periode sudah dibayar / berganti) tidak boleh
        // menandai lunas periode berikutnya.
        final periodeNotif = p.periode;
        if (periodeNotif != null &&
            selisihHari(t.jatuhTempo, periodeNotif) != 0) {
          final h = HasilAksi(
            berhasil: true,
            pesan: tr('{p1} periode {p2} sudah dibayar; periode aktif sekarang {p3}', {'p1': t.nama.toString(), 'p2': (fmtTanggalAman(periodeNotif)).toString(), 'p3': (fmtTanggalAman(t.jatuhTempo)).toString()}),
            tagihanId: t.id,
            aksi: aksi,
          );
          await catatJejak({
            'jenis': 'aksi',
            'hasil': h.pesan,
            'tagihanId': t.id,
            'catatan': 'notifikasi kedaluwarsa, tidak ada perubahan',
          });
          return h;
        }
        if (t.lunas) {
          // Idempoten: jangan gandakan riwayat/rollover.
          final h = HasilAksi(
            berhasil: true,
            pesan: tr('{p1} sudah bertanda lunas sebelumnya', {'p1': t.nama.toString()}),
            tagihanId: t.id,
            aksi: aksi,
          );
          await catatJejak({'jenis': 'aksi', 'hasil': h.pesan, 'tagihanId': t.id});
          return h;
        }
        await repo.tandaiLunas(t.id,
            tanggalBayar: sekarang ?? DateTime.now(),
            periodeYangDibayar: p.periode);
        final sesudah = await (basis.select(basis.tagihan)
              ..where((x) => x.id.equals(t.id)))
            .getSingle();
        final h = HasilAksi(
          berhasil: true,
          pesan: sesudah.statusAktif
              ? '${t.nama} ditandai lunas · periode berikutnya ${fmtTanggalAman(sesudah.jatuhTempo)}'
              : '${t.nama} ditandai lunas (tagihan sekali)',
          tagihanId: t.id,
          aksi: aksi,
        );
        // Segarkan jadwal setelah pembayaran (pengingat periode baru).
        if (layanan != null) {
          await PenyinkronPengingat(repo: repo, layanan: layanan)
              .sinkron(sekarang: sekarang);
        }
        await catatJejak({'jenis': 'aksi', 'hasil': h.pesan, 'tagihanId': t.id});
        return h;

      case AksiNotifikasi.tundaSatuJam:
        final kapan = (sekarang ?? DateTime.now()).add(const Duration(hours: 1));
        final p2 = Pengingat(
          id: idNotifikasi(t.id, slotTunda),
          tagihanId: t.id,
          waktu: kapan,
          kanal: t.jatuhTempo.isBefore(sekarang ?? DateTime.now())
              ? KanalNotifikasi.terlambat
              : KanalNotifikasi.tagihan,
          // PB-02: pengingat tunda juga membawa periode, agar aksi "sudah bayar"
          // pada notifikasi tunda tidak menandai lunas periode yang salah.
          periode: t.jatuhTempo,
          judul: tr('Diingatkan lagi: {p1}', {'p1': t.nama.toString()}),
          isi: tr('Jatuh tempo {p1}. {p2}', {'p1': (fmtTanggalAman(t.jatuhTempo)).toString(), 'p2': ((t.jumlahSen ?? 0) > 0 ? 'Jumlah ${fmtRpDariSen(t.jumlahSen!)}' : 'Tanpa nominal').toString()}),
        );
        if (layanan != null) await layanan.jadwalkanSatu(p2);
        final h = HasilAksi(
          berhasil: true,
          pesan: tr('{p1} diingatkan lagi pukul {p2}:{p3}', {'p1': t.nama.toString(), 'p2': (kapan.hour.toString().padLeft(2, '0')).toString(), 'p3': (kapan.minute.toString().padLeft(2, '0')).toString()}),
          tagihanId: t.id,
          aksi: aksi,
        );
        await catatJejak({'jenis': 'aksi', 'hasil': h.pesan, 'tagihanId': t.id});
        return h;

      case AksiNotifikasi.buka:
        return HasilAksi(berhasil: true, pesan: tr('Membuka aplikasi'));
    }
  } catch (e) {
    final h = HasilAksi(
        berhasil: false, pesan: tr('Gagal memproses aksi: {p1}', {'p1': e.toString()}), aksi: aksi);
    await catatJejak({'jenis': 'aksi', 'hasil': h.pesan, 'tagihanId': p.tagihanId});
    return h;
  } finally {
    if (dbSendiri) await basis.close();
  }
}

/// Dipakai bila nanti perlu menonaktifkan tagihan dari notifikasi.
Future<void> nonaktifkanDariNotifikasi(int id, AppDatabase basis) async {
  await (basis.update(basis.tagihan)..where((t) => t.id.equals(id)))
      .write(const TagihanCompanion(statusAktif: Value(false)));
}
