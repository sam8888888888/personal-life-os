/// Tab Lainnya — rumah menu yang tidak punya tab sendiri.
///
/// DIKELOMPOKKAN 11 Okt 2026 (perintah Papi). Sebelumnya 40 butir ditumpuk
/// dalam dua kartu raksasa tanpa judul sehingga sulit dicari. Sekarang dibagi
/// 7 kelompok menurut ranah hidup, dan DI DALAM kelompok urutannya menuruti
/// prioritas pemakaian (yang paling sering dipakai di atas):
///
///   1. Catat & Cari        — pintu masuk harian: cari, catat cepat, suara, copilot
///   2. Uang & Rumah Tangga — tagihan, aset, uang bersama keluarga
///   3. Waktu & Agenda      — kalender, pengingat, notifikasi, tugas
///   4. Kesehatan           — tubuh, obat, berkas medis, kondisi darurat
///   5. Kelola & Tinjau     — analitik, tinjauan pekan/tahun, lini masa
///   6. Keluarga & Dokumen  — orang dekat, berkas, perjalanan
///   7. Aplikasi & Data     — akun, cadangan, pengaturan, peta fitur
///
/// IBADAH tidak ada di sini karena sudah punya tabnya sendiri (🕌) di bilah bawah
/// (sholat, kiblat, dzikir, hafalan) — sengaja tidak diduplikasi.
///
/// Catatan perawatan: semua `Key('buka_...')` dan rute lama DIPERTAHANKAN supaya
/// uji regresi jalur menu (test/v3_regresi_jalur_menu_test.dart) dan uji UI
/// (test/hari_ini_ui_test.dart) tetap sahih.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/peta_fitur/data_peta_fitur.dart';
import '../../core/providers/akun_providers.dart';
import '../../core/versi.dart';

