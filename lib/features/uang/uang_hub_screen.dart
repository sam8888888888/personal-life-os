/// Tab Uang (V1.5) — pintu masuk pekerjaan uang.
///
/// Gaya: desain baru (panduan 27 Des 2026 §6 Uang). Kepala zamrud memuat total
/// belum dibayar + jumlah tagihan aktif + tombol "Arus kas"; lalu tiga baris
/// utama, enam kotak pintas, dan sisanya daftar. Setiap menu tampil TEPAT SATU
/// KALI dengan judul, keterangan, dan Key yang sama seperti sebelumnya.
library;

import 'package:flutter/material.dart';
import 'package:personal_life_os/core/utils/waktu.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_glyphs/phosphor_glyphs.dart';

import '../../core/hari_ini/penyusun_hari_ini.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/app_tema.dart';
import '../../core/theme/editorial.dart';
import '../../core/utils/uang_utils.dart';
import '../../data/database/database.dart';
import '../hari_ini/pemetaan_tagihan.dart';
import '../../core/utils/bahasa.dart';

class UangHubScreen extends ConsumerStatefulWidget {
  const UangHubScreen({super.key, this.jamSekarang});

  final DateTime Function()? jamSekarang;

  @override
  ConsumerState<UangHubScreen> createState() => _UangHubScreenState();
}

