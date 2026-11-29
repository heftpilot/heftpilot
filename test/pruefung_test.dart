import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'dart:convert';

import 'package:heftpilot/daten/inhalt.dart';
import 'package:heftpilot/daten/listendatei.dart';
import 'package:heftpilot/utilities/pruefung.dart';

Karte karte(int nr, String frage, {List<String> falsch = const []}) =>
    Karte(nr: nr, frage: frage, falsch: falsch);

void main() {
  mehrfachTests();
  final liste = <(Karte, String)>[
    (karte(1, 'Was zeigt ein Senkrechtluftbild?'), 'Das Gebiet genau von oben.'),
    (karte(2, 'Was verbindet ein Schrägluftbild?'),
        'Die gewohnte Seitenansicht mit der Ansicht von oben.'),
    (karte(3, 'Was ist eine Karte?'), 'Eine verkleinerte Abbildung der Wirklichkeit.'),
    (karte(4, 'Kann man Höhen erkennen?'), 'Nein, nicht mehr.'),
    (karte(5, 'Von wo aus?'), 'Flugzeug'),
  ];

  test('Auswahl: die richtige und zwei andere Antworten der Liste', () {
    final a = auswahlFuer(liste[0].$1, liste[0].$2, liste, zufall: Random(1))!;
    expect(a.optionen.length, 3);
    expect(a.optionen, contains('Das Gebiet genau von oben.'));
    expect(a.optionen.toSet().length, 3);
    expect(a.optionen, isNot(contains('Nein, nicht mehr.'))); // never yes/no
  });

  test('Ja/Nein-Antworten werden zu Ja oder Nein', () {
    final a = auswahlFuer(liste[3].$1, liste[3].$2, liste)!;
    expect(a.optionen, ['Ja', 'Nein']);
    expect(a.richtig, 'Nein');
  });

  test('eigene falsche Antworten (X:) gehen vor', () {
    final k = karte(6, 'Wofür steht SW?', falsch: ['Südosten', 'Nordwesten']);
    final a = auswahlFuer(k, 'Südwesten', [...liste, (k, 'Südwesten')])!;
    expect(a.optionen.toSet(), {'Südwesten', 'Südosten', 'Nordwesten'});
  });

  test('gleiche Frage in einer anderen Karte ist keine falsche Antwort', () {
    final k1 = karte(1, 'sie'), k2 = karte(2, 'sie'), k3 = karte(3, 'wir');
    final a = auswahlFuer(
        k1, 'she', [(k1, 'she'), (k2, 'they'), (k3, 'we')]);
    expect(a, isNull); // only "we" is left: not enough
  });

  test('zu wenige Karten: keine Auswahl', () {
    expect(auswahlFuer(liste[0].$1, liste[0].$2, liste.sublist(0, 2)), isNull);
  });

  test('Lücken werden der Reihe nach herausgeschnitten', () {
    final l = lueckenFuer('Die gewohnte Seitenansicht mit der Ansicht von oben.',
        ['Seitenansicht', 'oben'])!;
    expect(l.luecken, ['Seitenansicht', 'oben']);
    expect(l.teile, ['Die gewohnte ', ' mit der Ansicht von ', '.']);
    expect(lueckenFuer('Text', ['fehlt']), isNull);
  });

  test('Lücke prüfen wie beim Schreiben', () {
    expect(lueckeRichtig('seitenansicht', 'Seitenansicht'), isTrue);
    expect(lueckeRichtig('Draufsicht', 'Seitenansicht'), isFalse);
    expect(lueckeGenau('seitenansicht', 'Seitenansicht'), isTrue);
    expect(lueckeGenau('Seitenansich', 'Seitenansicht'), isFalse);
  });

  test('Vokabellisten erkennen', () {
    expect(istVokabelliste('Englisch → Deutsch'), isTrue);
    expect(istVokabelliste('Geographie: Himmelsrichtungen'), isFalse);
  });

  test('Karte: Lücken und falsche Antworten aus der Listendatei', () {
    final e = listeLesen(jsonEncode({
      'title': 'Geographie',
      'words': [
        {
          'word': 'Was verbindet ein Schrägluftbild?',
          'luecken': ['Seitenansicht'],
          'falsch': ['Nur die Dächer'],
        },
        {'word': 'x'},
      ],
    }));
    expect(e.karten.first.luecken, ['Seitenansicht']);
    expect(e.karten.first.falsch, ['Nur die Dächer']);
    expect(e.karten.last.luecken, isEmpty);
    expect(e.karten.last.falsch, isEmpty);
  });
}

