import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/daten/inhalt.dart';
import 'package:heftpilot/daten/listendatei.dart';
import 'package:heftpilot/daten/schluessel.dart';
import 'package:heftpilot/utilities/reise.dart';
import 'package:heftpilot/utilities/wortkasten.dart';

import 'hilfen.dart';

const _klasse = '2026-27-5c';

/// A vocabulary list in package format 6.
String vokabeln(String richtung, List<(String, String, String)> karten,
    {String titel = 'Englisch → Deutsch'}) {
  return jsonEncode({
    'title': titel,
    'description': '',
    'datum': '2026-10-02',
    'words': [
      for (final (dok, fremd, deutsch) in karten)
        {
          'word': richtung == 'hin' ? fremd : deutsch,
          'definition': richtung == 'hin' ? deutsch : fremd,
          'dokument': dok,
          'schluessel': vokabelSchluessel(fremd, deutsch),
          'richtung': richtung,
        }
    ],
    'subsets': [
      {'from': 0, 'to': 1, 'dokument': 'englisch/s1', 'titel': 'Heft S. 1'},
    ],
  });
}

/// A subject list; a card with an id: has [id], otherwise no key in the file.
String sachfach(List<(String, String, String?)> karten) => jsonEncode({
      'title': 'Geographie: Luftbilder',
      'words': [
        for (final (frage, antwort, id) in karten)
          {
            'word': frage,
            'definition': antwort,
            'dokument': 'geographie/2026-10-02-luftbilder',
            'schluessel': id ?? frageSchluessel(frage),
          }
      ],
    });

Future<List<Karte>> kartenVon(String titel) async {
  final l = (await Ablage.listen()).lastWhere((l) => l.titel == titel);
  return Ablage.karten(l.nr);
}

