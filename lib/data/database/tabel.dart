/// Skema tabel Drift — SAM Life OS (skema v1).
/// Kolom sengaja memakai teks untuk enum & nilai masa depan (PRD §10):
/// kodeMataUang (default 'IDR') & kanalPengingat (default 'push') sudah
/// disiapkan agar ekspansi multi-mata uang & kanal notifikasi murah (F7).
///
/// Skema v3 (Aaron, 15 Sep 2026 — fondasi V1.5): tabel kas & kekayaan untuk
/// FR-68 (Langganan), FR-71 (Transaksi), FR-72 (AnggaranBulanan) dan FR-76
/// (Aset/Kewajiban + riwayat nilai bulanan). Rancangan kolom mengikuti
/// `rancangan/TABEL_DB_V1_5.md` milik Dinda; keputusan yang saya ambil
/// dicatat di komentar tiap tabel + HANDOVER_V15_DATA_AARON.md.
library;

import 'package:drift/drift.dart';

part 'tabel/tabel_01.dart';
part 'tabel/tabel_02.dart';
part 'tabel/tabel_03.dart';
part 'tabel/tabel_04.dart';
part 'tabel/tabel_05.dart';