class _UangHubScreenState extends ConsumerState<UangHubScreen> {
  DateTime get _sekarang => widget.jamSekarang?.call() ?? waktuSekarang();

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final tagihan = petaDaftarTagihan(
        ref.watch(semuaTagihanProvider).value ?? const <TagihanData>[]);
    final u = hitungUang(tagihan, _sekarang);
    final aktif = tagihan.where((t) => t.menuntutTindakan && !t.dokumen).length;

    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: <Widget>[
          KepalaLayar(
            labelAtas: tr('BELUM DIBAYAR'),
            judul: fmtRpDariSen(u.belumDibayarSen),
            ukuranJudul: 39,
            keterangan: tr('{p1} tagihan aktif', {'p1': aktif.toString()}),
            ikonSamar: PhosphorIconsDuotone.wallet,
            anak: Align(
              alignment: Alignment.centerLeft,
              child: _TombolArusKas(
                onTap: () => context.push('/uang/transaksi'),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: tema.colorScheme.outlineVariant),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: <Widget>[
                      BarisMenu(
                        judul: tr('Dasbor uang'),
                        keterangan: tr('Uang tersisa bulan ini & tagihan terdekat'),
                        ikon: PhosphorIconsDuotone.chartBar,
                        warna: WarnaMenu.biru,
                        latarKartu: false,
                        onTap: () => context.push('/ringkasan'),
                      ),
                      BarisMenu(
                        judul: tr('Daftar tagihan'),
                        keterangan: tr('{p1} tagihan aktif · belum dibayar {p2}', {'p1': aktif.toString(), 'p2': (fmtRpDariSen(u.belumDibayarSen)).toString()}),
                        ikon: PhosphorIconsDuotone.receipt,
                        warna: WarnaMenu.oranye,
                        latarKartu: false,
                        onTap: () => context.push('/tagihan'),
                      ),
                      BarisMenu(
                        judul: tr('Kalender uang'),
                        keterangan: tr('Tagihan per tanggal'),
                        ikon: PhosphorIconsDuotone.calendarCheck,
                        warna: WarnaMenu.ungu,
                        latarKartu: false,
                        garisBawah: false,
                        onTap: () => context.push('/kalender'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                JudulBagian(tr('Kelola uang')),
                _KisiPintas(
                  kotak: <Widget>[
                    KotakPintas(
                      judul: tr('Anggaran bulanan'),
                      ikon: PhosphorIconsDuotone.chartPieSlice,
                      warna: WarnaMenu.oranye,
                      onTap: () => context.push('/uang/anggaran'),
                    ),
                    KotakPintas(
                      judul: tr('Langganan'),
                      ikon: PhosphorIconsDuotone.arrowsClockwise,
                      warna: WarnaMenu.pink,
                      onTap: () => context.push('/uang/langganan'),
                    ),
                    KotakPintas(
                      judul: tr('Kekayaan bersih'),
                      ikon: PhosphorIconsDuotone.coins,
                      warna: WarnaMenu.hijau,
                      onTap: () => context.push('/uang/kekayaan'),
                    ),
                    KotakPintas(
                      kunci: const Key('buka_kewajiban'),
                      judul: tr('Kewajiban & cicilan'),
                      ikon: PhosphorIconsDuotone.handCoins,
                      warna: WarnaMenu.merah,
                      onTap: () => context.push('/uang/kewajiban'),
                    ),
                    KotakPintas(
                      kunci: const Key('buka_laporan_bulanan'),
                      judul: tr('Laporan bulanan'),
                      ikon: PhosphorIconsDuotone.fileText,
                      warna: WarnaMenu.teal,
                      onTap: () => context.push('/laporan/bulanan'),
                    ),
                    KotakPintas(
                      kunci: const Key('buka_kalender_keuangan'),
                      judul: tr('Kalender keuangan'),
                      ikon: PhosphorIconsDuotone.calendarDots,
                      warna: WarnaMenu.ungu,
                      onTap: () => context.push('/kalender-keuangan'),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: tema.colorScheme.outlineVariant),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: <Widget>[
                      BarisMenu(
                        kunci: const Key('buka_aman_sampai_gajian'),
                        judul: tr('Uang aman sampai gajian'),
                        keterangan: tr('Tagihan sampai tanggal gajian + sisa saldo'),
                        ikon: PhosphorIconsDuotone.shieldCheck,
                        warna: WarnaMenu.teal,
                        latarKartu: false,
                        onTap: () => context.push('/uang/aman-sampai-gajian'),
                      ),
                      BarisMenu(
                        kunci: const Key('buka_proyeksi_arus_kas'),
                        judul: tr('Proyeksi 3 bulan'),
                        keterangan:
                            tr('Perkiraan tagihan & langganan 3 bulan ke depan'),
                        ikon: PhosphorIconsDuotone.chartLineUp,
                        warna: WarnaMenu.hijau,
                        latarKartu: false,
                        onTap: () => context.push('/laporan/proyeksi-arus-kas'),
                      ),
                      BarisMenu(
                        kunci: const Key('buka_denda_terhindarkan'),
                        judul: tr('Denda terhindarkan'),
                        keterangan: tr('Perkiraan denda yang tidak jadi keluar'),
                        ikon: PhosphorIconsDuotone.sealCheck,
                        warna: WarnaMenu.hijau,
                        latarKartu: false,
                        onTap: () =>
                            context.push('/laporan/denda-terhindarkan'),
                      ),
                      BarisMenu(
                        kunci: const Key('buka_kenaikan_tagihan'),
                        judul: tr('Kenaikan tagihan'),
                        keterangan:
                            tr('Bandingkan nominal dengan 3 pembayaran sebelumnya'),
                        ikon: PhosphorIconsDuotone.trendUp,
                        warna: WarnaMenu.merah,
                        latarKartu: false,
                        onTap: () =>
                            context.push('/laporan/kenaikan-tagihan'),
                      ),
                      BarisMenu(
                        kunci: const Key('buka_skor_disiplin'),
                        judul: tr('Skor disiplin tagihan'),
                        keterangan: tr('Skor lokal 0–100 & capaian'),
                        ikon: PhosphorIconsDuotone.medal,
                        warna: WarnaMenu.emas,
                        latarKartu: false,
                        onTap: () => context.push('/laporan/skor-disiplin'),
                      ),
                      BarisMenu(
                        kunci: const Key('buka_statistik_pembayaran'),
                        judul: tr('Statistik pembayaran'),
                        keterangan: tr('Total, rata-rata & tren 12 bulan'),
                        ikon: PhosphorIconsDuotone.chartBar,
                        warna: WarnaMenu.biru,
                        latarKartu: false,
                        onTap: () =>
                            context.push('/laporan/statistik-pembayaran'),
                      ),
                      BarisMenu(
                        kunci: const Key('buka_pola_bayar'),
                        judul: tr('Pola bayar & pengingat pintar'),
                        keterangan:
                            tr('Kebiasaan membayar yang terbaca + usul pengingat'),
                        ikon: PhosphorIconsDuotone.lightbulb,
                        warna: WarnaMenu.emas,
                        latarKartu: false,
                        onTap: () => context.push('/tagihan/pola-bayar'),
                      ),
                      BarisMenu(
                        kunci: const Key('buka_pengingat_multi_kanal'),
                        judul: tr('Pengingat multi-kanal'),
                        keterangan:
                            tr('Teruskan pengingat ke WhatsApp / SMS / Telegram'),
                        ikon: PhosphorIconsDuotone.bellRinging,
                        warna: WarnaMenu.ungu,
                        latarKartu: false,
                        onTap: () =>
                            context.push('/tagihan/pengingat-multi-kanal'),
                      ),
                      BarisMenu(
                        kunci: const Key('buka_mata_uang'),
                        judul: tr('Multi-mata uang & kurs'),
                        keterangan:
                            tr('Mata uang per tagihan + konversi ke Rupiah'),
                        ikon: PhosphorIconsDuotone.currencyCircleDollar,
                        warna: WarnaMenu.teal,
                        latarKartu: false,
                        onTap: () => context.push('/uang/mata-uang'),
                      ),
                      BarisMenu(
                        kunci: const Key('buka_rekap_tahunan'),
                        judul: tr('Rekap tahunan'),
                        keterangan: tr('Statistik setahun + kartu berbagi gambar'),
                        ikon: PhosphorIconsDuotone.calendar,
                        warna: WarnaMenu.nila,
                        latarKartu: false,
                        onTap: () => context.push('/uang/rekap-tahunan'),
                      ),
                      BarisMenu(
                        kunci: const Key('buka_kas_informal'),
                        judul: tr('Kas & utang informal'),
                        keterangan:
                            tr('Utang warung/kontrakan & piutang, saldo per pihak'),
                        ikon: PhosphorIconsDuotone.handshake,
                        warna: WarnaMenu.oranye,
                        latarKartu: false,
                        onTap: () => context.push('/uang/kas-informal'),
                      ),
                      BarisMenu(
                        kunci: const Key('buka_pusat_bayar'),
                        judul: tr('Pusat Bayar'),
                        keterangan:
                            tr('Aplikasi bayar, nomor VA/QRIS & catatan konfirmasi'),
                        ikon: PhosphorIconsDuotone.creditCard,
                        warna: WarnaMenu.biru,
                        latarKartu: false,
                        onTap: () => context.push('/tagihan/pusat-bayar'),
                      ),
                      BarisMenu(
                        kunci: const Key('buka_ekspor_kalender'),
                        judul: tr('Ekspor kalender (.ics)'),
                        keterangan: tr('Tagihan mendatang ke Google Kalender'),
                        ikon: PhosphorIconsDuotone.export,
                        warna: WarnaMenu.grafit,
                        latarKartu: false,
                        onTap: () => context.push('/tagihan/ekspor-kalender'),
                      ),
                      BarisMenu(
                        kunci: const Key('buka_ekspor_csv'),
                        judul: tr('Ekspor CSV'),
                        keterangan:
                            tr('Tagihan & riwayat pembayaran untuk spreadsheet'),
                        ikon: PhosphorIconsDuotone.table,
                        warna: WarnaMenu.grafit,
                        latarKartu: false,
                        onTap: () => context.push('/tagihan/ekspor-csv'),
                      ),
                      BarisMenu(
                        kunci: const Key('buka_pengeluaran_terencana'),
                        judul: tr('Pengeluaran terencana'),
                        keterangan: tr('Belanja besar yang sudah direncanakan'),
                        ikon: PhosphorIconsDuotone.piggyBank,
                        warna: WarnaMenu.pink,
                        latarKartu: false,
                        onTap: () =>
                            context.push('/uang/pengeluaran-terencana'),
                      ),
                      BarisMenu(
                        kunci: const Key('buka_strategi_pelunasan'),
                        judul: tr('Strategi pelunasan'),
                        keterangan: tr('Urutan & simulasi bayar utang'),
                        ikon: PhosphorIconsDuotone.path,
                        warna: WarnaMenu.merah,
                        latarKartu: false,
                        onTap: () => context.push('/uang/strategi-pelunasan'),
                      ),
                      BarisMenu(
                        kunci: const Key('buka_beban_tagihan'),
                        judul: tr('Beban tagihan per bulan'),
                        keterangan: tr('Grafik 6 bulan, total & per kategori'),
                        ikon: PhosphorIconsDuotone.chartBar,
                        warna: WarnaMenu.oranye,
                        latarKartu: false,
                        garisBawah: false,
                        onTap: () => context.push('/laporan/beban-tagihan'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 112),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Tombol emas di atas kepala zamrud: "Arus kas".
class _TombolArusKas extends StatelessWidget {
  const _TombolArusKas({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: AppTema.emasDiZamrud,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 40),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            alignment: Alignment.center,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  tr('Arus kas'),
                  style: AppTema.isi(
                      ukuran: 13,
                      tebal: FontWeight.w700,
                      warna: AppTema.zamrud),
                ),
                const SizedBox(width: 6),
                IkonDuo(PhosphorIconsDuotone.caretRight,
                    ukuran: 16, warna: AppTema.zamrud, opasitasKedua: 0.3),
              ],
            ),
          ),
        ),
      );
}

/// Grid 2 kolom untuk kotak pintas.
class _KisiPintas extends StatelessWidget {
  const _KisiPintas({required this.kotak});

  final List<Widget> kotak;

  @override
  Widget build(BuildContext context) {
    final baris = <Widget>[];
    for (var i = 0; i < kotak.length; i += 2) {
      final kanan = i + 1 < kotak.length ? kotak[i + 1] : null;
      baris.add(Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(child: kotak[i]),
              const SizedBox(width: 12),
              Expanded(child: kanan ?? const SizedBox.shrink()),
            ],
          ),
        ),
      ));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: baris,
    );
  }
}