class LainnyaScreen extends ConsumerWidget {
  const LainnyaScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tema = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Lainnya')),
      body: Scrollbar(
        thumbVisibility: true,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 112),
          children: <Widget>[
        _Kelompok(
          nomor: 1,
          ikon: Icons.edit_note_outlined,
          judul: 'Catat & Cari',
          keterangan: 'Pintu masuk & pencarian — dipakai hampir tiap hari',
          anak: <Widget>[
                ListTile(
                key: const Key('buka_cari'),
                leading: const Icon(Icons.search),
                title: const Text('Cari'),
                subtitle: const _MenuSubtitle(
                'Satu kata untuk semua: tagihan, tugas, obat, dokumen, catatan'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/cari'),
                ),
                const Divider(height: 1),
                ListTile(
                key: const Key('buka_kotak_masuk'),
                leading: const Icon(Icons.inbox_outlined),
                title: const Text('Catat Cepat'),
                subtitle: const _MenuSubtitle(
                'Simpan dulu, sortir nanti — satu pintu masuk',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/kotak-masuk'),
                ),
                const Divider(height: 1),
                ListTile(
                key: const Key('buka_suara'),
                leading: const Icon(Icons.mic_none_outlined),
                title: const Text('Ucapkan atau tulis'),
                subtitle: const _MenuSubtitle('Satu kalimat jadi draf pengeluaran/'
                'tagihan'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/suara'),
                ),
                const Divider(height: 1),
                ListTile(
                key: const Key('buka_catatan_harian'),
                leading: const Icon(Icons.event_note_outlined),
                title: const Text('Catatan Harian'),
                subtitle: const _MenuSubtitle(
                'Satu halaman per hari, plus apa yang merujuknya'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/catatan-harian'),
                ),
                const Divider(height: 1),
                ListTile(
                key: const Key('buka_copilot'),
                leading: const Icon(Icons.psychology_outlined),
                title: const Text('AI Copilot ber-konteks'),
                subtitle: const _MenuSubtitle('Tanya jawab atas data sendiri — '
                'dengan izin & penjelasan data yang dikirim'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/copilot'),
                ),
          ],
        ),
        _Kelompok(
          nomor: 2,
          ikon: Icons.account_balance_wallet_outlined,
          judul: 'Uang & Rumah Tangga',
          keterangan: 'Tagihan, aset, dan uang bersama keluarga',
          anak: <Widget>[
                ListTile(
                key: const Key('buka_impor_foto'),
                leading: const Icon(Icons.document_scanner_outlined),
                title: const Text('Impor dari foto'),
                subtitle: const _MenuSubtitle('Foto tagihan, struk, atau nota — dibaca '
                'di perangkat, diperiksa dulu'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/tagihan/impor-foto'),
                ),
                const Divider(height: 1),
                ListTile(
                key: const Key('buka_aset'),
                leading: const Icon(Icons.home_work_outlined),
                title: const Text('Aset & Rumah'),
                subtitle: const _MenuSubtitle(
                'Rumah, kendaraan, perangkat: beli, garansi, perawatan'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/rumah/aset'),
                ),
                const Divider(height: 1),
                ListTile(
                key: const Key('buka_rumah_tangga'),
                leading: const Icon(Icons.family_restroom_outlined),
                title: const Text('Siapa Bayar Apa (Rumah)'),
                subtitle: const _MenuSubtitle('Siapa bayar apa, pengingat halus satu '
                'ketukan, catatan pelunasan'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/rumah-tangga'),
                ),
                const Divider(height: 1),
                ListTile(
                key: const Key('buka_mode_rumah_tangga'),
                leading: const Icon(Icons.home_work_outlined),
                title: const Text('Tagihan Bersama Rumah'),
                subtitle: const _MenuSubtitle('Kode undangan tanpa akun, tagihan '
                'bersama, siapa bayar apa'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/rumah/mode-rumah-tangga'),
                ),
                const Divider(height: 1),
                ListTile(
                key: const Key('buka_patungan'),
                leading: const Icon(Icons.groups_outlined),
                title: const Text('Patungan & split bill'),
                subtitle: const _MenuSubtitle('Grup belanja bersama: siapa bayar '
                'berapa, siapa transfer ke siapa'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/patungan'),
                ),
                const Divider(height: 1),
                ListTile(
                key: const Key('buka_dana_persiapan'),
                leading: const Icon(Icons.savings_outlined),
                title: const Text('Dana persiapan'),
                subtitle: const _MenuSubtitle('Uang yang disisihkan untuk kebutuhan '
                'terencana + arus kas bersih'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/laporan/dana-persiapan'),
                ),
                const Divider(height: 1),
                ListTile(
                key: const Key('buka_ramalan_saldo'),
                leading: const Icon(Icons.trending_up),
                title: const Text('Ramalan saldo'),
                subtitle: const _MenuSubtitle('Perkiraan 3–6 bulan ke depan '
                '(rentang pesimis–optimis + asumsinya)'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/ramalan-saldo'),
                ),
                const Divider(height: 1),
                ListTile(
                key: const Key('buka_delegasi'),
                leading: const Icon(Icons.send_outlined),
                title: const Text('Delegasi pengingat (WhatsApp)'),
                subtitle: const _MenuSubtitle('Teruskan pengingat tagihan ke '
                'keluarga lewat WhatsApp/SMS'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/tagihan/delegasi'),
                ),
                const Divider(height: 1),
                ListTile(
                key: const Key('buka_laporan_hidup'),
                leading: const Icon(Icons.summarize_outlined),
                title: const Text('Laporan bulanan'),
                subtitle: const _MenuSubtitle('Keuangan, tagihan, tujuan, langganan, '
                'kekayaan bersih — bisa jadi PDF'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/laporan-hidup'),
                ),
          ],
        ),
        _Kelompok(
          nomor: 3,
          ikon: Icons.schedule_outlined,
          judul: 'Waktu & Agenda',
          keterangan: 'Jadwal keluarga, pengingat, dan yang harus dikerjakan',
          anak: <Widget>[
                ListTile(
                key: const Key('buka_kalender_keluarga'),
                leading: const Icon(Icons.calendar_month_outlined),
                title: const Text('Kalender keluarga'),
                subtitle: const _MenuSubtitle('Agenda semua anggota, warna berbeda '
                'per anggota, termasuk ulang tahun'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/kalender-keluarga'),
                ),
                const Divider(height: 1),
                ListTile(
                key: const Key('buka_pengingat'),
                leading: const Icon(Icons.notifications_outlined),
                title: const Text('Setelan Pengingat & Izin'),
                subtitle: const _MenuSubtitle('Status izin, uji notifikasi, panduan merek'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/pengingat'),
                ),
                const Divider(height: 1),
                ListTile(
                key: const Key('buka_notifikasi'),
                leading: const Icon(Icons.notifications_active_outlined),
                title: const Text('Riwayat Notifikasi'),
                subtitle: const _MenuSubtitle(
                'Riwayat pengingat, tandai dibaca, tunda'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/notifikasi'),
                ),
          ],
        ),
        _Kelompok(
          nomor: 4,
          ikon: Icons.favorite_outline,
          judul: 'Kesehatan',
          keterangan: 'Tubuh, obat, dan berkas medis',
          anak: <Widget>[
                ListTile(
                key: const Key('buka_kesehatan'),
                leading: const Icon(Icons.favorite_outline),
                title: const Text('Kesehatan'),
                subtitle: const _MenuSubtitle(
                'Ukuran tubuh, aktivitas, tidur, obat, air minum'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/kesehatan'),
                ),
                const Divider(height: 1),
                ListTile(
                key: const Key('buka_profil_kesehatan'),
                leading: const Icon(Icons.emergency_outlined),
                title: const Text('Profil kesehatan & kartu darurat'),
                subtitle: const _MenuSubtitle(
                'Golongan darah, alergi, kontak darurat — offline'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/kesehatan/profil-kesehatan'),
                ),
                const Divider(height: 1),
                ListTile(
                key: const Key('buka_catatan_medis'),
                leading: const Icon(Icons.medical_information_outlined),
                title: const Text('Brankas catatan medis'),
                subtitle: const _MenuSubtitle(
                'Lab, resep, imunisasi, tagihan medis + cari kata'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/kesehatan/catatan-medis'),
                ),
                const Divider(height: 1),
                ListTile(
                key: const Key('buka_peringatan_dini'),
                leading: const Icon(Icons.notifications_active_outlined),
                title: const Text('Peringatan dini'),
                subtitle: const _MenuSubtitle(
                'Pantauan pola dari catatan sendiri, ambang bisa diatur'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/kesehatan/peringatan-dini'),
                ),
                const Divider(height: 1),
                ListTile(
                key: const Key('buka_kunjungan'),
                leading: const Icon(Icons.description_outlined),
                title: const Text('Mode kunjungan dokter'),
                subtitle: const _MenuSubtitle(
                'Ringkasan 30 hari jadi 1 halaman PDF'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/kesehatan/kunjungan'),
                ),
          ],
        ),
        _Kelompok(
          nomor: 5,
          ikon: Icons.insights_outlined,
          judul: 'Kelola & Tinjau',
          keterangan: 'Lihat polanya: pekan, bulan, tahun',
          anak: <Widget>[
                ListTile(
                key: const Key('buka_analitik'),
                leading: const Icon(Icons.insights_outlined),
                title: const Text('Analitik pribadi'),
                subtitle: const _MenuSubtitle('Ringkasan 7/30/90 hari & 1 tahun — '
                'tiap angka menyebut sumbernya'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/analitik'),
                ),
                const Divider(height: 1),
                ListTile(
                key: const Key('buka_tinjauan_pekan'),
                leading: const Icon(Icons.event_repeat_outlined),
                title: const Text('Tinjauan pekan'),
                subtitle: const _MenuSubtitle('Apa yang membaik, perlu perhatian, '
                'dan fokus pekan depan'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/tinjauan-pekan'),
                ),
                const Divider(height: 1),
                ListTile(
                key: const Key('buka_tinjauan_tahun'),
                leading: const Icon(Icons.event_note_outlined),
                title: const Text('Tinjauan tahun'),
                subtitle: const _MenuSubtitle('"Your Year in Life" — muncul setelah '
                'ada data 6 bulan'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/tinjauan-tahun'),
                ),
                const Divider(height: 1),
                ListTile(
                key: const Key('buka_lini_masa'),
                leading: const Icon(Icons.timeline_outlined),
                title: const Text('Lini masa hidup'),
                subtitle: const _MenuSubtitle('Seluruh kejadian per bulan, bisa '
                'dicari & disaring per modul'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/lini-masa'),
                ),
                const Divider(height: 1),
                ListTile(
                key: const Key('buka_temuan_pintar'),
                leading: const Icon(Icons.lightbulb_outline),
                title: const Text('Temuan pintar'),
                subtitle: const _MenuSubtitle('Hal yang menyimpang dari catatan — '
                'selalu disertai tabel & periode datanya'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/temuan-pintar'),
                ),
                const Divider(height: 1),
                ListTile(
                key: const Key('buka_temuan'),
                leading: const Icon(Icons.timeline_outlined),
                title: const Text('Pola di Catatan'),
                subtitle: const _MenuSubtitle(
                'Hubungan antar catatan (minimal 14 hari berpasangan)'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/temuan'),
                ),
          ],
        ),
        _Kelompok(
          nomor: 6,
          ikon: Icons.family_restroom_outlined,
          judul: 'Keluarga, Dokumen & Perjalanan',
          keterangan: 'Orang dekat, berkas penting, dan bepergian',
          anak: <Widget>[
                ListTile(
                key: const Key('buka_keluarga'),
                leading: const Icon(Icons.family_restroom_outlined),
                title: const Text('Keluarga & Anggota'),
                subtitle: const _MenuSubtitle(
                'Anggota keluarga, pemilik & penanggung jawab item'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/keluarga'),
                ),
                const Divider(height: 1),
                ListTile(
                key: const Key('buka_orang'),
                leading: const Icon(Icons.people_outline),
                title: const Text('Orang & Kontak'),
                subtitle: const _MenuSubtitle(
                'Dokter, guru, tetangga, montir — di luar keluarga inti'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/orang'),
                ),
                const Divider(height: 1),
                ListTile(
                key: const Key('buka_sub_akses_keluarga'),
                leading: const Icon(Icons.vpn_key_outlined),
                title: const Text('Sub-akses keluarga'),
                subtitle: const _MenuSubtitle('Pilih sendiri modul apa yang boleh '
                'dilihat anggota keluarga'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/keluarga/sub-akses'),
                ),
                const Divider(height: 1),
                ListTile(
                key: const Key('buka_dokumen'),
                leading: const Icon(Icons.folder_outlined),
                title: const Text('Dokumen & Masa Berlaku'),
                subtitle: const _MenuSubtitle(
                'Masa berlaku berkas & pengingat sebelum kedaluwarsa'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/dokumen'),
                ),
                const Divider(height: 1),
                ListTile(
                key: const Key('buka_perjalanan'),
                leading: const Icon(Icons.flight_takeoff_outlined),
                title: const Text('Perjalanan'),
                subtitle: const _MenuSubtitle('Itinerary, tiket, hotel, anggaran, '
                'daftar bawaan, dokumen + jurnal perjalanan'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/perjalanan'),
                ),
          ],
        ),
        _Kelompok(
          nomor: 7,
          ikon: Icons.psychology_alt_outlined,
          judul: 'Belajar & Pikiran',
          keterangan: 'Enam modul yang sebelumnya tertanam tanpa pintu masuk',
          anak: <Widget>[
                ListTile(
                key: const Key('buka_pengetahuan'),
                leading: const Icon(Icons.hub_outlined),
                title: const Text('Pengetahuan'),
                subtitle: const _MenuSubtitle('Enam alat berpikir dalam satu tempat: catatan, keputusan, belajar, buku'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/pengetahuan'),
                ),
                const Divider(height: 1),
                ListTile(
                key: const Key('buka_pengetahuan_catatan'),
                leading: const Icon(Icons.sticky_note_2_outlined),
                title: const Text('Catatan & Ide'),
                subtitle: const _MenuSubtitle('Tiap catatan bisa menunjuk catatan lain — bukan tumpukan yang mati'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/pengetahuan/catatan'),
                ),
                const Divider(height: 1),
                ListTile(
                key: const Key('buka_pengetahuan_keputusan'),
                leading: const Icon(Icons.account_tree_outlined),
                title: const Text('Jurnal Keputusan'),
                subtitle: const _MenuSubtitle('Catat pilihan, alasan, dan hasilnya — pelajari keputusan sendiri'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/pengetahuan/keputusan'),
                ),
                const Divider(height: 1),
                ListTile(
                key: const Key('buka_pengetahuan_belajar'),
                leading: const Icon(Icons.school_outlined),
                title: const Text('Pelacakan Pembelajaran'),
                subtitle: const _MenuSubtitle('Apa yang sedang dipelajari, sejauh mana, dan langkah berikutnya'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/pengetahuan/pembelajaran'),
                ),
                const Divider(height: 1),
                ListTile(
                key: const Key('buka_pengetahuan_ulangan'),
                leading: const Icon(Icons.style_outlined),
                title: const Text('Pengulangan Berkala'),
                subtitle: const _MenuSubtitle('Kartu ulangan dengan jadwal ingat — biar tidak cepat lupa'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/pengetahuan/ulangan'),
                ),
                const Divider(height: 1),
                ListTile(
                key: const Key('buka_pengetahuan_bacaan'),
                leading: const Icon(Icons.menu_book_outlined),
                title: const Text('Buku & Bacaan'),
                subtitle: const _MenuSubtitle('Sedang dibaca, mau dibaca, sudah selesai — plus catatan per buku'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/pengetahuan/bacaan'),
                ),
                const Divider(height: 1),
                ListTile(
                key: const Key('buka_pengetahuan_tautan'),
                leading: const Icon(Icons.link_outlined),
                title: const Text('Penghubung Pengetahuan'),
                subtitle: const _MenuSubtitle('Tautan antara catatan, buku, dan keputusan supaya saling menerangkan'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/pengetahuan/tautan'),
                ),
          ],
        ),
        _Kelompok(
          nomor: 8,
          ikon: Icons.settings_outlined,
          judul: 'Aplikasi & Data',
          keterangan: 'Akun, cadangan, pengaturan, dan daftar seluruh fitur',
          anak: <Widget>[
                Consumer(
                  builder: (context, ref, _) {
                    final sesi = ref.watch(sesiAkunProvider).value;
                    return ListTile(
                      key: const Key('buka_akun'),
                      leading: const Icon(Icons.cloud_sync_outlined),
                      title: const Text('Akun & Sinkron'),
                      subtitle: _MenuSubtitle(sesi == null
                          ? 'Belum masuk — masuk supaya semua HP isinya sama'
                          : 'Masuk sebagai ${sesi.nama}'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.push('/akun'),
                    );
                  },
                ),
                const Divider(height: 1),
                ListTile(
                key: const Key('buka_audit'),
                leading: const Icon(Icons.history_outlined),
                title: const Text('Jejak Perubahan Data'),
                subtitle: const _MenuSubtitle(
                'Jejak perubahan data di perangkat Anda'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/audit'),
                ),
                const Divider(height: 1),
                ListTile(
                key: const Key('buka_cadangan_lainnya'),
                leading: const Icon(Icons.backup_outlined),
                title: const Text('Cadangan & Pemulihan'),
                subtitle: const _MenuSubtitle(
                'Ekspor & pulihkan seluruh data, termasuk data pilar V2'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/cadangan'),
                ),
                const Divider(height: 1),
                ListTile(
                key: const Key('buka_pengaturan'),
                leading: const Icon(Icons.settings_outlined),
                title: const Text('Pengaturan'),
                subtitle: const _MenuSubtitle('Pemasukan bulanan, ibadah, versi aplikasi'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/pengaturan'),
                ),
                const Divider(height: 1),
                ListTile(
                key: const Key('buka_peta_fitur'),
                leading: const Icon(Icons.map_outlined),
                title: const Text('Semua Fitur'),
                subtitle: _MenuSubtitle(
                '${ringkasanPetaFitur()[StatusFitur.selesai]} dari '
                '${petaFitur.length} butir sudah selesai — lihat tandanya'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/peta-fitur'),
                ),
          ],
        ),
            Text(
              'Personal Life OS · versi $versiAplikasi (build $nomorBuild)',
              style: tema.textTheme.bodySmall
                  ?.copyWith(color: tema.colorScheme.outline),
            ),
          ],
        ),
      ),
    );
  }
}

/// Satu kelompok menu: judul + keterangan singkat di atas, kartu isi di bawah.
class _Kelompok extends StatelessWidget {
  const _Kelompok({
    required this.nomor,
    required this.ikon,
    required this.judul,
    required this.keterangan,
    required this.anak,
  });

  final int nomor;
  final IconData ikon;
  final String judul;
  final String keterangan;
  final List<Widget> anak;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 2),
            child: Row(
              children: <Widget>[
                Icon(ikon, size: 18, color: tema.colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '$nomor · $judul',
                    style: tema.textTheme.titleSmall?.copyWith(
                      color: tema.colorScheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
            child: Text(
              keterangan,
              style: tema.textTheme.bodySmall
                  ?.copyWith(color: tema.colorScheme.outline),
            ),
          ),
          Card(margin: EdgeInsets.zero, child: Column(children: anak)),
        ],
      ),
    );
  }
}

class _MenuSubtitle extends StatelessWidget {
  const _MenuSubtitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      );
}
