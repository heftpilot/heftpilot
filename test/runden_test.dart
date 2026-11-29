import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/utilities/wortkasten.dart';
import 'package:heftpilot/utilities/darstellung.dart';
import 'package:heftpilot/utilities/erkundung.dart';
import 'package:heftpilot/utilities/reise.dart';
import 'package:heftpilot/utilities/runden.dart';
import 'package:heftpilot/utilities/staedte.dart';
import 'package:heftpilot/utilities/statistik.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('cities', () {
    test('over 100 cities, names unique, places on Earth', () {
      expect(staedte.length, 110);
      expect(staedte.map((s) => s.name).toSet().length, staedte.length);
      for (final s in staedte) {
        expect(s.breite, inInclusiveRange(-90, 90), reason: s.name);
        expect(s.laenge, inInclusiveRange(-180, 180), reason: s.name);
        expect(s.flagge, isNotEmpty, reason: s.name);
        expect(s.wahrzeichen, isNotEmpty, reason: s.name);
      }
    });

    test('the first 30 stay where they were: stamps keep the city name', () {
      expect(
          staedte.take(30).map((s) => s.name),
          [
            'London', 'Dublin', 'Edinburgh', 'New York', 'Toronto', 'Sydney',
            'Kapstadt', 'Paris', 'Rom', 'Madrid', 'Lissabon', 'Reykjavík',
            'Oslo', 'Kopenhagen', 'Wien', 'Athen', 'Istanbul', 'Kairo',
            'Nairobi', 'Dubai', 'Delhi', 'Bangkok', 'Singapur', 'Tokio',
            'Seoul', 'San Francisco', 'Mexiko-Stadt', 'Rio de Janeiro',
            'Buenos Aires', 'Auckland',
          ]);
      expect(ziele.length, staedte.length);
      expect(ziele.first.stadt, 'London');
    });

    test('Germany and its neighbours come right after the first 30', () {
      final naechste = staedte.skip(30).take(20).map((s) => s.name).toList();
      expect(naechste.first, 'München');
      expect(naechste, containsAll(['Hamburg', 'Köln', 'Salzburg', 'Zürich']));
      // weak landmarks and touchy places are gone
      final alle = staedte.map((s) => s.name).toSet();
      for (final weg in [
        'Lagos', 'Kingston', 'Suva', 'Santo Domingo', 'Valletta',
        'Hongkong', 'Taipeh', 'Kiew', 'Moskau', 'Jerusalem'
      ]) {
        expect(alle, isNot(contains(weg)));
      }
    });

    test('Edinburgh has the flag of Scotland, not a black flag', () {
      final f = staedte.firstWhere((s) => s.name == 'Edinburgh').flagge;
      expect(f.runes.first, 0x1F3F4);
      expect(f.runes.length, 7); // flag + five tag letters + end tag
      expect(f.runes.last, 0xE007F);
    });

    test('parts of the world', () {
      Erdteil von(String n) => staedte.firstWhere((s) => s.name == n).erdteil;
      expect(von('Paris'), Erdteil.europa);
      expect(von('Warschau'), Erdteil.europa);
      expect(von('Kairo'), Erdteil.afrika);
      expect(von('Nairobi'), Erdteil.afrika);
      expect(von('Amman'), Erdteil.asien);
      expect(von('Reykjavík'), Erdteil.europa);
      expect(von('Tunis'), Erdteil.afrika);
      expect(von('Algier'), Erdteil.afrika);
      expect(von('Athen'), Erdteil.europa);
      expect(von('Istanbul'), Erdteil.europa);
      expect(von('Marrakesch'), Erdteil.afrika);
      expect(von('Dubai'), Erdteil.asien);
      expect(von('Baku'), Erdteil.asien);
      expect(von('Tokio'), Erdteil.asien);
      expect(von('Lima'), Erdteil.amerika);
      expect(von('Sydney'), Erdteil.ozeanien);
      expect(von('Auckland'), Erdteil.ozeanien);
      expect(von('München'), Erdteil.europa);
    });
  });

  group('round done', () {
    test('75 % right of all cards', () {
      expect(rundeGeschafft(9, 12), isTrue);
      expect(rundeGeschafft(8, 12), isFalse);
      expect(rundeGeschafft(4, 5), isTrue);
      expect(rundeGeschafft(3, 5), isFalse);
      expect(rundeGeschafft(0, 0), isFalse);
    });

    test('at least five cards, unless the list has fewer', () {
      // one or four cards at a time do not earn anything …
      expect(rundeGeschafft(1, 1), isFalse);
      expect(rundeGeschafft(4, 4), isFalse);
      // … but a list of three cards can make a round of all three
      expect(rundeGeschafft(3, 3, verfuegbar: 3), isTrue);
      expect(rundeGeschafft(2, 3, verfuegbar: 3), isFalse);
      expect(rundeGeschafft(1, 1, verfuegbar: 3), isFalse);
      expect(rundeGeschafft(5, 5, verfuegbar: 40), isTrue);
    });
  });

  group('calendar days across the change of the clock', () {
    test('whole days between two dates', () {
      expect(tageZwischen(DateTime(2027, 3, 27), DateTime(2027, 3, 28)), 1);
      expect(tageZwischen(DateTime(2027, 3, 28), DateTime(2027, 3, 29)), 1);
      expect(tageZwischen(DateTime(2027, 3, 20), DateTime(2027, 4, 3)), 14);
      expect(tageZwischen(DateTime(2027, 10, 30), DateTime(2027, 10, 31)), 1);
      expect(tageZwischen(DateTime(2026, 10, 16, 23), DateTime(2026, 10, 16, 1)), 0);
      expect(tageZwischen(DateTime(2026, 10, 16), DateTime(2026, 10, 10)), -6);
    });

    test('days before: calendar days, not 24 hours', () {
      expect(tagText(tagVor(DateTime(2027, 3, 29), 1)), '2027-03-28');
      expect(tagText(tagVor(DateTime(2027, 3, 29), 2)), '2027-03-27');
      expect(tagText(tagVor(DateTime(2027, 3, 1), 1)), '2027-02-28');
      expect(tagText(tagVor(DateTime(2027, 1, 1), 1)), '2026-12-31');
    });

    test('a streak of 14 days over the spring change is 14', () {
      final heute = DateTime(2027, 4, 2);
      final tage = {
        for (var i = 0; i < 14; i++) tagText(tagVor(heute, i)),
      };
      expect(tage.length, 14);
      expect(serieBerechnen(tage, heute), 14);
    });

    test('weeks start on Monday over the change as well', () {
      final w = wochen(const [], {}, DateTime(2027, 4, 2), anzahl: 4);
      expect([for (final x in w) x.montag.weekday], [1, 1, 1, 1]);
      expect(w[1].montag, DateTime(2027, 3, 22));
      expect(w[2].montag, DateTime(2027, 3, 15));
    });

    test('the free day rule counts calendar days as well', () {
      final heute = DateTime(2027, 3, 30);
      // free days on 29 and on 22 March: seven calendar days apart, both free
      final tage = {
        for (final n in [0, 2, 3, 4, 5, 6, 7, 9]) tagText(tagVor(heute, n))
      };
      expect(serieBerechnen(tage, heute), 8);
      // free days on 29 and on 23 March: only six apart, the second breaks it
      final zuNah = {
        for (final n in [0, 2, 3, 4, 5, 6, 8, 9]) tagText(tagVor(heute, n))
      };
      expect(serieBerechnen(zuNah, heute), 6);
    });
  });

  group('streak without punishment', () {
    final heute = DateTime(2026, 10, 16);
    Set<String> tage(List<int> vorTagen) => {
          for (final n in vorTagen) tagText(heute.subtract(Duration(days: n)))
        };

    test('days in a row, today still open', () {
      expect(serieBerechnen({}, heute), 0);
      expect(serieBerechnen(tage([0]), heute), 1);
      expect(serieBerechnen(tage([0, 1, 2]), heute), 3);
      // today without a round does not break it yet
      expect(serieBerechnen(tage([1, 2, 3]), heute), 3);
    });

    test('one free day in seven does not break it, is not counted', () {
      // yesterday free
      expect(serieBerechnen(tage([0, 2, 3]), heute), 3);
      // two free days within a week: broken at the second
      expect(serieBerechnen(tage([0, 2, 4, 5]), heute), 2);
      // two free days a week apart
      expect(serieBerechnen(tage([0, 2, 3, 4, 5, 6, 7, 9]), heute), 8);
    });

    test('a long gap ends it', () {
      expect(serieBerechnen(tage([0, 5, 6, 7]), heute), 1);
      expect(serieBerechnen(tage([10, 11]), heute), 0);
    });
  });

  group('settings and counters', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      Darstellung.stil = Stil.verspielt;
      await Runden.laden();
    });

    test('the game follows the look unless chosen', () async {
      expect(Runden.spielAn, isTrue);
      Darstellung.stil = Stil.sachlich;
      expect(Runden.spielAn, isFalse); // plain look: off by default
      await Runden.spielSetzen(true);
      expect(Runden.spielAn, isTrue);
      Darstellung.stil = Stil.verspielt;
      await Runden.spielSetzen(false);
      await Runden.laden();
      expect(Runden.spielAn, isFalse);
    });

    tearDown(() => Wortkasten.rundenGroesse = 12);

    test('short rounds of 6 are the standard, with three rounds a day',
        () async {
      expect(Wortkasten.rundenGroesse, 6);
      expect(Runden.tagesziel, 3);
      await Runden.rundeSetzen(12);
      expect(Wortkasten.rundenGroesse, 12);
      expect(Runden.tagesziel, 2); // goal not chosen: follows the length
      await Runden.laden();
      expect(Wortkasten.rundenGroesse, 12); // kept
      await Runden.tageszielSetzen(4);
      await Runden.rundeSetzen(6);
      expect(Runden.tagesziel, 4); // a chosen goal stays
    });

    test('the plain look (older children) starts with normal rounds',
        () async {
      await Darstellung.setzen(Stil.sachlich);
      expect(Wortkasten.rundenGroesse, 12);
      expect(Runden.tagesziel, 2);
      await Runden.rundeSetzen(6); // a choice beats the look
      expect(Wortkasten.rundenGroesse, 6);
      await Darstellung.setzen(Stil.verspielt);
      expect(Wortkasten.rundenGroesse, 6);
      Darstellung.beiAenderung = null;
    });

    test('goal, minutes and rounds are kept', () async {
      expect(Runden.tagesziel, 3);
      await Runden.tageszielSetzen(9);
      expect(Runden.tagesziel, 5); // clamped

      final heute = DateTime(2026, 10, 16, 10);
      await Runden.tageszielSetzen(2);
      await Runden.rundeZaehlen(jetzt: heute);
      expect(Runden.tagesFortschritt(jetzt: heute), 0.5);
      await Runden.rundeZaehlen(jetzt: heute);
      await Runden.rundeZaehlen(jetzt: heute);
      expect(Runden.tagesFortschritt(jetzt: heute), 1.0);
      await Runden.rundeZaehlen(jetzt: DateTime(2026, 10, 15));
      await Runden.laden();
      expect((Runden.rundenGesamt, Runden.tageMitRunde), (4, 2));
      expect(Runden.heute(jetzt: heute), 3);
      expect(Runden.serie(jetzt: heute), 2);
    });

    test('puzzle: one piece per round, six in all, new with every stamp',
        () async {
      expect(await Runden.puzzleStand(0), 0);
      for (var i = 0; i < 8; i++) {
        await Runden.puzzleTeil(0);
      }
      expect(await Runden.puzzleStand(0), puzzleTeile);
      expect(await Runden.puzzleStand(1), 0);
    });
  });

  group('exploration', () {
    final ziel = staedte.firstWhere((s) => s.name == 'Paris');

    test('any city in any order, no city twice in a game', () {
      final e = Erkundung(zufall: Random(1));
      final fragen = [for (var i = 0; i < staedte.length; i++) e.frage()];
      // every city exactly once before one comes again
      expect(fragen.map((f) => f.stadt.name).toSet().length, staedte.length);
      // not in the order of the passport
      expect(fragen.take(5).map((f) => f.stadt.name),
          isNot(staedte.take(5).map((s) => s.name)));
      // the next question is again about any city
      expect(e.frage().stadt, isNotNull);
    });

    test('different games start with different cities', () {
      final erste = {
        for (var seed = 0; seed < 30; seed++)
          Erkundung(zufall: Random(seed)).frage().stadt.name
      };
      expect(erste.length, greaterThan(10));
    });

    test('flag, landmark and map are mixed, one kind never twice in a row',
        () {
      final e = Erkundung(zufall: Random(3));
      final fragen = [for (var i = 0; i < 60; i++) e.frage()];
      for (var i = 1; i < fragen.length; i++) {
        expect(fragen[i].art, isNot(fragen[i - 1].art));
      }
      expect(fragen.map((f) => f.art).toSet(), FrageArt.values.toSet());
    });

    test('choices: three, different, the right one among them', () {
      for (var seed = 0; seed < 20; seed++) {
        final e = Erkundung(zufall: Random(seed));
        for (var i = 0; i < 12; i++) {
          final f = e.frage();
          if (f.art == FrageArt.karte) {
            expect(f.optionen, isEmpty);
            continue;
          }
          expect(f.optionen.length, 3);
          expect(f.optionen.map(f.optionText).toSet().length, 3);
          expect(f.optionen.where(f.istRichtig).length, 1);
          expect(f.optionen.map((s) => s.name), contains(f.stadt.name));
        }
      }
    });

    test('no city with the same flag as the right one in the flag question',
        () {
      // New York and San Francisco, Rome and Venice share a flag
      for (var seed = 0; seed < 40; seed++) {
        final e = Erkundung(zufall: Random(seed));
        for (var i = 0; i < 40; i++) {
          final f = e.frage();
          if (f.art != FrageArt.flagge) continue;
          expect(f.optionen.where((s) => s.flagge == f.stadt.flagge).length, 1,
              reason: f.stadt.name);
        }
      }
    });

    test('map: near enough counts (Paris is a city of Europe: 300 km)', () {
      expect(kartePunktRichtig(ziel, 48.9, 2.35), isTrue);
      expect(kartePunktRichtig(ziel, 50.0, 2.35), isTrue); // ~120 km north
      expect(kartePunktRichtig(ziel, 51.5, -0.1), isFalse); // London, 340 km
      expect(kartePunktRichtig(ziel, 40.4, -3.7), isFalse); // Madrid, ~1050 km
      // a city outside Europe: the world map with 1500 km
      final rio = staedte.firstWhere((s) => s.name == 'Rio de Janeiro');
      expect(kartePunktRichtig(rio, -22.9 + 10, -43.2), isTrue); // ~1100 km
      expect(kartePunktRichtig(rio, -22.9 + 20, -43.2), isFalse);
    });

    test('distances', () {
      // Paris – London about 344 km, Paris – Tokyo about 9,700 km
      expect(entfernungKm(48.9, 2.35, 51.5, -0.1), closeTo(344, 15));
      final tokio = staedte.firstWhere((s) => s.name == 'Tokio');
      expect(entfernungKm(ziel.breite, ziel.laenge, tokio.breite, tokio.laenge),
          closeTo(9700, 150));
    });

    test('Europe gets its own, zoomed map, the rest of the world the world map',
        () {
      Stadt von(String n) => staedte.firstWhere((s) => s.name == n);
      expect(ausschnittFuer(von('München')), KartenAusschnitt.europa);
      expect(ausschnittFuer(von('Reykjavík')), KartenAusschnitt.europa);
      expect(ausschnittFuer(von('Athen')), KartenAusschnitt.europa);
      expect(ausschnittFuer(von('Istanbul')), KartenAusschnitt.europa);
      for (final n in ['Kairo', 'Tunis', 'Tokio', 'New York', 'Sydney']) {
        expect(ausschnittFuer(von(n)), KartenAusschnitt.welt, reason: n);
      }
      // every city of Europe lies inside the section
      for (final s in staedte.where((s) => s.erdteil == Erdteil.europa)) {
        const e = KartenAusschnitt.europa;
        expect(s.laenge, inInclusiveRange(e.minLaenge, e.maxLaenge), reason: s.name);
        expect(s.breite, inInclusiveRange(e.minBreite, e.maxBreite), reason: s.name);
      }
    });

    test('on the map of Europe a hit must be close, on the world map not',
        () {
      final muenchen = staedte.firstWhere((s) => s.name == 'München');
      final hamburg = staedte.firstWhere((s) => s.name == 'Hamburg');
      // Hamburg is about 610 km from Munich: wrong on the map of Europe …
      expect(kartePunktRichtig(muenchen, hamburg.breite, hamburg.laenge), isFalse);
      // … a tap 100 km off is right
      expect(kartePunktRichtig(muenchen, 48.14 + 0.9, 11.58), isTrue);
      // a city outside Europe keeps the generous world tolerance
      final kairo = staedte.firstWhere((s) => s.name == 'Kairo');
      expect(kartePunktRichtig(kairo, 30.0 + 10, 31.2), isTrue); // 1100 km
      expect(kartePunktRichtig(kairo, 30.0 + 20, 31.2), isFalse);
    });

    test('section: position and tap are inverse, the corners fit', () {
      for (final a in [KartenAusschnitt.welt, KartenAusschnitt.europa]) {
        final (x, y) = a.punkt(48.9, 2.35, 600, 400);
        final (b, l) = a.koordinaten(x, y, 600, 400);
        expect(b, closeTo(48.9, 1e-9));
        expect(l, closeTo(2.35, 1e-9));
        expect(a.punkt(a.maxBreite, a.minLaenge, 600, 400), (0.0, 0.0));
        expect(a.punkt(a.minBreite, a.maxLaenge, 600, 400), (600.0, 400.0));
      }
      // the map of Europe is about as high as wide (shapes kept)
      expect(KartenAusschnitt.europa.seitenverhaeltnis, closeTo(1.1, 0.05));
    });

    test('map position and tap are inverse', () {
      final (x, y) = kartePunkt(48.9, 2.35, 360, 180);
      expect((x, y), (182.35, 41.1));
      final (b, l) = kartenKoordinaten(x, y, 360, 180);
      expect(b, closeTo(48.9, 1e-9));
      expect(l, closeTo(2.35, 1e-9));
    });
  });
}
