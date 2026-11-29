import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/daten/gliederung.dart';
import 'package:heftpilot/daten/inhalt.dart';
import 'package:heftpilot/daten/listendatei.dart';
import 'package:heftpilot/utilities/inhalte.dart';
import 'package:heftpilot/utilities/statistik.dart';
import 'package:heftpilot/utilities/statistik_laden.dart';
import 'package:heftpilot/widgets/ausgeblendete_hefte_page.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'hilfen.dart';

const _zugang = ServerZugang('https://example.org/heftpilot/k', 'u', 'p');

String _datei(String titel, {String? art, String? thema, String dok = 'e/s1',
        String richtung = 'hin', int reihe = 1}) =>
    jsonEncode({
      'title': titel,
      if (art != null) 'art': art,
      'ort': {'heft': 1, 'thema': thema, 'reihenfolge': reihe},
      'words': [
        for (final w in ['a', 'b', 'c'])
          {
            'word': '$w?',
            'definition': w,
            'dokument': dok,
            'schluessel': w,
            'richtung': richtung,
          }
      ],
    });

void main() {
  late Directory tmp;
  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('heftpilot_review');
    await testUmgebung(tmp);
    Inhalte.zugangFuerTests = () => _zugang;
  });
  tearDown(() async {
    Inhalte.zugangFuerTests = null;
    await testEnde(tmp);
  });

  group('a package in format 2 loads again only once', () {
    test('a list without a kind does not make it load at every start',
        () async {
      // loaded by the old app: no places
      await Ablage.uebernehmen([listeLesen('{"title":"Englisch: A"}')],
          paket: 'englisch');
      final zip = ZipEncoder().encodeBytes(Archive()
        ..addFile(ArchiveFile(
            '1.json',
            utf8.encode(_datei('Englisch: A')).length,
            utf8.encode(_datei('Englisch: A')))));
      final p = Paket.fromJson({
        'id': 'englisch',
        'titel': 'Englisch',
        'version': 'v1',
        'datei': 'pakete/englisch.zip',
        'sha256': sha256.convert(zip).toString(),
        'inhalt': ['Englisch: A'],
      }, format: 2);
      expect(await Inhalte.mussNachgeladen(p), isTrue);
      Inhalte.client = MockClient((r) async => http.Response.bytes(zip, 200));
      await Inhalte.laden(p);
      // the list still has no kind (the server sent none) …
      expect(await Ablage.listenOhneOrt('englisch'), isTrue);
      // … but it is not loaded again and again
      expect(await Inhalte.mussNachgeladen(p), isFalse);
      expect(await Inhalte.istNeu(p), isFalse);
    });

    test('"Neu" is marked when only some of the lists have a kind', () async {
      await Ablage.uebernehmen([
        listeLesen(_datei('A', art: 'eintrag', dok: 'g/a'), klasse: 'k'),
        listeLesen(_datei('B', dok: 'g/b'), klasse: 'k'),
      ], paket: 'p');
      await Ablage.uebernehmen([
        listeLesen(_datei('A', art: 'eintrag', dok: 'g/a'), klasse: 'k'),
        listeLesen(_datei('B', dok: 'g/b'), klasse: 'k'),
        listeLesen(_datei('C', art: 'eintrag', dok: 'g/c'), klasse: 'k'),
      ], paket: 'p');
      expect(await Ablage.neuSchluessel(), {'k|g/c'});
    });
  });

  group('two lists with the same key', () {
    test('the first keeps it, the other gets its topic added', () {
      final a = listeLesen(
          _datei('Englisch → Deutsch: 1 Unit 1',
              art: 'vokabeln', thema: 't1', dok: 'e/s5'),
          klasse: 'k');
      final b = listeLesen(
          _datei('Englisch → Deutsch: 2 Unit 2',
              art: 'vokabeln', thema: 't2', dok: 'e/s5'),
          klasse: 'k');
      final c = listeLesen(
          _datei('Englisch → Deutsch: 3 Unit 3',
              art: 'vokabeln', thema: 't3', dok: 'e/s9'),
          klasse: 'k');
      expect(a.schluessel, b.schluessel); // the problem
      final r = Ablage.schluesselEindeutig([a, b, c]);
      expect(r[0].schluessel, a.schluessel); // stays as it was
      expect(r[1].schluessel, '${a.schluessel}~t2');
      expect(r[2].schluessel, c.schluessel);
      expect(r.map((e) => e.schluessel).toSet().length, 3);
      // load again with the same order: the same keys
      expect(Ablage.schluesselEindeutig([a, b, c])[1].schluessel,
          '${a.schluessel}~t2');
    });

    test('favourite and star of one list do not show on the other', () async {
      final a = listeLesen(
          _datei('Englisch → Deutsch: 1 A',
              art: 'vokabeln', thema: 't1', dok: 'e/s5'),
          klasse: 'k');
      final b = listeLesen(
          _datei('Englisch → Deutsch: 2 B',
              art: 'vokabeln', thema: 't2', dok: 'e/s5'),
          klasse: 'k');
      await Ablage.uebernehmen([a, b], paket: 'englisch');
      final listen = await Ablage.listen();
      expect(listen.map((l) => l.schluessel).toSet().length, 2);
      final zweite = listen.firstWhere((l) => l.thema == 't2');
      await Ablage.favoritSetzen(zweite.schluessel, true);
      final erste = listen.firstWhere((l) => l.thema == 't1');
      expect(await Ablage.favoriten(), isNot(contains(erste.schluessel)));
    });
  });

  group('hidden exercise books', () {
    testWidgets('one that is not in the catalogue can be shown again',
        (t) async {
      await t.runAsync(() async {
        await Ablage.heftAusblenden('weg', 3, true);
      });
      await t.pumpWidget(const MaterialApp(home: AusgeblendeteHeftePage()));
      for (var i = 0; i < 10; i++) {
        await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
        await t.pump();
      }
      expect(find.text('Heft 3'), findsOneWidget);
      expect(find.text('Weg'), findsOneWidget);
      await t.tap(find.text('Einblenden'));
      for (var i = 0; i < 10; i++) {
        await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
        await t.pump();
      }
      expect(await t.runAsync(Ablage.ausgeblendet), isEmpty);
      expect(find.textContaining('kein Heft ausgeblendet'), findsOneWidget);
    });

    test('"Heute dran" suggests nothing from them, the parents see them',
        () async {
      const gl = PaketGliederung('Englisch', [
        Heft('englisch', 1, 'Vokabelheft', 'seite'),
        Heft('englisch', 2, 'Schulheft', 'datum'),
      ], [
        Thema('englisch', 't1', 1, '1', 'A', '1 A'),
        Thema('englisch', 't2', 2, '1', 'B', '1 B'),
      ]);
      String liste(String titel, int heft, String thema, String dok) =>
          jsonEncode({
            'title': titel,
            'art': 'eintrag',
            'ort': {'heft': heft, 'thema': thema, 'reihenfolge': 1},
            'words': [
              for (final w in ['a', 'b', 'c'])
                {
                  'word': '$w?',
                  'definition': w,
                  'dokument': dok,
                  'schluessel': w
                }
            ],
          });
      await Ablage.uebernehmen([
        listeLesen(liste('Englisch: Heft eins', 1, 't1', 'e/1'), klasse: 'k'),
        listeLesen(liste('Englisch: Heft zwei', 2, 't2', 'e/2'), klasse: 'k'),
      ], paket: 'englisch', gliederung: gl);
      await Ablage.heftAusblenden('englisch', 1, true);

      final d = await StatistikDaten.laden();
      expect(d.listen.length, 2); // the parents' statistics: both
      expect(d.sichtbar.map((l) => l.liste.titel), ['Englisch: Heft zwei']);
      final neu = d.vorschlaege.where((v) => v.art == VorschlagArt.neu);
      expect(neu.single.text, 'Neu: Englisch: Heft zwei');
    });
  });

  group('subject names in the app', () {
    test('"Mathe" is "Mathematik", everything else stays', () {
      expect(fachAnzeigeName('Mathe'), 'Mathematik');
      expect(fachAnzeigeName(' mathe '), 'Mathematik');
      expect(fachAnzeigeName('Mathematik'), 'Mathematik');
      expect(fachAnzeigeName('Englisch'), 'Englisch');
      expect(fachAnzeigeName('Mathe: Brüche'), 'Mathematik: Brüche');
      final p = Paket.fromJson({
        'id': 'mathe',
        'titel': 'Mathe',
        'version': 'v',
        'datei': 'x',
      });
      expect(p.titel, 'Mathematik');
    });
  });

  group('titles in the app', () {
    test('a title that starts with "Mathe" starts with "Mathematik"', () {
      expect(titelAnzeige('Mathe: Brüche'), 'Mathematik: Brüche');
      expect(titelAnzeige('Mathe'), 'Mathematik');
      expect(titelAnzeige('Mathematik: Brüche'), 'Mathematik: Brüche');
      expect(titelAnzeige('Mathematikbuch'), 'Mathematikbuch');
      expect(titelAnzeige('Englisch: Mathe-Wörter'), 'Englisch: Mathe-Wörter');
      expect(titelAnzeige('Geographie: Karten'), 'Geographie: Karten');
      // the stored title stays as the server wrote it
      const l = Liste(nr: 1, schluessel: 'k', titel: 'Mathe: Teiler');
      expect(l.titel, 'Mathe: Teiler');
      expect(l.anzeigeTitel, 'Mathematik: Teiler');
    });
  });

  group('catalogue', () {
    test('a field of the wrong type is "not readable", no crash', () async {
      Inhalte.client = MockClient((r) async => http.Response.bytes(
          utf8.encode(jsonEncode({
            'format': 2,
            'pakete': [
              {
                'id': 'e',
                'version': 'v',
                'datei': 'x',
                'hefte': [
                  {'name': 'Heft ohne Nummer'}
                ]
              }
            ]
          })),
          200));
      await expectLater(
          Inhalte.katalogLesen(),
          throwsA(isA<InhalteFehler>()
              .having((e) => e.text, 'text', contains('nicht lesbar'))));
      // the device is untouched
      expect(await Ablage.listen(), isEmpty);
    });
  });
}
