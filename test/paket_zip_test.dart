import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/daten/listendatei.dart';
import 'package:heftpilot/daten/paket_zip.dart';
import 'package:heftpilot/utilities/medien.dart';

import 'hilfen.dart';

String liste(String titel) => jsonEncode({
      'title': titel,
      'words': [
        {'word': 'w', 'definition': 'a'}
      ],
    });

void main() {
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('heftpilot_zip');
    await testUmgebung(tmp);
  });

  tearDown(() => testEnde(tmp));

  Future<File> zip(Map<String, String> dateien) async {
    final a = Archive();
    dateien.forEach((name, inhalt) {
      final bytes = utf8.encode(inhalt);
      a.addFile(ArchiveFile(name, bytes.length, bytes));
    });
    final f = File('${tmp.path}/test.zip');
    await f.writeAsBytes(ZipEncoder().encodeBytes(a));
    return f;
  }

  Future<List<String>> titel() async =>
      [for (final l in await Ablage.listen()) l.titel];

  bool arbeitsordnerDa() =>
      Directory('${tmp.path}/tmp/heftpilot_import').existsSync();

  test('Listen auf oberster Ebene, zeichenweise sortiert; anderes ignoriert',
      () async {
    final n = await PaketZip.laden(await zip({
      '2.json': liste('zwei'),
      '10.json': liste('zehn'),
      'B.JSON': liste('B gross'),
      'a.json': liste('a klein'),
      'liesmich.txt': 'nichts',
      'unter/3.json': liste('im Unterordner'),
      'medien/geo/bild.jpg': 'bild',
    }));
    expect(n, 4);
    expect(await titel(), ['zehn', 'zwei', 'B gross', 'a klein']);
    expect(await Medien.lokal(const Medium(art: 'bild', datei: 'medien/geo/bild.jpg')),
        isNotNull);
    expect(arbeitsordnerDa(), isFalse);
  });

  test('gezippter Ordner: 0 Listen; leere ZIP: 0 Listen, kein Fehler', () async {
    expect(await PaketZip.laden(await zip({'ordner/1.json': liste('x')})), 0);
    expect(await PaketZip.laden(await zip({})), 0);
    expect(await Ablage.listen(), isEmpty);
  });

  test('kaputte Listendatei: nichts übernommen, Arbeitsordner weg', () async {
    await expectLater(
        PaketZip.laden(await zip({
          '1.json': liste('gut'),
          '2.json': '{kaputt',
        })),
        throwsA(isA<ListenFehler>()
            .having((e) => e.text, 'text', contains('2.json'))));
    expect(await Ablage.listen(), isEmpty);
    expect(arbeitsordnerDa(), isFalse);
  });

  test('keine ZIP-Datei: verständlicher Fehler', () async {
    final f = File('${tmp.path}/kein.zip')..writeAsStringSync('hallo');
    await expectLater(PaketZip.laden(f), throwsA(isA<ListenFehler>()));
  });

  test('von Hand geladen: eigene Listen ohne Paket; Server-Weg mit Paket und Klasse',
      () async {
    await PaketZip.laden(await zip({'1.json': liste('von Hand')}));
    await PaketZip.laden(await zip({'1.json': liste('vom Server')}),
        paket: 'englisch', klasse: '5c');
    final listen = await Ablage.listen();
    expect(listen.first.paket, isNull);
    expect(listen.first.klasse, '');
    expect(listen.last.paket, 'englisch');
    expect(listen.last.klasse, '5c');
  });

  test('Server-Paket mit kaputter Datei: alte Listen des Pakets bleiben',
      () async {
    await PaketZip.laden(await zip({'1.json': liste('alt')}), paket: 'p');
    await expectLater(
        PaketZip.laden(await zip({'1.json': liste('neu'), '2.json': '['}),
            paket: 'p'),
        throwsA(isA<ListenFehler>()));
    expect(await titel(), ['alt']);
  });
}
