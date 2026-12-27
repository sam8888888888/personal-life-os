/// Audit nomor 1: sesudah "Cabut perangkat", HP lain harus memakai kunci baru.
library;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_life_os/core/akun/klien_akun.dart';
import 'package:personal_life_os/core/platform/brankas_rahasia.dart';
import 'package:personal_life_os/core/sinkron/enkripsi_sinkron.dart';
import 'package:personal_life_os/core/sinkron/kunci_gelombang3.dart';
import 'package:personal_life_os/core/sinkron/kunci_sinkron.dart';
import 'package:personal_life_os/data/database/database.dart';
import 'package:personal_life_os/data/repository/pengaturan_repository.dart';

import 'bantuan/gudang_memori.dart';
import 'v3_rotasi_lintas_perangkat_test.dart' show ServerV2;

const String _email = 'uji@contoh.id';

class _Hp {
  _Hp(ServerV2 server, String uid) {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final rahasia =
        PenyimpanRahasia(PengaturanRepository(db), gudang: GudangMemori());
    sinkron = KunciSinkron(rahasia);
    kunci = KunciGelombang3(
        rahasia: rahasia,
        klien: KlienAkun(pengirim: server.kirim),
        email: _email,
        deviceUid: uid);
  }

  late final KunciSinkron sinkron;
  late final KunciGelombang3 kunci;
}

void main() {
  late ServerV2 server;
  late _Hp hp1;
  late _Hp hp2;
  late List<int> kunciLama;
  late String kodePulih;

  setUp(() async {
    server = ServerV2();
    server.tokenKePerangkat['tok1'] = 'hp1';
    server.tokenKePerangkat['tok2'] = 'hp2';
    hp1 = _Hp(server, 'hp1');
    hp2 = _Hp(server, 'hp2');
    kunciLama = kunciDataBaru();
    await hp1.sinkron.simpanKunci(_email, kunciLama);
    await hp2.sinkron.simpanKunci(_email, kunciLama);
    kodePulih = (await hp1.kunci.siapkan(token: 'tok1')).kodePulihBaru!;
  });

  Future<void> cabut() async {
    await hp1.kunci.cabutDanPutar(
        token: 'tok1', deviceUidDicabut: 'hp3', baris: const []);
  }

  test('sebelum ada pencabutan, kunci sinkron lama tetap dipakai', () async {
    await hp2.kunci.pulihkanDenganKode(token: 'tok2', kode: kodePulih);
    expect(
        await hp2.kunci.kunciDataSinkron(sinkron: hp2.sinkron, token: 'tok2'),
        kunciLama);
  });

  test('sesudah pencabutan, HP lain otomatis memakai kunci yang sama',
      () async {
    await hp2.kunci.pulihkanDenganKode(token: 'tok2', kode: kodePulih);
    await cabut();

    final baru1 = await hp1.kunci.samakanKunciSinkron(hp1.sinkron);
    final baru2 =
        await hp2.kunci.kunciDataSinkron(sinkron: hp2.sinkron, token: 'tok2');

    expect(baru1, isNot(kunciLama));
    expect(baru2, baru1);
    expect(await hp2.sinkron.kunciTersimpan(_email), baru1);
  });

  test('HP tanpa amplop baru dihentikan, lalu pulih dengan kode pulih',
      () async {
    await cabut();

    await expectLater(
        hp2.kunci.kunciDataSinkron(sinkron: hp2.sinkron, token: 'tok2'),
        throwsA(isA<AkunGagal>()));

    await hp2.kunci.pulihkanDenganKode(token: 'tok2', kode: kodePulih);
    expect(
        await hp2.kunci.kunciDataSinkron(sinkron: hp2.sinkron, token: 'tok2'),
        await hp1.kunci.samakanKunciSinkron(hp1.sinkron));
  });
}
