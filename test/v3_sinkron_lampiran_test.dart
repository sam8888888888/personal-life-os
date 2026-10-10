import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_life_os/core/akun/klien_akun.dart';
import 'package:personal_life_os/core/platform/berkas_medis.dart';
import 'package:personal_life_os/core/platform/brankas_rahasia.dart';
import 'package:personal_life_os/core/sinkron/sinkron_semua.dart';
import 'package:personal_life_os/data/database/database.dart';
import 'package:personal_life_os/data/repository/pengaturan_repository.dart';

class _ServerMultiAkun {
  final Map<String, List<Map<String, dynamic>>> data = {};
  final Map<String, int> revisi = {};

  Future<Map<String, dynamic>> kirim(
    String metode,
    String jalur, {
    Map<String, dynamic>? isi,
    String? token,
  }) async {
    if (jalur != '/sinkron' || token == null) return {'ok': true};
    final rows = data.putIfAbsent(token, () => <Map<String, dynamic>>[]);
    var head = revisi[token] ?? 0;
    var diterima = 0;
    for (final dynamic raw in (isi?['perubahan'] as List?) ?? const []) {
      final change = (raw as Map).cast<String, dynamic>();
      final index = rows.indexWhere(
        (r) =>
            r['tabel'] == change['tabel'] &&
            r['id_lokal'] == change['id_lokal'],
      );
      if (index >= 0) rows.removeAt(index);
      head++;
      rows.add({...change, 'revisi': head});
      diterima++;
    }
    revisi[token] = head;
    final since = (isi?['sejak'] as num?)?.toInt() ?? 0;
    final changes = rows.where((r) => (r['revisi'] as int) > since).toList()
      ..sort((a, b) => (a['revisi'] as int).compareTo(b['revisi'] as int));
    return {
      'diterima': diterima,
      'revisi': head,
      'konflik': 0,
      'perubahan': changes.take(500).toList(),
    };
  }
}

const List<int> _magic = [0x50, 0x4c, 0x4f, 0x54];

void _pasangKeystoreTiruan() {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(const MethodChannel(kanalBerkasMedis), (
        call,
      ) async {
        final args = Map<String, Object?>.from(call.arguments as Map);
        final source = File(args['sumber']! as String);
        final target = File(args['tujuan']! as String);
        if (call.method == 'enkripsi') {
          final bytes = await source.readAsBytes();
          await target.writeAsBytes([
            ..._magic,
            ...bytes.map((b) => b ^ 0xa5),
          ], flush: true);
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
            flush: true,
          );
          return true;
        }
        return false;
      });
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(const MethodChannel(kanalBrankasRahasia), (
        MethodCall call,
      ) async {
        final Map<String, dynamic> args = (call.arguments as Map)
            .cast<String, dynamic>();
        if (call.method == 'enkripsiSandi') {
          return '${args['sandi']}|${base64Encode(utf8.encode(args['teks'] as String))}';
        }
        if (call.method == 'dekripsiSandi') {
          final List<String> parts = (args['amplop'] as String).split('|');
          if (parts.length != 2 || parts.first != args['sandi']) return null;
          return utf8.decode(base64Decode(parts.last));
        }
        return null;
      });
}

