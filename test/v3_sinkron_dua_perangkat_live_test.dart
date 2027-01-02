/// Uji sambung NYATA dua perangkat untuk FR-150 (sinkron seluruh tabel):
/// dua "HP" = dua basis data terpisah, menembak server sungguhan
/// `https://lifeos.sam.university` (bawaan `KlienAkun`).
///
/// Yang dibuktikan di sini (bukan diandaikan):
///  1. Catatan dari HP A sampai ke HP B — termasuk kolom **skema v26**
///     (kalori/met/ulangan/satuan_hitung pada aktivitas, kalori pada catatan makan).
///  2. Ubahan di HP B kembali ke HP A.
///  3. Hapus di HP B ikut hilang di HP A.
///  4. Akun lain TIDAK menerima apa pun dari akun ini (pemisahan akun).
///  5. Sinkron kedua tidak mengirim apa-apa (tidak ada pantulan).
///
/// Dijalankan hanya saat diminta (membuat akun uji di server sungguhan):
///   flutter test --dart-define=LIFEOS_UJI_LIVE=1 test/v3_sinkron_dua_perangkat_live_test.dart
library;

import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull;
import 'package:flutter/services.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_life_os/core/akun/klien_akun.dart';
import 'package:personal_life_os/core/platform/berkas_medis.dart';
import 'package:personal_life_os/core/platform/brankas_rahasia.dart';
import 'package:personal_life_os/core/sinkron/sinkron_semua.dart';
import 'package:personal_life_os/data/database/database.dart';
import 'package:personal_life_os/data/repository/pengaturan_repository.dart';


const List<int> _magic = [0x50, 0x4c, 0x4f, 0x54];

/// Keystore tiruan (sama seperti uji lampiran): enkripsi = magic + xor 0xa5.
void _pasangKeystoreTiruan() {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(const MethodChannel(kanalBerkasMedis),
          (call) async {
    final args = Map<String, Object?>.from(call.arguments as Map);
    final source = File(args['sumber']! as String);
    final target = File(args['tujuan']! as String);
    if (call.method == 'enkripsi') {
      final bytes = await source.readAsBytes();
      await target.writeAsBytes([..._magic, ...bytes.map((b) => b ^ 0xa5)],
          flush: true);
      return true;
    }
    if (call.method == 'dekripsi') {
      final bytes = await source.readAsBytes();
      if (bytes.length <= _magic.length ||
          !_magic.asMap().entries.every((e) => bytes[e.key] == e.value)) {
        return false;
      }
      await target.writeAsBytes(
          bytes.skip(_magic.length).map((b) => b ^ 0xa5).toList(),
          flush: true);
      return true;
    }
    return false;
  });
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(const MethodChannel(kanalBrankasRahasia),
          (call) async {
    final args = (call.arguments as Map).cast<String, dynamic>();
    if (call.method == 'enkripsiSandi') {
      return '${args['sandi']}|${base64Encode(utf8.encode(args['teks'] as String))}';
    }
    if (call.method == 'dekripsiSandi') {
      final parts = (args['amplop'] as String).split('|');
      if (parts.length != 2 || parts.first != args['sandi']) return null;
      return utf8.decode(base64Decode(parts.last));
    }
    return null;
  });
}

Future<File> _berkasTerenkripsi(
    Directory root, String nama, List<int> bytes) async {
  final folder = Directory('${root.path}/lampiran')
    ..createSync(recursive: true);
  final polos = File('${root.path}/$nama.raw')..writeAsBytesSync(bytes);
  final sandi = File('${folder.path}/$nama.enc');
  await enkripsiBerkas(sumber: polos.path, tujuan: sandi.path);
  await polos.delete();
  return sandi;
}

