import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/daten/listendatei.dart';

import 'hilfen.dart';

void main() {
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('heftpilot_test');
    await testUmgebung(tmp);
  });

  tearDown(() => testEnde(tmp));

  test('imports the "definition" format of the server packages',
      () async {
    final json =
        await File('test/fixtures/definition_format.json').readAsString();
    await Ablage.uebernehmen([listeLesen(json)]);
    await Ablage.uebernehmen([listeLesen(json)]); // twice: no ID conflict

    final listen = await Ablage.listen();
    expect(listen, hasLength(2));
    final karten = await Ablage.karten(listen.first.nr);
    expect(karten, hasLength(5));
    expect(karten.first.antworten.single, isNotEmpty);
    expect(await Ablage.teile(listen.first.nr), hasLength(1));
  });

  test('imports the "answers" format of older backups', () async {
    final json = await File('test/fixtures/answers_format.json').readAsString();
    await Ablage.uebernehmen([listeLesen(json)]);
    await Ablage.uebernehmen([listeLesen(json)]);

    final listen = await Ablage.listen();
    expect(listen, hasLength(2));
    final karten = await Ablage.karten(listen.last.nr);
    expect(karten.single.antworten, ['Hund', 'der Hund']);
    expect(listen.last.paket, isNull); // number and origin in the file count
  });
}
