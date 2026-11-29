import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/daten/listendatei.dart';
import 'package:heftpilot/daten/listenstand.dart';
import 'package:heftpilot/utilities/darstellung.dart';
import 'package:heftpilot/utilities/nutzung.dart';
import 'package:heftpilot/utilities/runden.dart';
import 'package:heftpilot/utilities/staedte.dart';
import 'package:heftpilot/utilities/erkundung.dart';
import 'package:heftpilot/widgets/erkundung_seite.dart';
import 'package:heftpilot/widgets/ergebnis_seite.dart';
import 'package:heftpilot/widgets/puzzle_bild.dart';

import 'hilfen.dart';

void main() {
  late Directory tmp;
  setUp(() {
    tmp = Directory.systemTemp.createTempSync('heftpilot_lohn');
    // a still clock: the game has no playing time to write when it closes
    // (a write started on the test's fake clock would never finish)
    final jetzt = DateTime(2026, 10, 23, 9);
    Nutzung.jetzt = () => jetzt;
  });
  tearDown(() async {
    Nutzung.jetzt = DateTime.now;
    Darstellung.stil = Stil.verspielt;
    await testEnde(tmp);
  });

  void hoch(WidgetTester t) {
    t.view.physicalSize = const Size(800, 3000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
  }

  Future<void> warten(WidgetTester t) async {
    for (var i = 0; i < 20; i++) {
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await t.pump();
    }
  }

  Future<Listenstand> stand(WidgetTester t) async {
    // the map asset is loaded once on the real clock and shared (a load
    // started inside a test's fake clock would never finish)
    await t.runAsync(WeltKartenDaten.laden);
    await t.runAsync(() async {
      await testUmgebung(tmp);
      await Runden.laden();
      await Ablage.uebernehmen([
        listeLesen(jsonEncode({
          'title': 'Geographie: Test',
          'words': [
            for (var i = 0; i < 4; i++)
              {
                'word': 'f$i?',
                'definition': 'a$i',
                'dokument': 'g/x',
                'schluessel': 'k$i',
              }
          ],
        }), klasse: 'k')
      ]);
    });
    final l = (await t.runAsync(Ablage.listen))!.single;
    return (await t.runAsync(() => Listenstand.laden(l)))!;
  }

  testWidgets('a round with 75 % right earns a puzzle piece and a game',
      (t) async {
    hoch(t);
    final s = await stand(t);
    await t.pumpWidget(MaterialApp(
        home: ErgebnisSeite(
            richtig: s.karten.take(3).toList(),
            zumUeben: s.karten.skip(3).toList(),
            stand: s,
            geprueft: true,
            nochmal: () => const SizedBox(),
            naechsteRunde: () => const SizedBox())));
    await warten(t);
    expect(find.text('🧩 Runde geschafft!'), findsOneWidget);
    expect(find.textContaining('Neues Puzzleteil für London: 1 von 6'),
        findsOneWidget);
    expect(find.byType(PuzzleBild), findsOneWidget);
    expect(find.text('Heute: 1 von 3 Runden'), findsOneWidget);
    expect(find.textContaining('Stadt-Erkundung'), findsOneWidget);
    expect(find.text('Nächste Runde'), findsOneWidget);
    expect(Runden.heute(), 1);
    expect(await t.runAsync(() => Runden.puzzleStand(0)), 1);
  });

  testWidgets('one card at a time earns nothing in a long list, nor twice the game',
      (t) async {
    hoch(t);
    await t.runAsync(WeltKartenDaten.laden);
    await t.runAsync(() async {
      await testUmgebung(tmp);
      await Runden.laden();
      await Ablage.uebernehmen([
        listeLesen(
            jsonEncode({
              'title': 'Geographie: Lang',
              'words': [
                for (var i = 0; i < 10; i++)
                  {
                    'word': 'f$i?',
                    'definition': 'a$i',
                    'dokument': 'g/y',
                    'schluessel': 'k$i'
                  }
              ],
            }),
            klasse: 'k')
      ]);
    });
    final l = (await t.runAsync(Ablage.listen))!.single;
    final s = (await t.runAsync(() => Listenstand.laden(l)))!;
    await t.pumpWidget(MaterialApp(
        home: ErgebnisSeite(
            richtig: s.karten.take(1).toList(),
            zumUeben: const [],
            stand: s,
            geprueft: true,
            nochmal: () => const SizedBox())));
    await warten(t);
    expect(find.text('🧩 Runde geschafft!'), findsNothing);
    expect(Runden.heute(), 0);
    expect(await t.runAsync(() => Runden.puzzleStand(0)), 0);
  });

  testWidgets('the result page tells the pages below when the numbers are done',
      (t) async {
    hoch(t);
    final s = await stand(t);
    final vorher = Runden.geaendert.value;
    await t.pumpWidget(MaterialApp(
        home: ErgebnisSeite(
            richtig: s.karten,
            zumUeben: const [],
            stand: s,
            geprueft: true,
            nochmal: () => const SizedBox())));
    await warten(t);
    expect(Runden.geaendert.value, greaterThan(vorher));
    // by then the round is counted
    expect(Runden.heute(), 1);
  });

  testWidgets('the game button is gone after the game', (t) async {
    hoch(t);
    final s = await stand(t);
    await t.pumpWidget(MaterialApp(
        home: ErgebnisSeite(
            richtig: s.karten,
            zumUeben: const [],
            stand: s,
            geprueft: true,
            nochmal: () => const SizedBox())));
    await warten(t);
    await t.tap(find.textContaining('Stadt-Erkundung'));
    await warten(t); // (a map question may wait for its asset: no settle)
    expect(find.byType(ErkundungSeite), findsOneWidget);
    // leave the game: back on the result page, no second game
    final navi = t.state<NavigatorState>(find.byType(Navigator));
    navi.pop();
    await warten(t);
    expect(find.textContaining('Stadt-Erkundung'), findsNothing);
  });

  testWidgets('under 75 %: no piece, no game, but a friendly word', (t) async {
    hoch(t);
    final s = await stand(t);
    await t.pumpWidget(MaterialApp(
        home: ErgebnisSeite(
            richtig: s.karten.take(2).toList(),
            zumUeben: s.karten.skip(2).toList(),
            stand: s,
            geprueft: true,
            nochmal: () => const SizedBox())));
    await warten(t);
    expect(find.text('🧩 Runde geschafft!'), findsNothing);
    expect(find.textContaining('mindestens 75 % richtig'), findsOneWidget);
    expect(Runden.heute(), 0);
  });

  testWidgets('the game can be switched off, and is off in the plain look',
      (t) async {
    hoch(t);
    final s = await stand(t);
    Darstellung.stil = Stil.sachlich;
    await t.pumpWidget(MaterialApp(
        home: ErgebnisSeite(
            richtig: s.karten,
            zumUeben: const [],
            stand: s,
            geprueft: true,
            nochmal: () => const SizedBox())));
    await warten(t);
    expect(find.text('🧩 Runde geschafft!'), findsOneWidget);
    expect(find.textContaining('Stadt-Erkundung'), findsNothing);
  });

  testWidgets('a round of repeat cards (no list) earns nothing', (t) async {
    hoch(t);
    final s = await stand(t);
    await t.pumpWidget(MaterialApp(
        home: ErgebnisSeite(
            richtig: s.karten,
            zumUeben: const [],
            stand: null,
            geprueft: true,
            nochmal: () => const SizedBox())));
    await warten(t);
    expect(find.text('🧩 Runde geschafft!'), findsNothing);
    expect(Runden.heute(), 0);
  });

  /// A page with a button "Spiel" that opens the game with [seed].
  Widget spielStart(int seed) => MaterialApp(
      home: Builder(
          builder: (context) => Scaffold(
              body: TextButton(
                  onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                          builder: (_) => ErkundungSeite(zufall: Random(seed)))),
                  child: const Text('Spiel')))));

  /// Answers the questions of [fragen] one after the other (flag and
  /// landmark right, map wrong); returns how many were right.
  Future<int> beantworten(WidgetTester t, List<Frage> fragen) async {
    var richtig = 0;
    for (final f in fragen) {
      final ziel = f.stadt;
      switch (f.art) {
        case FrageArt.flagge:
          expect(find.text('Welche Flagge gehört zu ${ziel.name}?'),
              findsOneWidget);
          await t.tap(find.text(ziel.flagge));
          richtig++;
        case FrageArt.wahrzeichen:
          expect(find.text('Was kannst du in ${ziel.name} sehen?'),
              findsOneWidget);
          await t.tap(find.text(ziel.wahrzeichen));
          richtig++;
        case FrageArt.karte:
          expect(find.text('Tippe auf die Karte: Wo liegt ${ziel.name}?'),
              findsOneWidget);
          // far away from the city: wrong (the map corner is the Pacific)
          await t.tapAt(
              t.getTopLeft(find.byType(WeltKarte)) + const Offset(20, 20));
      }
      await t.pump();
      // right or wrong: the answer names the country
      expect(find.textContaining(ziel.land), findsWidgets);
      await t.tap(find.text('Weiter'));
      await warten(t);
    }
    return richtig;
  }

  testWidgets('game: any cities, three questions, the answer names the '
      'country, then one more round or stop', (t) async {
    hoch(t);
    await t.runAsync(WeltKartenDaten.laden); // the asset loads outside the clock
    // the same questions as the game page asks with this seed
    final erwartet = Erkundung(zufall: Random(7));
    final fragen = [for (var i = 0; i < 2 * fragenProRunde; i++) erwartet.frage()];
    await t.pumpWidget(spielStart(7));
    await t.tap(find.text('Spiel'));
    await warten(t); // the map arrives from the real clock

    final eins = await beantworten(t, fragen.take(fragenProRunde).toList());
    // end of the first round: the summary, more or stop
    expect(find.text('$eins von 3 richtig'), findsOneWidget);
    expect(find.text('Noch eine Runde'), findsOneWidget);
    expect(find.text('Fertig'), findsOneWidget);

    await t.tap(find.text('Noch eine Runde'));
    await warten(t);
    final zwei = await beantworten(t, fragen.skip(fragenProRunde).toList());
    // after the second round: stop, no third
    expect(find.text('${eins + zwei} von 6 richtig'), findsOneWidget);
    expect(find.text('Noch eine Runde'), findsNothing);
    await t.tap(find.text('Fertig'));
    await t.pumpAndSettle();
    expect(find.byType(ErkundungSeite), findsNothing);
  });

  testWidgets('"Fertig" after the first round ends the game', (t) async {
    hoch(t);
    await t.runAsync(WeltKartenDaten.laden);
    final erwartet = Erkundung(zufall: Random(2));
    final fragen = [for (var i = 0; i < fragenProRunde; i++) erwartet.frage()];
    await t.pumpWidget(spielStart(2));
    await t.tap(find.text('Spiel'));
    await warten(t);
    await beantworten(t, fragen);
    await t.tap(find.text('Fertig'));
    await t.pumpAndSettle();
    expect(find.byType(ErkundungSeite), findsNothing);
  });

  testWidgets('"Beenden" stops the game in the middle of a question',
      (t) async {
    hoch(t);
    await t.runAsync(WeltKartenDaten.laden);
    await t.pumpWidget(spielStart(5));
    await t.tap(find.text('Spiel'));
    await warten(t);
    await t.pump(const Duration(seconds: 1)); // the page has slid in
    expect(find.byType(ErkundungSeite), findsOneWidget);
    expect(find.text('Beenden'), findsOneWidget);
    await t.tap(find.text('Beenden'));
    await t.pumpAndSettle();
    expect(find.byType(ErkundungSeite), findsNothing);
    expect(find.text('Spiel'), findsOneWidget);
  });

  testWidgets('a city of Europe is asked on the map of Europe, a close tap '
      'is right, a far one wrong', (t) async {
    hoch(t);
    await t.runAsync(WeltKartenDaten.laden);
    // a seed whose first question is a map question about a city in Europe
    int? seed;
    Frage? frage;
    for (var s = 0; s < 400 && seed == null; s++) {
      final f = Erkundung(zufall: Random(s)).frage();
      if (f.art == FrageArt.karte && ausschnittFuer(f.stadt) == KartenAusschnitt.europa) {
        seed = s;
        frage = f;
      }
    }
    expect(seed, isNotNull);
    final ziel = frage!.stadt;
    const e = KartenAusschnitt.europa;

    Future<void> tippen(double breite, double laenge) async {
      await t.pumpWidget(spielStart(seed!));
      await t.tap(find.text('Spiel'));
      await warten(t);
      await t.pump(const Duration(seconds: 1));
      expect(find.text('Karte von Europa'), findsOneWidget);
      final ecke = t.getTopLeft(find.byType(WeltKarte));
      final groesse = t.getSize(find.byType(WeltKarte));
      final (x, y) = e.punkt(breite, laenge, groesse.width, groesse.height);
      await t.tapAt(ecke + Offset(x, y));
      await t.pump();
    }

    await tippen(ziel.breite, ziel.laenge);
    expect(find.text('Richtig! 😊\n${ziel.name} liegt in ${ziel.land} (grün markiert).'),
        findsOneWidget);

    // 600 km north of the city: wrong on the map of Europe
    await t.pumpWidget(const SizedBox());
    await tippen(ziel.breite + 5.4, ziel.laenge);
    expect(find.textContaining('Nicht ganz.'), findsOneWidget);
  });

  testWidgets('the world map asset has land', (t) async {
    final land = (await t.runAsync(WeltKartenDaten.laden))!;
    expect(land.length, greaterThan(50));
    expect(land.every((r) => r.length >= 6 && r.length.isEven), isTrue);
  });

  testWidgets('the puzzle picture draws for every state', (t) async {
    final rom = staedte.firstWhere((s) => s.name == 'Rom');
    await t.runAsync(WeltKartenDaten.laden);
    for (var teile = 0; teile <= 6; teile++) {
      await t.pumpWidget(MaterialApp(
          home: Scaffold(body: PuzzleBild(stadt: rom, teile: teile))));
      expect(find.byType(PuzzleBild), findsOneWidget);
    }
    expect(puzzleReihenfolge('Rom'), puzzleReihenfolge('Rom'));
    expect(puzzleReihenfolge('Rom').toSet().length, 6);
  });
}
