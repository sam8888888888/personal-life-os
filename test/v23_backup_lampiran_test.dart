/// Uji FR-128: lampiran masuk cadangan terenkripsi dan dipulihkan lokal.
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

  test('cadangan berfrasa sandi membawa isi lampiran lalu pulih terenkripsi lokal',
      () async {
    final Directory akar = Directory.systemTemp.createTempSync('plo_fr128_');
    final Directory berkasCadangan = Directory('${akar.path}/backup');
    final Directory sumberBerkas = Directory('${akar.path}/source');
    final Directory tujuanBerkas = Directory('${akar.path}/target');
    await berkasCadangan.create();
    await sumberBerkas.create();
    await tujuanBerkas.create();
    final AppDatabase sumber = AppDatabase.forTesting(NativeDatabase.memory());
    final AppDatabase tujuan = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(() async {
      await sumber.close();
      await tujuan.close();
      if (await akar.exists()) await akar.delete(recursive: true);
    });

    const String isiRahasia = 'isi surat yang tidak boleh polos';
    final File isiSumber = File('${sumberBerkas.path}/asal.enc');
    await isiSumber.writeAsString(
        'TESTENC:${base64Encode(utf8.encode(isiRahasia))}');
    await sumber.into(sumber.lampiran).insert(
          LampiranCompanion.insert(
            uid: const Value('lampiran_uji_1'),
            indukTabel: 'dokumen',
            indukUid: 'dokumen_uji_1',
            jenis: 'dokumen',
            berkas: isiSumber.path,
            keterangan: const Value('Surat uji'),
            ukuranByte: Value(utf8.encode(isiRahasia).length),
          ),
        );

    const String sandi = 'sandi-uji-cadangan';
    final LayananCadangan ekspor = LayananCadangan(
      db: sumber,
      penentuFolder: () async => berkasCadangan,
    );
    final HasilEkspor hasilEkspor = await ekspor.ekspor(sandi: sandi);
    final String jsonLuar = await File(hasilEkspor.path).readAsString();
    expect(hasilEkspor.terenkripsi, isTrue);
    expect(jsonLuar, isNot(contains(isiRahasia)));
    expect(jsonLuar, contains(formatCadanganTerenkripsi));

    final LayananCadangan impor = LayananCadangan(
      db: tujuan,
      penentuFolder: () async => tujuanBerkas,
    );
    final HasilImpor hasilImpor = await impor.impor(
      hasilEkspor.path,
      sandi: sandi,
      sudahDikonfirmasi: true,
      buatCadanganPengaman: false,
    );
    expect(hasilImpor.berhasil, isTrue, reason: hasilImpor.pesan);

    final LampiranData pulih =
        (await tujuan.select(tujuan.lampiran).get()).single;
    final File filePulih = File(pulih.berkas);
    expect(await filePulih.exists(), isTrue);
    expect(pulih.berkas, contains('${Platform.pathSeparator}lampiran${Platform.pathSeparator}'));
    expect(await filePulih.readAsString(), isNot(contains(isiRahasia)));
    final String tersandi = await filePulih.readAsString();
    expect(tersandi, startsWith('TESTENC:'));
    expect(
      utf8.decode(base64Decode(tersandi.substring('TESTENC:'.length))),
      isiRahasia,
      reason: 'uji tiruan mengonfirmasi byte pulih hanya lewat kanal dekripsi',
    );
  });
}