void mehrfachTests() {
  Karte mc(String frage,
          {List<String> richtig = const ['Mund', 'Magen', 'Darm'],
          List<String> falsch = const []}) =>
      Karte(
          nr: 1,
          frage: frage,
          richtig: richtig,
          antworten: richtig,
          falsch: falsch);

  group('Multiple Choice', () {
    final andere = <(Karte, String)>[
      (karte(10, 'Hauptstadt von Bayern?'), 'München'),
      (karte(11, 'Hauptstadt von Hessen?'), 'Wiesbaden'),
      (karte(12, 'Hauptstadt von Sachsen?'), 'Dresden'),
      (karte(13, 'Hauptstadt von Berlin?'), 'Berlin'),
      (karte(14, 'Verdauungsorgane?'), 'Mund'), // same text as a right answer
    ];

    test('alle richtigen und bis zu drei falsche Optionen', () {
      final k = mc('Verdauung?');
      final a = mehrfachFuer(k, andere, zufall: Random(2))!;
      expect(a.richtig, {'Mund', 'Magen', 'Darm'});
      expect(a.optionen.toSet().length, a.optionen.length);
      expect(a.optionen.length, 3 + 3);
      expect(a.optionen.where((o) => !a.richtig.contains(o)).length, 3);
    });

    test('eigene falsche Antworten (X:) gehen vor und genügen allein', () {
      final k = mc('Verdauung?', falsch: ['Lunge', 'Herz']);
      final a = mehrfachFuer(k, andere)!;
      expect(a.optionen.toSet(), {'Mund', 'Magen', 'Darm', 'Lunge', 'Herz'});
    });

    test('von Hand gesetzte falsche Antworten kommen alle, nicht nur drei', () {
      final k = mc('Verdauung?',
          falsch: ['Lunge', 'Herz', 'Niere', 'Leber', 'Milz']);
      final a = mehrfachFuer(k, andere)!;
      expect(a.optionen.length, 3 + 5);
      expect(a.optionen, contains('Milz'));
    });

    test('keine Option, die auch richtig wäre', () {
      final k = mc('Verdauung?', falsch: ['mund', 'Lunge']);
      final a = mehrfachFuer(k, andere)!;
      expect(a.optionen, isNot(contains('mund')));
      expect(a.optionen.where((o) => !a.richtig.contains(o)), ['Lunge']);
    });

    test('ohne falsche Option oder ohne Mehrfachkarte gibt es keine Auswahl',
        () {
      expect(mehrfachFuer(mc('Verdauung?'), const []), isNull);
      expect(mehrfachFuer(karte(1, 'Frage'), andere), isNull);
      expect(mehrfachFuer(mc('x', richtig: ['nur eine']), andere), isNull);
    });

    test('richtig nur, wenn alle richtigen und keine falsche angekreuzt sind',
        () {
      const a = MehrfachAuswahl(['A', 'B', 'C', 'X'], {'A', 'B', 'C'});
      expect(mehrfachPruefen(a, {'A', 'B', 'C'}).richtig, isTrue);

      final fehlt = mehrfachPruefen(a, {'A', 'B'});
      expect(fehlt.richtig, isFalse);
      expect(fehlt.fehlend, ['C']);
      expect(fehlt.zuViel, isEmpty);

      final zuviel = mehrfachPruefen(a, {'A', 'B', 'C', 'X'});
      expect(zuviel.richtig, isFalse);
      expect(zuviel.zuViel, ['X']);

      final beides = mehrfachPruefen(a, {'A', 'X'});
      expect(beides.fehlend, ['B', 'C']);
      expect(beides.zuViel, ['X']);

      expect(mehrfachPruefen(a, {}).richtig, isFalse); // nothing ticked
    });
  });
}