void main() {
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('heftpilot_ablage');
    await testUmgebung(tmp);
  });

  tearDown(() => testEnde(tmp));

  group('Listendatei', () {
    test('Karte ohne Antwort und doppelte Antworten', () async {
      await Ablage.uebernehmen([
        listeLesen(jsonEncode({
          'title': 'T',
          'words': [
            {'word': 'leer'},
            {
              'word': 'dog',
              'definition': 'Hund',
              'answers': [
                {'answer': 'Hund'},
                {'answer': 'der Hund'}
              ]
            },
          ],
        }))
      ]);
      final k = await kartenVon('T');
      expect(k.first.antworten, isEmpty);
      // single answer first; duplicates are only hidden in the chips
      expect(k.last.antworten, ['Hund', 'Hund', 'der Hund']);
    });

    test('Liste ohne Karten und Teile; ungültige Datei bricht ab', () async {
      final e = listeLesen('{"title": "Leer"}');
      expect(e.karten, isEmpty);
      expect(e.teile, isEmpty);
      expect(() => listeLesen('{kaputt'), throwsA(isA<ListenFehler>()));
      expect(() => listeLesen('[1, 2]'), throwsA(isA<ListenFehler>()));
    });

    test('Lücken und falsche Antworten: Liste, Text oder kaputt', () {
      final e = listeLesen(jsonEncode({
        'title': 'G',
        'words': [
          {'word': 'a', 'luecken': ['Seitenansicht', 3], 'falsch': ['x']},
          {'word': 'b', 'luecken': '["oben"]', 'falsch': 'kaputt'},
          {'word': 'c', 'luecken': {'nicht': 'liste'}},
        ],
      }));
      expect(e.karten[0].luecken, ['Seitenansicht', '3']);
      expect(e.karten[0].falsch, ['x']);
      expect(e.karten[1].luecken, ['oben']);
      expect(e.karten[1].falsch, isEmpty);
      expect(e.karten[2].luecken, isEmpty);
    });

    test('Format 6: Datum, Teile mit Dokument und Titel, Arbeitsblätter',
        () async {
      await Ablage.uebernehmen([
        listeLesen(
            vokabeln('hin', [
              ('englisch/s1', 'dog', 'Hund'),
              ('englisch/s1', 'cat', 'Katze'),
            ]),
            klasse: _klasse)
      ]);
      final l = (await Ablage.listen()).single;
      expect(l.datum, '2026-10-02');
      expect(l.klasse, _klasse);
      expect(l.schluessel, '$_klasse|vokabeln:hin:englisch/s1');
      final t = (await Ablage.teile(l.nr)).single;
      expect(t.dokument, 'englisch/s1');
      expect(t.titel, 'Heft S. 1');
      final k = (await Ablage.karten(l.nr)).first;
      expect(k.richtung, Richtung.hin);
      expect(k.schluessel, 'dog=hund');
    });

    test('eigene Liste ohne Server-Schlüssel: Titel und Frage', () {
      final e = listeLesen('{"title": "Meine", "words": [{"word": "x"}]}');
      expect(e.karten.single.dokument, 'eigen:Meine');
      expect(e.karten.single.schluessel, frageSchluessel('x'));
      expect(e.schluessel, '|eigen:Meine');
    });
  });

  group('Teile', () {
    final karten = [for (var i = 0; i < 5; i++) Karte(frage: 'k$i')];

    test('Positionen ab 0, bis einschließlich', () {
      final t = teileAufloesen([const Teil(von: 1, bis: 2)], karten).single;
      expect(t.karten.map((k) => k.frage), ['k1', 'k2']);
    });

    test('fehlende Grenzen: Anfang bzw. Ende der Liste', () {
      expect(teileAufloesen([const Teil(bis: 1)], karten).single.karten.length,
          2);
      expect(teileAufloesen([const Teil(von: 3)], karten).single.karten.length,
          2);
    });

    test('gekappt am Listenende; leere Teile fehlen und zählen nicht mit', () {
      final t = teileAufloesen([
        const Teil(von: 0, bis: 1),
        const Teil(von: 7, bis: 9), // outside: hidden
        const Teil(von: 3, bis: 99),
      ], karten);
      expect(t.map((x) => x.name), ['Teil 1', 'Teil 2']);
      expect(t.last.karten.map((k) => k.frage), ['k3', 'k4']);
    });

    test('Titel aus dem Paket statt „Teil n“', () {
      final t = teileAufloesen(
          [const Teil(von: 0, bis: 0, titel: 'Heft S. 5')], karten);
      expect(t.single.name, 'Heft S. 5');
    });
  });

  test('Liste löschen: keine Karten und Teile bleiben zurück, Lernstand schon',
      () async {
    await Ablage.uebernehmen([
      listeLesen(File('test/fixtures/definition_format.json').readAsStringSync())
    ]);
    final l = (await Ablage.listen()).single;
    final k = (await Ablage.karten(l.nr)).first;
    await Wortkasten.antwort(k, true);
    await Ablage.listeLoeschen(l.nr);

    final db = await Ablage.db;
    for (final tabelle in ['liste', 'karte', 'teil']) {
      final n = await db.rawQuery('SELECT COUNT(*) AS n FROM $tabelle');
      expect(n.single['n'], 0, reason: tabelle);
    }
    await Ablage.uebernehmen([
      listeLesen(File('test/fixtures/definition_format.json').readAsStringSync())
    ]);
    await Wortkasten.laden();
    expect(Wortkasten.fach((await kartenVon(l.titel)).first), 2);
  });

  group('Lernstand an stabilen Schlüsseln', () {
    test('beide Richtungen haben je einen eigenen Lernstand', () async {
      final karten = [('englisch/s1', 'she', 'sie'), ('englisch/s1', 'they', 'sie')];
      await Ablage.uebernehmen([
        listeLesen(vokabeln('hin', karten), klasse: _klasse),
        listeLesen(vokabeln('zurueck', karten, titel: 'Deutsch → Englisch'),
            klasse: _klasse),
      ]);
      final hin = await kartenVon('Englisch → Deutsch');
      final zurueck = await kartenVon('Deutsch → Englisch');
      await Wortkasten.antwort(hin.first, true);
      expect(Wortkasten.fach(hin.first), 2);
      expect(Wortkasten.fach(zurueck.first), 0);
      // "sie = she" and "sie = they" stay two cards
      expect(Wortkasten.fach(hin.last), 0);
    });

    test('Paket neu laden: Lernstand bleibt, mit und ohne id:', () async {
      final datei = sachfach([
        ('Was ist eine Karte?', 'Eine Abbildung', 'karte'),
        ('Von wo aus?', 'Flugzeug', null),
      ]);
      await Ablage.uebernehmen([listeLesen(datei, klasse: _klasse)],
          paket: 'geo');
      var k = await kartenVon('Geographie: Luftbilder');
      for (final karte in k) {
        await Wortkasten.antwort(karte, true);
      }

      await Ablage.uebernehmen([listeLesen(datei, klasse: _klasse)],
          paket: 'geo');
      expect(await Ablage.listen(), hasLength(1)); // replaced, not doubled
      await Wortkasten.laden(); // as after a restart
      k = await kartenVon('Geographie: Luftbilder');
      expect(k.map(Wortkasten.fach), [2, 2]);
    });

    test('geänderte Frage: gleiche id: gleicher Lernstand, ohne id: neue Karte',
        () async {
      await Ablage.uebernehmen([
        listeLesen(
            sachfach([
              ('Was ist eine Karte?', 'Eine Abbildung', 'karte'),
              ('Von wo aus?', 'Flugzeug', null),
            ]),
            klasse: _klasse)
      ], paket: 'geo');
      for (final karte in await kartenVon('Geographie: Luftbilder')) {
        await Wortkasten.antwort(karte, true);
      }
      await Ablage.uebernehmen([
        listeLesen(
            sachfach([
              ('Was ist eigentlich eine Karte?', 'Eine Abbildung', 'karte'),
              ('Von wo aus wird fotografiert?', 'Flugzeug', null),
            ]),
            klasse: _klasse)
      ], paket: 'geo');
      final k = await kartenVon('Geographie: Luftbilder');
      expect(Wortkasten.fach(k.first), 2);
      expect(Wortkasten.fach(k.last), 0);
    });

    test('andere Klasse: eigener Lernstand', () async {
      final datei = sachfach([('Von wo aus?', 'Flugzeug', 'flug')]);
      await Ablage.uebernehmen([
        listeLesen(datei, klasse: 'a'),
        listeLesen(datei, klasse: 'b'),
      ]);
      final listen = await Ablage.listen();
      final a = (await Ablage.karten(listen.first.nr)).single;
      final b = (await Ablage.karten(listen.last.nr)).single;
      await Wortkasten.antwort(a, true);
      expect(Wortkasten.fach(b), 0);
    });
  });

  test('Paket ersetzen: nur seine Listen', () async {
    final datei =
        File('test/fixtures/definition_format.json').readAsStringSync();
    await Ablage.uebernehmen([listeLesen(datei)]); // loaded by hand
    await Ablage.uebernehmen([listeLesen(datei)], paket: 'englisch');
    await Ablage.uebernehmen([listeLesen(datei)], paket: 'englisch');
    final listen = await Ablage.listen();
    expect(listen.length, 2);
    expect(listen.where((l) => l.paket == 'englisch').length, 1);
    expect(listen.where((l) => l.paket == null).length, 1);
  });

  test('Stempel, Sterne, Belohnungen, Runden und Favoriten bleiben gespeichert',
      () async {
    await Reise.vergeben(const Kapitel('k1', 'Kapitel 1'), 3, 3);
    await Reise.sternVergeben('liste#teil1');
    await Reise.belohnungenSetzen([const Belohnung(2, 'Eis')]);
    await Ablage.rundeSetzen('liste', '{"x":1}');
    await Ablage.favoritSetzen('liste', true);

    await Reise.laden();
    expect(Reise.hatStempel('k1'), isTrue);
    expect(Reise.stempel.single.kapitel, 'Kapitel 1');
    expect(Reise.hatStern('liste#teil1'), isTrue);
    expect(Reise.belohnungen.single.text, 'Eis');
    expect(await Ablage.rundeLesen('liste'), '{"x":1}');
    expect(await Ablage.favoriten(), {'liste'});
    await Ablage.rundeSetzen('liste', null);
    await Ablage.favoritSetzen('liste', false);
    expect(await Ablage.rundeLesen('liste'), isNull);
    expect(await Ablage.favoriten(), isEmpty);
  });
}
