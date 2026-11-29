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
import 'package:heftpilot/utilities/runden.dart';
import 'package:heftpilot/utilities/statistik.dart';
import 'package:heftpilot/widgets/heute_dran.dart';
import 'package:heftpilot/widgets/listen_seite.dart';

import 'hilfen.dart';

void main() {
  late Directory tmp;
  setUp(() {
    tmp = Directory.systemTemp.createTempSync('heftpilot_heute');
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

  testWidgets('the box shows the lines and opens one', (t) async {
    await t.runAsync(() => testUmgebung(tmp));
    var geoeffnet = '';
    await t.pumpWidget(MaterialApp(
        home: Scaffold(
            body: HeuteDran(
      vorschlaege: const [
        Vorschlag(VorschlagArt.anlass, 'Schulaufgabe morgen – 40 % sicher'),
        Vorschlag(VorschlagArt.faellig, '8 fällige Karten in Liste'),
      ],
      onOeffnen: (v) => geoeffnet = v.text,
    ))));
    expect(find.text('Heute dran'), findsOneWidget);
    expect(find.text('8 fällige Karten in Liste'), findsOneWidget);
    await t.tap(find.text('Schulaufgabe morgen – 40 % sicher'));
    expect(geoeffnet, 'Schulaufgabe morgen – 40 % sicher');
  });

  testWidgets('the box can be folded to one line, and the choice is kept',
      (t) async {
    await t.runAsync(() => testUmgebung(tmp));
    Widget box() => MaterialApp(
        home: Scaffold(
            body: HeuteDran(
      vorschlaege: const [
        Vorschlag(VorschlagArt.anlass, 'Schulaufgabe morgen – 40 % sicher'),
        Vorschlag(VorschlagArt.faellig, '8 fällige Karten in Liste'),
      ],
      onOeffnen: (_) {},
    )));
    await t.pumpWidget(box());
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await t.pump();
    expect(find.text('8 fällige Karten in Liste'), findsOneWidget);

    // fold: one line with the number, the lines are gone
    await t.tap(find.text('Heute dran'));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await t.pump();
    expect(find.text('Heute dran · 2 Vorschläge'), findsOneWidget);
    expect(find.text('8 fällige Karten in Liste'), findsNothing);

    // the next start (a new page): still folded
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(box());
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await t.pump();
    expect(find.text('Heute dran · 2 Vorschläge'), findsOneWidget);

    // open again with the arrow
    await t.tap(find.byIcon(Icons.expand_more));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await t.pump();
    expect(find.text('8 fällige Karten in Liste'), findsOneWidget);
  });

  testWidgets('folded and nothing to do: says so in the line', (t) async {
    await t.runAsync(() => testUmgebung(tmp,
        einstellungen: {'heute_dran_zu': true}));
    await t.pumpWidget(MaterialApp(
        home: Scaffold(
            body: HeuteDran(vorschlaege: const [], onOeffnen: (_) {}))));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await t.pump();
    expect(find.text('Heute dran · alles erledigt'), findsOneWidget);
  });

  testWidgets('nothing to do: "Alles erledigt" with the daily goal', (t) async {
    await t.runAsync(() => testUmgebung(tmp));
    await t.runAsync(Runden.laden);
    await t.pumpWidget(MaterialApp(
        home: Scaffold(
            body: HeuteDran(vorschlaege: const [], onOeffnen: (_) {}))));
    expect(
        find.text('Alles erledigt für heute. Tagesziel: 0 von 3 Runden.'),
        findsOneWidget);
  });

  testWidgets('start page: the occasion of tomorrow leads the box', (t) async {
    hoch(t);
    final morgen = DateTime.now().add(const Duration(days: 1));
    await t.runAsync(() async {
      await testUmgebung(tmp);
      await Ablage.uebernehmen([
        listeLesen(
            jsonEncode({
              'title': 'Geographie: Die Erde',
              'art': 'eintrag',
              'ort': {'heft': 1, 'thema': 't1', 'reihenfolge': 1},
              'words': [
                for (final w in ['a', 'b', 'c'])
                  {
                    'word': '$w?',
                    'definition': w,
                    'dokument': 'g/e',
                    'schluessel': w,
                  }
              ],
            }),
            klasse: 'k'),
      ],
          paket: 'geo',
          gliederung: const PaketGliederung('Geographie', [
            Heft('geo', 1, 'Heft', 'datum')
          ], [
            Thema('geo', 't1', 1, '1', 'Die Erde', '1 Die Erde'),
          ]));
      await Ablage.hervorhebungenErsetzen([
        Hervorhebung('h', 'Schulaufgabe Geographie', tagText(morgen), const ['t1'],
            const [])
      ]);
    });
    await t.pumpWidget(const HeftpilotApp());
    await warten(t);
    expect(find.text('Heute dran'), findsOneWidget);
    expect(find.text('Schulaufgabe Geographie morgen – 0 % sicher'),
        findsOneWidget);
    // never practised: the list is offered as new as well
    expect(find.text('Neu: Geographie: Die Erde'), findsOneWidget);

    await t.tap(find.text('Neu: Geographie: Die Erde'));
    await warten(t);
    expect(find.byType(ListenSeite), findsOneWidget);
    // opened: no longer "Neu"
    expect(await t.runAsync(Ablage.neuSchluessel), isEmpty);
  });

  testWidgets('plain look: rows without a card', (t) async {
    hoch(t);
    Darstellung.stil = Stil.sachlich;
    await t.runAsync(() => testUmgebung(tmp));
    await t.pumpWidget(MaterialApp(
        home: Scaffold(
            body: HeuteDran(vorschlaege: const [
      Vorschlag(VorschlagArt.neu, 'Neu: Liste')
    ], onOeffnen: (_) {}))));
    expect(find.byType(Card), findsNothing);
    expect(find.text('Neu: Liste'), findsOneWidget);
  });
}
