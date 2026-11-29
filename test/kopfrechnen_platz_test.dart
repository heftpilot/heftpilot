import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/daten/gliederung.dart';
import 'package:heftpilot/daten/listendatei.dart';
import 'package:heftpilot/main.dart';
import 'package:heftpilot/utilities/darstellung.dart';
import 'package:heftpilot/utilities/inhalte.dart';
import 'package:heftpilot/widgets/rechnen_page.dart';

import 'hilfen.dart';

String _datei(String titel, String dok) => jsonEncode({
      'title': titel,
      'art': 'eintrag',
      'ort': {'heft': 1, 'thema': 't', 'reihenfolge': 1},
      'words': [
        for (final w in ['a', 'b', 'c'])
          {'word': '$w?', 'definition': w, 'dokument': dok, 'schluessel': w}
      ],
    });

void main() {
  late Directory tmp;
  setUp(() {
    tmp = Directory.systemTemp.createTempSync('heftpilot_rechnen');
    Inhalte.zugangFuerTests = () => null;
  });
  tearDown(() async {
    Inhalte.zugangFuerTests = null;
    Darstellung.stil = Stil.verspielt;
    await testEnde(tmp);
  });

  void hoch(WidgetTester t) {
    t.view.physicalSize = const Size(800, 4000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
  }

  Future<void> warten(WidgetTester t) async {
    for (var i = 0; i < 30; i++) {
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await t.pump();
    }
  }

  Future<void> faecher(WidgetTester t, {required bool mathe}) =>
      t.runAsync(() async {
        await testUmgebung(tmp);
        await Ablage.uebernehmen([
          listeLesen(_datei('Englisch: A', 'e/a'), klasse: 'k'),
        ],
            paket: 'englisch',
            gliederung: const PaketGliederung('Englisch', [
              Heft('englisch', 1, 'Heft', 'datum')
            ], [
              Thema('englisch', 't', 1, '1', 'A', '1 A'),
            ]));
        if (mathe) {
          await Ablage.uebernehmen([
            listeLesen(_datei('Mathe: Brüche', 'm/b'), klasse: 'k'),
          ],
              paket: 'mathe',
              gliederung: const PaketGliederung('Mathe', [
                Heft('mathe', 1, 'Heft', 'datum')
              ], [
                Thema('mathe', 't', 1, '1', 'B', '1 B'),
              ]));
        }
      });

  testWidgets('not pinned: the arithmetic is a row in the maths subject',
      (t) async {
    hoch(t);
    await faecher(t, mathe: true);
    await t.pumpWidget(const HeftpilotApp());
    await warten(t);
    // no favourites: no section, no tile at the top
    expect(find.text('Favoriten'), findsNothing);
    // maths holds the newest list, so it is open at the first start
    expect(find.text('Kopfrechnen'), findsOneWidget);
    expect(find.text('Mathematik: Brüche'), findsOneWidget); // the list too
    // the subject is called "Mathematik" in the app
    expect(find.text('Mathe'), findsNothing);
    // folding the subject hides the row
    await t.tap(find.text('Mathematik'));
    await warten(t);
    expect(find.text('Kopfrechnen'), findsNothing);
    await t.tap(find.text('Mathematik'));
    await warten(t);
    expect(find.text('Kopfrechnen'), findsOneWidget);
    // it opens the arithmetic
    await t.tap(find.text('Kopfrechnen'));
    await warten(t);
    expect(find.byType(RechnenPage), findsOneWidget);
  });

  testWidgets('pinned with the star: it moves up and leaves the subject',
      (t) async {
    hoch(t);
    await faecher(t, mathe: true);
    await t.pumpWidget(const HeftpilotApp());
    await warten(t);
    // the star of the row (the only star next to "Kopfrechnen")
    await t.tap(find.descendant(
        of: find.ancestor(
            of: find.text('Kopfrechnen'), matching: find.byType(InkWell)).first,
        matching: find.byIcon(Icons.star_border)));
    await warten(t);
    expect(await t.runAsync(Ablage.favoriten), contains('app|kopfrechnen'));
    // now one tile at the top (and none in the subject)
    expect(find.text('Kopfrechnen'), findsOneWidget);
    expect(find.byIcon(Icons.star), findsOneWidget);

    // released again: back in the subject
    await t.tap(find.byIcon(Icons.star));
    await warten(t);
    expect(await t.runAsync(Ablage.favoriten), isNot(contains('app|kopfrechnen')));
    expect(find.text('Favoriten'), findsNothing);
  });

  testWidgets('no maths subject: a maths subject of its own holds it',
      (t) async {
    hoch(t);
    await faecher(t, mathe: false);
    await t.pumpWidget(const HeftpilotApp());
    await warten(t);
    expect(find.text('Mathematik'), findsOneWidget);
    await t.tap(find.text('Mathematik'));
    await warten(t);
    expect(find.text('Kopfrechnen'), findsOneWidget);
  });

  testWidgets('plain look: pinned arithmetic is a favourites row', (t) async {
    hoch(t);
    Darstellung.stil = Stil.sachlich;
    await faecher(t, mathe: true);
    await t.runAsync(() => Ablage.favoritSetzen('app|kopfrechnen', true));
    await t.pumpWidget(const HeftpilotApp());
    await warten(t);
    expect(find.text('Favoriten'), findsOneWidget);
    expect(find.text('Kopfrechnen'), findsOneWidget);
  });

  testWidgets('without any list the arithmetic is still there (empty start)',
      (t) async {
    await t.runAsync(() => testUmgebung(tmp));
    await t.pumpWidget(const HeftpilotApp());
    await warten(t);
    expect(find.text('Kopfrechnen'), findsOneWidget);
  });
}
