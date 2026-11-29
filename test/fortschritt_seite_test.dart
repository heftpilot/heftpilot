import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/daten/gliederung.dart';
import 'package:heftpilot/daten/listendatei.dart';
import 'package:heftpilot/utilities/lernhilfe.dart';
import 'package:heftpilot/utilities/runden.dart';
import 'package:heftpilot/utilities/statistik.dart';
import 'package:heftpilot/utilities/wortkasten.dart';
import 'package:heftpilot/widgets/fortschritt_seite.dart';
import 'package:heftpilot/widgets/stufen_balken.dart';

import 'hilfen.dart';

void main() {
  late Directory tmp;
  setUp(() => tmp = Directory.systemTemp.createTempSync('heftpilot_fort'));
  tearDown(() => testEnde(tmp));

  Future<void> warten(WidgetTester t) async {
    for (var i = 0; i < 30; i++) {
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await t.pump();
    }
  }

  testWidgets('week, subjects with bars, difficult cards, note for parents',
      (t) async {
    t.view.physicalSize = const Size(800, 3000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.runAsync(() async {
      await testUmgebung(tmp);
      await Runden.laden();
      Lernhilfe.aktiv = true;
      await Ablage.uebernehmen([
        listeLesen(
            '{"title":"Englisch: A","art":"eintrag","ort":{"heft":1,'
            '"thema":"t1","reihenfolge":1},"words":['
            '{"word":"a?","definition":"A","dokument":"e/a","schluessel":"a"},'
            '{"word":"b?","definition":"B","dokument":"e/a","schluessel":"b"},'
            '{"word":"c?","definition":"C","dokument":"e/a","schluessel":"c"}]}',
            klasse: 'k')
      ],
          paket: 'englisch',
          gliederung: const PaketGliederung('Englisch', [
            Heft('englisch', 1, 'Heft', 'datum')
          ], [
            Thema('englisch', 't1', 1, '1', 'A', '1 A'),
          ]));
      final karten = await Ablage.karten((await Ablage.listen()).single.nr);
      for (var i = 0; i < 3; i++) {
        await Wortkasten.antwort(karten[0], false);
      }
      await Wortkasten.antwort(karten[1], true);
      await Ablage.zeitAddieren(tagText(DateTime.now()), 130);
      await Runden.rundeZaehlen();
    });
    await t.pumpWidget(const MaterialApp(home: FortschrittSeite()));
    await warten(t);

    expect(find.text('Mein Fortschritt'), findsOneWidget);
    expect(find.text('Diese Woche'), findsOneWidget);
    expect(find.text('3'), findsWidgets); // minutes: 130 s = 3
    expect(find.text('Englisch'), findsOneWidget);
    expect(find.byType(StufenBalken), findsOneWidget);
    expect(find.text('1 gekonnt'), findsOneWidget);
    expect(find.text('1 geübt'), findsOneWidget);
    expect(find.text('1 noch nie'), findsOneWidget);
    expect(find.text('1 schwierige Karte'), findsOneWidget);
    expect(find.text('Üben'), findsOneWidget);
    expect(find.text('Das sehen deine Eltern.'), findsOneWidget);
  });

  testWidgets('without cards: only the week and a hint', (t) async {
    await t.runAsync(() async {
      await testUmgebung(tmp);
      await Runden.laden();
    });
    await t.pumpWidget(const MaterialApp(home: FortschrittSeite()));
    await warten(t);
    expect(find.text('Noch keine Listen.'), findsOneWidget);
    expect(find.text('Üben'), findsNothing);
  });

  testWidgets('the bar draws the steps in proportion', (t) async {
    await t.pumpWidget(const MaterialApp(
        home: Scaffold(body: StufenBalken(bilanz: Bilanz(10, 5, 2, 1, 2, 0, 0)))));
    expect(find.text('5 sicher'), findsOneWidget);
    expect(find.text('2 noch nie'), findsOneWidget);
    await t.pumpWidget(const MaterialApp(
        home: Scaffold(body: StufenBalken(bilanz: Bilanz.leer))));
    expect(find.text('Keine Karten'), findsOneWidget);
  });
}
