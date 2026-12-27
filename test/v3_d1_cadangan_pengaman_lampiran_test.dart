/// D1 — cadangan pengaman sebelum pemulihan harus ikut membawa isi lampiran.
///
/// Sebelum diperbaiki: `_tulisKeFolder` (cadangan pengaman yang ditulis
/// `impor()` sebelum menimpa data) tidak menyertakan `lampiranBiner`. Akibatnya
/// bila pengguna memulihkan dari berkas pengaman itu, seluruh tautan lampiran
/// dikosongkan (`berkas = ''`) — lampiran hilang walau barisnya kembali.
library;

import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_life_os/core/backup/ekspor_impor.dart';
import 'package:personal_life_os/core/platform/berkas_medis.dart';
import 'package:personal_life_os/core/platform/brankas_rahasia.dart';
import 'package:personal_life_os/data/database/database.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const rahasia = MethodChannel(kanalBrankasRahasia);
  const media = MethodChannel(kanalBerkasMedis);

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(rahasia, (call) async {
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
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(media, (call) async {
      final args = (call.arguments as Map).cast<String, dynamic>();
      if (call.method == 'dekripsi') {
        final String encoded = await File(args['sumber'] as String).readAsString();
        if (!encoded.startsWith('TESTENC:')) return false;
        await File(args['tujuan'] as String).writeAsBytes(
            base64Decode(encoded.substring('TESTENC:'.length)));
        return true;
      }
      if (call.method == 'enkripsi') {
        final List<int> bytes =
            await File(args['sumber'] as String).readAsBytes();
        await File(args['tujuan'] as String).writeAsString(
            'TESTENC:${base64Encode(bytes)}');
        return true;
      }
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(rahasia, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(media, null);
  });

  test('cadangan pengaman ikut membawa lampiran — pulih tidak mengosongkan tautan',
      () async {
    final Directory akar = Directory.systemTemp.createTempSync('plo_d1_');
    final Directory folder = Directory('${akar.path}/backup');
    final Directory folderLampiran = Directory('${folder.path}/lampiran');
    await folder.create(recursive: true);
    await folderLampiran.create(recursive: true);
    final AppDatabase db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(() async {
      await db.close();
      if (await akar.exists()) await akar.delete(recursive: true);
    });

    const String isiRahasia = 'isi lampiran yang harus ikut terselamatkan';
    final File isiSumber = File('${folderLampiran.path}/asal.enc');
    await isiSumber.writeAsString(
        'TESTENC:${base64Encode(utf8.encode(isiRahasia))}');
    await db.into(db.lampiran).insert(
          LampiranCompanion.insert(
            uid: const Value('lampiran_d1_1'),
            indukTabel: 'dokumen',
            indukUid: 'dokumen_d1_1',
            jenis: 'dokumen',
            berkas: isiSumber.path,
            keterangan: const Value('Surat uji D1'),
            ukuranByte: Value(utf8.encode(isiRahasia).length),
          ),
        );

    const String sandi = 'sandi-uji-d1';
    final LayananCadangan layanan = LayananCadangan(
      db: db,
      penentuFolder: () async => folder,
    );

    final HasilEkspor ekspor = await layanan.ekspor(sandi: sandi);
    expect(ekspor.terenkripsi, isTrue);

    // Pemulihan memakai cadangan pengaman (bawaan) — berkas pengaman tercipta.
    final HasilImpor pulih1 = await layanan.impor(
      ekspor.path,
      sandi: sandi,
      sudahDikonfirmasi: true,
    );
    expect(pulih1.berhasil, isTrue, reason: pulih1.pesan);
    expect(pulih1.pathCadanganPengaman, isNotNull);

    // Sekarang pulihkan DARI berkas pengaman itu: lampiran wajib tetap terbaca.
    final HasilImpor pulih2 = await layanan.impor(
      pulih1.pathCadanganPengaman!,
      sandi: sandi,
      sudahDikonfirmasi: true,
      buatCadanganPengaman: false,
    );
    expect(pulih2.berhasil, isTrue, reason: pulih2.pesan);

    final LampiranData baris = (await db.select(db.lampiran).get()).single;
    expect(baris.berkas, isNotEmpty,
        reason: 'tautan lampiran tidak boleh dikosongkan saat pulih dari '
            'cadangan pengaman');
    final File berkasPulih = File(baris.berkas);
    expect(await berkasPulih.exists(), isTrue,
        reason: 'berkas lampiran hasil pemulihan harus ada');
    final String tersandi = await berkasPulih.readAsString();
    expect(tersandi, startsWith('TESTENC:'));
    expect(
      utf8.decode(base64Decode(tersandi.substring('TESTENC:'.length))),
      isiRahasia,
    );
  });
}
