import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/daten/gliederung.dart';
import 'package:heftpilot/daten/listendatei.dart';
import 'package:heftpilot/utilities/lernhilfe.dart';
import 'package:heftpilot/utilities/runden.dart';
import 'package:heftpilot/utilities/uebungsuhr.dart';
import 'package:heftpilot/utilities/wortkasten.dart';
import 'package:heftpilot/widgets/fortschritt_seite.dart';
import 'package:heftpilot/widgets/statistik_page.dart';
import 'package:heftpilot/widgets/zeit_ansicht.dart';

import 'hilfen.dart';

void main() {
  late Directory tmp;
  setUp(() => tmp = Directory.systemTemp.createTempSync('heftpilot_stat_p'));
  tearDown(() => testEnde(tmp));

  Future<void> warten(WidgetTester t) async {
    for (var i = 0; i < 30; i++) {
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await t.pump();
    }
  }

  void hoch(WidgetTester t) {
    t.view.physicalSize = const Size(800, 4000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
  }

  Future<void> vorbereiten(WidgetTester t) => t.runAsync(() async {
        await testUmgebung(tmp);
        await Runden.laden();
        await StatistikSeit.laden(jetzt: DateTime(2026, 10, 16));
        Lernhilfe.aktiv = true;
        await Ablage.uebernehmen([
          listeLesen(
              '{"title":"Englisch → Deutsch: Unit 1","art":"vokabeln","ort":'
              '{"heft":1,"thema":"t1","reihenfolge":1},"words":['
              '{"word":"dog","definition":"Hund","dokument":"e/a","schluessel":"a","richtung":"hin"},'
              '{"word":"cat","definition":"Katze","dokument":"e/a","schluessel":"b","richtung":"hin"},'
              '{"word":"cow","definition":"Kuh","dokument":"e/a","schluessel":"c","richtung":"hin"}]}',
              klasse: 'k'),
        ],
            paket: 'englisch',
            gliederung: const PaketGliederung('Englisch', [
              Heft('englisch', 1, 'Vokabelheft', 'seite'),
              Heft('englisch', 2, 'Schulheft', 'datum'),
            ], [
              Thema('englisch', 't1', 1, '1', 'Unit 1', '1 Unit 1'),
            ]));
        final karten = await Ablage.karten((await Ablage.listen()).single.nr);
        for (var i = 0; i < 4; i++) {
          await Wortkasten.antwort(karten[0], false, jetzt: DateTime(2026, 10, 14));
        }
        await Wortkasten.antwort(karten[1], true, jetzt: DateTime(2026, 10, 15));
        await Ablage.zeitAddieren('2026-10-14', 600);
        await Runden.rundeZaehlen(jetzt: DateTime(2026, 10, 14));
      });

  testWidgets('weeks, outline down to the list, difficult cards, local note',
      (t) async {
    hoch(t);
    await vorbereiten(t);
    await t.pumpWidget(const MaterialApp(home: StatistikPage()));
    await warten(t);

    expect(find.text('Was wurde geübt'), findsOneWidget);
    expect(find.textContaining('Nur auf diesem Gerät, nichts geht an den Server'),
        findsOneWidget);
    expect(find.textContaining('seit 16.10.'), findsOneWidget);
    expect(find.text('Wochen'), findsOneWidget);
    expect(find.text('Diese Woche'), findsOneWidget);

    // the outline opens level by level
    expect(find.text('Englisch'), findsOneWidget);
    expect(find.text('Vokabelheft'), findsNothing);
    await t.tap(find.text('Englisch'));
    await t.pumpAndSettle();
    expect(find.text('Vokabelheft'), findsOneWidget);
    expect(find.text('Schwierigste Karten'), findsOneWidget);
    expect(find.text('dog'), findsOneWidget);
    expect(find.text('4× geübt · 4× falsch · zuletzt 14.10.'), findsOneWidget);
    await t.tap(find.text('Vokabelheft'));
    await t.pumpAndSettle();
    await t.tap(find.text('1 Unit 1'));
    await t.pumpAndSettle();
    expect(find.text('Englisch → Deutsch: Unit 1'), findsOneWidget);
  });

  testWidgets('weeks: a row opens the week with its days, a day its details',
      (t) async {
    hoch(t);
    // the Wednesday of last week, whatever today is
    final heute = DateTime.now();
    final mittwoch =
        DateTime(heute.year, heute.month, heute.day - (heute.weekday - 1) - 5);
    final name = 'Mittwoch, ${mittwoch.day}.${mittwoch.month}.';
    await t.runAsync(() async {
      await testUmgebung(tmp);
      await Runden.laden();
      await Ablage.zeitAddieren(tagText(mittwoch), 600);
      await Runden.rundeZaehlen(jetzt: mittwoch);
    });
    await t.pumpWidget(const MaterialApp(home: StatistikPage()));
    await warten(t);
    // last week (minutes from before the split by kind)
    await t.tap(find.text('Letzte Woche'));
    await t.pumpAndSettle();
    expect(find.byType(WochenSeite), findsOneWidget);
    expect(find.text(name), findsOneWidget);
    expect(find.text('Lernen 10 min · Spiel 0 min · 1 Runde'), findsOneWidget);
    expect(find.text('nicht genutzt'), findsNWidgets(6));
    await t.tap(find.text(name));
    await t.pumpAndSettle();
    expect(find.byType(TagSeite), findsOneWidget);
    expect(find.text('Übungen (ohne Aufteilung)'), findsOneWidget);
    expect(find.text('1 Runde'), findsOneWidget);
    // this week: its bars open the days too
    t.state<NavigatorState>(find.byType(Navigator)).popUntil((r) => r.isFirst);
    await t.pumpAndSettle();
    await t.tap(find.text('Diese Woche'));
    await t.pumpAndSettle();
    expect(find.byType(WochenSeite), findsOneWidget);
    expect(find.byType(TagesBalken), findsOneWidget);
  });

  testWidgets('child and parents see the same numbers', (t) async {
    hoch(t);
    await vorbereiten(t);
    await t.pumpWidget(const MaterialApp(home: FortschrittSeite()));
    await warten(t);
    final kind = [
      for (final w in t.widgetList<Text>(find.byType(Text)))
        if ((w.data ?? '').contains(RegExp(r'^\d+ (sicher|gekonnt|geübt|noch nie)$')))
          w.data
    ];
    await t.pumpWidget(const MaterialApp(home: StatistikPage()));
    await warten(t);
    final eltern = [
      for (final w in t.widgetList<Text>(find.byType(Text)))
        if ((w.data ?? '').contains(RegExp(r'^\d+ (sicher|gekonnt|geübt|noch nie)$')))
          w.data
    ];
    expect(kind, isNotEmpty);
    // the parents' page shows the totals as well as the subject: same values
    expect(eltern.toSet().containsAll(kind.toSet()), isTrue);
  });

  testWidgets('deleting asks first, removes counts, keeps the progress',
      (t) async {
    hoch(t);
    await vorbereiten(t);
    await t.runAsync(() => Ablage.sternHinzu('s'));
    await t.pumpWidget(const MaterialApp(home: StatistikPage()));
    await warten(t);

    await t.ensureVisible(find.text('Statistik löschen'));
    await t.tap(find.text('Statistik löschen'));
    await t.pumpAndSettle();
    expect(find.text('Statistik löschen?'), findsOneWidget);
    // "Abbrechen": nothing happens
    await t.tap(find.text('Abbrechen'));
    await t.pumpAndSettle();
    expect((await t.runAsync(Ablage.zaehler))!.length, 2);

    await t.tap(find.text('Statistik löschen'));
    await t.pumpAndSettle();
    await t.tap(find.text('Löschen'));
    await warten(t);
    expect(await t.runAsync(Ablage.zaehler), isEmpty);
    expect(await t.runAsync(Ablage.uebungstage), isEmpty);
    // what the child has achieved stays: rounds (streak, daily goal) too
    expect(Runden.rundenGesamt, 1);
    expect((await t.runAsync(Ablage.lernstaende))!.length, 2);
    expect(await t.runAsync(Ablage.sterne), {'s'});
    expect(find.text('Statistik gelöscht'), findsOneWidget);
  });

  test('short dates', () {
    expect(kurzDatum('2026-10-14'), '14.10.');
    expect(kurzDatum(null), '–');
  });
}