Future<File> _buatBerkasTerenkripsi(
  Directory root,
  String nama,
  List<int> bytes,
) async {
  final folder = Directory('${root.path}/lampiran')
    ..createSync(recursive: true);
  final plain = File('${root.path}/$nama.raw')..writeAsBytesSync(bytes);
  final encrypted = File('${folder.path}/$nama.enc');
  await enkripsiBerkas(sumber: plain.path, tujuan: encrypted.path);
  await plain.delete();
  return encrypted;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase a, b, c;
  late Directory rootA, rootB, rootC;
  late _ServerMultiAkun server;
  late SinkronSemua syncA, syncB, syncC;
  final key = List<int>.generate(32, (i) => i + 1);
  const uidLampiran = '1234567890abcdef1234567890abcdef';

  setUp(() async {
    _pasangKeystoreTiruan();
    a = AppDatabase.forTesting(NativeDatabase.memory());
    b = AppDatabase.forTesting(NativeDatabase.memory());
    c = AppDatabase.forTesting(NativeDatabase.memory());
    rootA = await Directory.systemTemp.createTemp('sync_lampiran_A_');
    rootB = await Directory.systemTemp.createTemp('sync_lampiran_B_');
    rootC = await Directory.systemTemp.createTemp('sync_lampiran_C_');
    server = _ServerMultiAkun();
    SinkronSemua buat(AppDatabase db, Directory root) => SinkronSemua(
      db: db,
      klien: KlienAkun(pengirim: server.kirim),
      pengaturan: PengaturanRepository(db),
      penentuFolderLampiran: () async => root,
    )..pakaiKunci(key);
    syncA = buat(a, rootA);
    syncB = buat(b, rootB);
    syncC = buat(c, rootC);
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel(kanalBerkasMedis), null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel(kanalBrankasRahasia),
          null,
        );
    await a.close();
    await b.close();
    await c.close();
    for (final dir in [rootA, rootB, rootC]) {
      if (await dir.exists()) await dir.delete(recursive: true);
    }
  });

  test(
    'lampiran terenkripsi lintas HP, tanpa path/plaintext, akun terisolasi',
    () async {
      final payload = List<int>.generate(
        2 * 24 * 1024 + 13,
        (i) => (i * 37) & 0xff,
      );
      final source = await _buatBerkasTerenkripsi(rootA, 'arsip', payload);
      await a
          .into(a.lampiran)
          .insert(
            LampiranCompanion.insert(
              uid: const Value(uidLampiran),
              indukTabel: 'dokumen',
              indukUid: 'dokumen-utama',
              jenis: 'dokumen',
              berkas: source.path,
              keterangan: const Value('bukti-rahasia.pdf'),
              ukuranByte: Value(await source.length()),
            ),
          );

      final sent = await syncA.jalan(token: 'akun-satu');
      expect(sent.dikirim, greaterThan(1));
      final rows = server.data['akun-satu']!
          .where(
            (r) => r['tabel'] == 'lampiran' || r['tabel'] == 'lampiran_biner',
          )
          .toList();
      expect(rows, isNotEmpty);
      final serverJson = jsonEncode(rows);
      expect(serverJson, isNot(contains(source.path)));
      expect(serverJson, isNot(contains('bukti-rahasia.pdf')));
      for (final row in rows) {
        if (row['dihapus'] == true) continue;
        final body = (row['isi'] as Map).cast<String, dynamic>();
        expect(body.keys.toList(), ['terenkripsi']);
        expect(jsonEncode(body).length, lessThan(64 * 1024));
      }

      final received = await syncB.jalan(token: 'akun-satu');
      expect(received.diterapkan, greaterThan(0));
      final copied = await b.select(b.lampiran).getSingle();
      expect(copied.uid, uidLampiran);
      expect(copied.berkas, isNot(source.path));
      expect(copied.berkas, startsWith('${rootB.path}/lampiran/'));
      expect(copied.berkas, endsWith('.enc'));
      expect(await File(copied.berkas).exists(), isTrue);
      final recovered = File('${rootB.path}/cek.raw');
      expect(
        await dekripsiBerkas(sumber: copied.berkas, tujuan: recovered.path),
        isTrue,
      );
      expect(await recovered.readAsBytes(), payload);

      final otherAccount = await syncC.jalan(token: 'akun-dua');
      expect(otherAccount.diterapkan, 0);
      expect(await c.select(c.lampiran).get(), isEmpty);
      expect(server.data['akun-dua'], isEmpty);
    },
  );

  test('FR-27 ekspor/impor terlampir tidak membawa path sumber', () async {
    final payload = List<int>.generate(1800, (i) => (i * 19) & 0xff);
    final source = await _buatBerkasTerenkripsi(rootA, 'ekspor', payload);
    await a
        .into(a.lampiran)
        .insert(
          LampiranCompanion.insert(
            uid: const Value(uidLampiran),
            indukTabel: 'dokumen',
            indukUid: 'dokumen-utama',
            jenis: 'dokumen',
            berkas: source.path,
            ukuranByte: Value(await source.length()),
          ),
        );
    final encryptedBackup = File('${rootA.path}/sinkron.json');
    await syncA.eksporBerkas(encryptedBackup, sandi: 'Uji-LifeOS-42!');
    expect(await encryptedBackup.readAsString(), isNot(contains(source.path)));

    final imported = await syncB.imporBerkas(
      encryptedBackup,
      sandi: 'Uji-LifeOS-42!',
    );
    expect(imported, greaterThan(0));
    final copied = await b.select(b.lampiran).getSingle();
    expect(copied.berkas, isNot(source.path));
    expect(copied.berkas, startsWith('${rootB.path}/lampiran/'));
    final recovered = File('${rootB.path}/hasil-impor.raw');
    expect(
      await dekripsiBerkas(sumber: copied.berkas, tujuan: recovered.path),
      isTrue,
    );
    expect(await recovered.readAsBytes(), payload);
  });

  test(
    'lampiran lama plaintext tetap disandikan sebelum server menerima',
    () async {
      final payload = List<int>.generate(700, (i) => (i * 23) & 0xff);
      final folderA = Directory('${rootA.path}/lampiran')
        ..createSync(recursive: true);
      final source = File('${folderA.path}/lama.pdf')
        ..writeAsBytesSync(payload);
      await a
          .into(a.lampiran)
          .insert(
            LampiranCompanion.insert(
              uid: const Value(uidLampiran),
              indukTabel: 'dokumen',
              indukUid: 'dokumen-utama',
              jenis: 'foto',
              berkas: source.path,
              ukuranByte: Value(payload.length),
            ),
          );

      await syncA.jalan(token: 'akun-satu');
      final String serverJson = jsonEncode(server.data['akun-satu']);
      expect(serverJson, isNot(contains(source.path)));
      expect(serverJson, isNot(contains('lama.pdf')));
      expect(serverJson, isNot(contains(base64Encode(payload))));
      await syncB.jalan(token: 'akun-satu');
      final copied = await b.select(b.lampiran).getSingle();
      expect(copied.berkas, endsWith('.enc'));
      final recovered = File('${rootB.path}/hasil-lama.raw');
      expect(
        await dekripsiBerkas(sumber: copied.berkas, tujuan: recovered.path),
        isTrue,
      );
      expect(await recovered.readAsBytes(), payload);
    },
  );

  test(
    'perubahan mengganti isi; penghapusan membersihkan ciphertext penerima',
    () async {
      final first = List<int>.generate(900, (i) => i & 0xff);
      final fileFirst = await _buatBerkasTerenkripsi(rootA, 'pertama', first);
      final id = await a
          .into(a.lampiran)
          .insert(
            LampiranCompanion.insert(
              uid: const Value(uidLampiran),
              indukTabel: 'dokumen',
              indukUid: 'dokumen-utama',
              jenis: 'dokumen',
              berkas: fileFirst.path,
              ukuranByte: Value(await fileFirst.length()),
            ),
          );
      await syncA.jalan(token: 'akun-satu');
      await syncB.jalan(token: 'akun-satu');
      final oldB = await b.select(b.lampiran).getSingle();

      final second = List<int>.generate(1200, (i) => (i * 11) & 0xff);
      final fileSecond = await _buatBerkasTerenkripsi(rootA, 'kedua', second);
      await (a.update(a.lampiran)..where((t) => t.id.equals(id))).write(
        LampiranCompanion(
          berkas: Value(fileSecond.path),
          ukuranByte: Value(await fileSecond.length()),
        ),
      );
      await syncA.jalan(token: 'akun-satu');
      await syncB.jalan(token: 'akun-satu');
      final newB = await b.select(b.lampiran).getSingle();
      expect(newB.berkas, isNot(oldB.berkas));
      expect(await File(oldB.berkas).exists(), isFalse);
      final recovered = File('${rootB.path}/kedua.raw');
      expect(
        await dekripsiBerkas(sumber: newB.berkas, tujuan: recovered.path),
        isTrue,
      );
      expect(await recovered.readAsBytes(), second);

      await (a.delete(a.lampiran)..where((t) => t.id.equals(id))).go();
      await syncA.jalan(token: 'akun-satu');
      await syncB.jalan(token: 'akun-satu');
      expect(await b.select(b.lampiran).get(), isEmpty);
      expect(await File(newB.berkas).exists(), isFalse);
    },
  );

  test('path di luar folder aman ditolak sebelum dikirim ke server', () async {
    final outsideRoot = await Directory.systemTemp.createTemp('lampiran_luar_');
    addTearDown(() async {
      if (await outsideRoot.exists()) await outsideRoot.delete(recursive: true);
    });
    final outside = File('${outsideRoot.path}/private.pdf')
      ..writeAsBytesSync(List<int>.filled(128, 7));
    await a
        .into(a.lampiran)
        .insert(
          LampiranCompanion.insert(
            uid: const Value(uidLampiran),
            indukTabel: 'dokumen',
            indukUid: 'dokumen-utama',
            jenis: 'dokumen',
            berkas: outside.path,
          ),
        );

    await expectLater(
      syncA.jalan(token: 'akun-satu'),
      throwsA(isA<StateError>()),
    );
    expect(server.data['akun-satu'], isNull);
  });

  test(
    'potongan termodifikasi tidak memasang lampiran dan cursor tetap tertahan',
    () async {
      final payload = List<int>.generate(800, (i) => (i * 3) & 0xff);
      final source = await _buatBerkasTerenkripsi(rootA, 'rusak', payload);
      await a
          .into(a.lampiran)
          .insert(
            LampiranCompanion.insert(
              uid: const Value(uidLampiran),
              indukTabel: 'dokumen',
              indukUid: 'dokumen-utama',
              jenis: 'dokumen',
              berkas: source.path,
              ukuranByte: Value(await source.length()),
            ),
          );
      await syncA.jalan(token: 'akun-satu');
      final chunk = server.data['akun-satu']!.firstWhere(
        (r) => r['tabel'] == 'lampiran_biner',
      );
      final encrypted = (chunk['isi'] as Map).cast<String, dynamic>();
      final value = encrypted['terenkripsi'] as String;
      final char = value.endsWith('A') ? 'B' : 'A';
      encrypted['terenkripsi'] = '${value.substring(0, value.length - 1)}$char';

      final result = await syncB.jalan(token: 'akun-satu');
      expect(await b.select(b.lampiran).get(), isEmpty);
      expect(result.pesan, contains('menunggu kunci atau potongan lengkap'));
      expect(await PengaturanRepository(b).baca(SinkronSemua.kunciRevisi), '0');
    },
  );
}