void main() {
  const String nilaiLive = String.fromEnvironment('LIFEOS_UJI_LIVE');
  final bool jalankanLive = nilaiLive == '1' || nilaiLive == 'true';

  final klien = KlienAkun(namaPerangkat: 'uji-dua-perangkat');
  const String sandiUji = 'sandi-uji-contoh-02';

  String tokenA = '';
  String emailA = '';
  String tokenB = '';
  String emailB = '';

  test('FR-150 dua perangkat lewat server nyata: pindah, ubah, hapus, terpisah',
      () async {
    if (!jalankanLive) {
      markTestSkipped('uji dua perangkat sungguhan hanya saat LIFEOS_UJI_LIVE=1');
      return;
    }
    HttpOverrides.global = null;

    final cap = DateTime.now().millisecondsSinceEpoch;
    emailA = 'dua.a.$cap@lifeos.test';
    emailB = 'dua.b.$cap@lifeos.test';

    final sesiA = await klien.daftar(
        email: emailA, nama: 'Uji Perangkat A', sandi: sandiUji);
    tokenA = sesiA.token;
    final sesiB = await klien.daftar(
        email: emailB, nama: 'Uji Perangkat B', sandi: sandiUji);
    tokenB = sesiB.token;

    final hpA = AppDatabase.forTesting(NativeDatabase.memory());
    final hpB = AppDatabase.forTesting(NativeDatabase.memory());
    final hpC = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(() async {
      await hpA.close();
      await hpB.close();
      await hpC.close();
      // Akun uji dihapus lagi supaya tidak menumpuk di server.
      for (final t in <String>[tokenA, tokenB]) {
        if (t.isEmpty) continue;
        try {
          await klien.hapusAkun(token: t, sandi: sandiUji);
        } on AkunGagal catch (e) {
          // ignore: avoid_print
          print('Pembersihan akun uji gagal: ${e.pesan}');
        }
      }
    });

    SinkronSemua mesin(AppDatabase db) => SinkronSemua(
          db: db,
          klien: klien,
          pengaturan: PengaturanRepository(db),
        );

    final tgl = DateTime(2026, 10, 12);
    // ── HP A mencatat beberapa hal, termasuk kolom skema v26 ──
    await hpA.into(hpA.aktivitas).insert(AktivitasCompanion.insert(
          jenis: 'push_up',
          durasiMenit: 5,
          tanggal: tgl,
          kalori: const Value(22.17),
          met: const Value(3.8),
          ulangan: const Value(100),
          satuanHitung: const Value('ulangan'),
        ));
    await hpA.into(hpA.catatanMakan).insert(CatatanMakanCompanion.insert(
          jenis: 'sarapan',
          isi: 'Roti telur',
          waktu: tgl,
          kalori: const Value(500),
        ));
    await hpA.into(hpA.catatanAir).insert(CatatanAirCompanion.insert(
          waktu: tgl,
          jumlahMl: const Value(300),
        ));
    await hpA.into(hpA.ukuranTubuh).insert(UkuranTubuhCompanion.insert(
          jenis: 'berat',
          nilai: 70,
          tanggal: tgl,
        ));
    await hpA.into(hpA.tidur).insert(TidurCompanion.insert(
          tanggal: tgl,
          jamTidur: DateTime(2026, 10, 11, 23),
          jamBangun: DateTime(2026, 10, 12, 6),
          durasiMenit: 420,
        ));
    await hpA.into(hpA.catatanSiklus).insert(
        CatatanSiklusCompanion.insert(mulai: DateTime(2026, 10, 1)));

    final hasilA = await mesin(hpA).jalan(token: tokenA);
    expect(hasilA.dikirim, greaterThan(0),
        reason: 'HP A harus mengirim baris ke server');

    // ── HP B menarik ──
    await mesin(hpB).jalan(token: tokenA);

    final akB = await hpB.select(hpB.aktivitas).get();
    expect(akB, hasLength(1), reason: 'aktivitas HP A harus sampai ke HP B');
    expect(akB.single.jenis, 'push_up');
    expect(akB.single.kalori!, closeTo(22.17, 0.01));
    expect(akB.single.met!, closeTo(3.8, 0.01));
    expect(akB.single.ulangan, 100);
    expect(akB.single.satuanHitung, 'ulangan');

    final makanB = await hpB.select(hpB.catatanMakan).get();
    expect(makanB, hasLength(1));
    expect(makanB.single.isi, 'Roti telur');
    expect(makanB.single.kalori, 500);

    expect(await hpB.select(hpB.catatanAir).get(), hasLength(1));
    expect(await hpB.select(hpB.ukuranTubuh).get(), hasLength(1));
    expect((await hpB.select(hpB.tidur).get()).single.durasiMenit, 420);
    expect(await hpB.select(hpB.catatanSiklus).get(), hasLength(1));

    // ── HP B mengubah kalori makan, lalu menghapus catatan air ──
    await Future<void>.delayed(const Duration(seconds: 1));
    await (hpB.update(hpB.catatanMakan)).write(
      const CatatanMakanCompanion(kalori: Value(650)),
    );
    await (hpB.delete(hpB.catatanAir)).go();
    await mesin(hpB).jalan(token: tokenA);

    // ── HP A menarik: ubahan & hapus harus sampai ──
    await mesin(hpA).jalan(token: tokenA);
    final makanA = await hpA.select(hpA.catatanMakan).get();
    expect(makanA.single.kalori, 650,
        reason: 'ubahan kalori di HP B harus kembali ke HP A');
    expect(await hpA.select(hpA.catatanAir).get(), isEmpty,
        reason: 'hapus di HP B harus ikut hilang di HP A');

    // ── Sinkron ulang tidak mengirim apa-apa (tidak ada pantulan) ──
    final ulang = await mesin(hpA).jalan(token: tokenA);
    expect(ulang.dikirim, 0);

    // ── Pemisahan akun: akun B tidak boleh menerima apa pun dari akun A ──
    await mesin(hpC).jalan(token: tokenB);
    expect(await hpC.select(hpC.aktivitas).get(), isEmpty,
        reason: 'akun lain tidak boleh menerima aktivitas akun ini');
    expect(await hpC.select(hpC.catatanMakan).get(), isEmpty);
    expect(await hpC.select(hpC.ukuranTubuh).get(), isEmpty);
    expect(await hpC.select(hpC.tidur).get(), isEmpty);

    emailA = '';
    emailB = '';
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('FR-150 lampiran terenkripsi pindah HP lewat server nyata', () async {
    if (!jalankanLive) {
      markTestSkipped('uji dua perangkat sungguhan hanya saat LIFEOS_UJI_LIVE=1');
      return;
    }
    TestWidgetsFlutterBinding.ensureInitialized();
    HttpOverrides.global = null;
    _pasangKeystoreTiruan();

    final cap = DateTime.now().millisecondsSinceEpoch;
    final email = 'dua.lamp.$cap@lifeos.test';
    final sesi =
        await klien.daftar(email: email, nama: 'Uji Lampiran', sandi: sandiUji);
    final token = sesi.token;

    final hpA = AppDatabase.forTesting(NativeDatabase.memory());
    final hpB = AppDatabase.forTesting(NativeDatabase.memory());
    final rootA = await Directory.systemTemp.createTemp('live_lamp_A_');
    final rootB = await Directory.systemTemp.createTemp('live_lamp_B_');
    addTearDown(() async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel(kanalBerkasMedis), null);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
              const MethodChannel(kanalBrankasRahasia), null);
      await hpA.close();
      await hpB.close();
      for (final d in <Directory>[rootA, rootB]) {
        if (await d.exists()) await d.delete(recursive: true);
      }
      try {
        await klien.hapusAkun(token: token, sandi: sandiUji);
      } on AkunGagal catch (e) {
        // ignore: avoid_print
        print('Pembersihan akun uji lampiran gagal: ${e.pesan}');
      }
    });

    // Kunci data bersama (di perangkat nyata ditukar lewat amplop kunci).
    final kunci = List<int>.generate(32, (i) => i + 7);
    SinkronSemua mesin(AppDatabase db, Directory root) => SinkronSemua(
          db: db,
          klien: klien,
          pengaturan: PengaturanRepository(db),
          penentuFolderLampiran: () async => root,
        )..pakaiKunci(kunci);

    // Berkas 2 potongan lebih sedikit (2 × 24 KiB + 13 byte).
    final payload = List<int>.generate(2 * 24 * 1024 + 13, (i) => (i * 31) & 0xff);
    final berkasA = await _berkasTerenkripsi(rootA, 'arsip', payload);
    await hpA.into(hpA.lampiran).insert(LampiranCompanion.insert(
          uid: const Value('abcdefabcdefabcdefabcdefabcdef01'),
          indukTabel: 'dokumen',
          indukUid: 'dokumen-uji',
          jenis: 'dokumen',
          berkas: berkasA.path,
          keterangan: const Value('bukti.pdf'),
          ukuranByte: Value(await berkasA.length()),
        ));

    final kirim = await mesin(hpA, rootA).jalan(token: token);
    expect(kirim.dikirim, greaterThan(1),
        reason: 'lampiran + potongan biner harus terkirim');

    await mesin(hpB, rootB).jalan(token: token);
    final lampiranB = await hpB.select(hpB.lampiran).get();
    expect(lampiranB, hasLength(1),
        reason: 'metadata lampiran harus sampai ke HP B');
    expect(lampiranB.single.berkas, isNot(berkasA.path),
        reason: 'path HP A tidak boleh dipakai di HP B');

    final pulih = File('${rootB.path}/pulih.raw');
    final ok = await dekripsiBerkas(sumber: lampiranB.single.berkas, tujuan: pulih.path);
    expect(ok, isTrue, reason: 'berkas di HP B harus bisa didekripsi');
    expect(pulih.readAsBytesSync(), payload,
        reason: 'isi lampiran di HP B harus sama persis dengan aslinya');
  }, timeout: const Timeout(Duration(minutes: 3)));
}
