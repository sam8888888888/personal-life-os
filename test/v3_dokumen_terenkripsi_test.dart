import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_life_os/data/database/database.dart';
import 'package:personal_life_os/data/repository/lampiran_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late Directory root;
  late Directory sourceRoot;
  late File source;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    root = await Directory.systemTemp.createTemp('lifeos_dokumen_enc_');
    sourceRoot = Directory('${root.path}/source')..createSync();
    source = File('${sourceRoot.path}/scan.pdf')
      ..writeAsBytesSync(List<int>.generate(64, (i) => i + 1));
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('lifeos/berkas_medis'),
          null,
        );
    await db.close();
    if (await root.exists()) await root.delete(recursive: true);
  });

  test(
    'lampiran dokumen tersimpan terenkripsi tanpa salinan polos di aplikasi',
    () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('lifeos/berkas_medis'),
            (call) async {
              expect(call.method, 'enkripsi');
              final args = Map<String, Object?>.from(call.arguments as Map);
              expect(args['sumber'], source.path);
              final bytes = await source.readAsBytes();
              await File(args['tujuan']! as String)
                  .writeAsBytes([0x50, 0x4c, ...bytes.map((b) => b ^ 0xff)]);
              return true;
            },
          );

      final repo = LampiranRepository(db, folderInduk: () async => root);
      final lampiran = await repo.simpanTerenkripsi(
        indukTabel: 'dokumen',
        indukUid: 'doc-test-1',
        jalurSumber: source.path,
        keterangan: 'scan.pdf',
      );
      final ciphertext = await File(lampiran.berkas).readAsBytes();

      expect(lampiran.berkas, endsWith('.enc'));
      expect(ciphertext, isNot(equals(await source.readAsBytes())));
      expect(await source.exists(), isTrue);
      expect(await repo.daftar('dokumen', 'doc-test-1'), hasLength(1));
    },
  );

  test(
    'enkripsi gagal: tidak ada baris atau berkas polos yang disimpan',
    () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('lifeos/berkas_medis'),
            (call) async => false,
          );

      final repo = LampiranRepository(db, folderInduk: () async => root);
      await expectLater(
        repo.simpanTerenkripsi(
          indukTabel: 'dokumen',
          indukUid: 'doc-test-2',
          jalurSumber: source.path,
        ),
        throwsA(isA<LampiranGagal>()),
      );

      expect(await repo.daftar('dokumen', 'doc-test-2'), isEmpty);
      expect(await source.exists(), isTrue);
      expect(Directory('${root.path}/lampiran').listSync(), isEmpty);
    },
  );

  test('hapus dokumen membersihkan ciphertext dan metadata lampiran', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('lifeos/berkas_medis'), (
          call,
        ) async {
          final args = Map<String, Object?>.from(call.arguments as Map);
          await File(args['tujuan']! as String)
              .writeAsBytes(List<int>.filled(64, 0));
          return true;
        });

    final repo = LampiranRepository(db, folderInduk: () async => root);
    final lampiran = await repo.simpanTerenkripsi(
      indukTabel: 'dokumen',
      indukUid: 'doc-test-3',
      jalurSumber: source.path,
    );
    final file = File(lampiran.berkas);
    expect(await file.exists(), isTrue);

    await repo.hapusUntukInduk(indukTabel: 'dokumen', indukUid: 'doc-test-3');

    expect(await file.exists(), isFalse);
    expect(await repo.daftar('dokumen', 'doc-test-3'), isEmpty);
  });
}
