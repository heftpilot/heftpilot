import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/utilities/inhalte.dart';
import 'package:heftpilot/utilities/reise.dart';
import 'package:heftpilot/utilities/statistik_laden.dart';
import 'package:heftpilot/widgets/eltern_page.dart';

import 'hilfen.dart';

void main() {
  late Directory tmp;
  setUp(() => tmp = Directory.systemTemp.createTempSync('heftpilot_aufbau'));
  tearDown(() async {
    Inhalte.zugangFuerTests = null;
    elternStatistikLader = StatistikDaten.laden;
    await testEnde(tmp);
  });

  Future<void> oeffnen(WidgetTester t, {required bool mitKlasse}) async {
    t.view.physicalSize = const Size(800, 6000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.runAsync(
        () => testUmgebung(tmp, einstellungen: {'elternPin': '1234'}));
    Inhalte.zugangFuerTests = () => mitKlasse
        ? const ServerZugang('https://example.org/heftpilot/5c/', 'u', 'p')
        : null;
    elternStatistikLader = () async =>
        StatistikDaten(DateTime(2026, 10, 14), [], [], [], [], {}, []);
    await t.pumpWidget(const MaterialApp(home: ElternPage()));
    await t.pump();
    await t.enterText(find.byType(TextField), '1234');
    for (var i = 0; i < 5; i++) {
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await t.pump();
    }
  }

  double hoehe(WidgetTester t, String text) =>
      t.getTopLeft(find.text(text).first).dy;

  Future<void> oeffneUnterseite(WidgetTester t, String titel) async {
    await t.tap(find.text(titel));
    await t.pumpAndSettle();
  }

  testWidgets('with a class: a short main page, one line each for progress, '
      'rewards, practising, contents, help', (t) async {
    await oeffnen(t, mitKlasse: true);
    final reihe = [
      'Fortschritt',
      'Belohnungen',
      'Üben',
      'Inhalte und Fächer',
      'Hilfe und Sicherheit',
    ];
    for (var i = 1; i < reihe.length; i++) {
      expect(hoehe(t, reihe[i]), greaterThan(hoehe(t, reihe[i - 1])),
          reason: '${reihe[i]} below ${reihe[i - 1]}');
    }
    // what lies below is not on the main page
    expect(find.text('Tagesziel'), findsNothing);
    expect(find.text('PIN ändern'), findsNothing);
    // the line says this week and the cards; the page below has the rest
    expect(find.textContaining('Diese Woche: 0 Übungstage'), findsOneWidget);
    expect(find.textContaining('0 von 0 Karten sicher'), findsOneWidget);
    await oeffneUnterseite(t, 'Fortschritt');
    expect(find.text('Was wurde geübt'), findsOneWidget);
    expect(find.textContaining('Runden insgesamt'), findsOneWidget);
  });

  testWidgets('practising and contents open their own pages', (t) async {
    await oeffnen(t, mitKlasse: true);
    await oeffneUnterseite(t, 'Üben');
    expect(find.text('Tagesziel'), findsOneWidget);
    expect(find.text('Lernhilfe'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    await oeffneUnterseite(t, 'Inhalte und Fächer');
    expect(find.text('Mit QR-Code verbinden'), findsOneWidget);
    expect(find.text('Fächer'), findsOneWidget);
  });

  testWidgets('without a class: set it up first, the statistics after',
      (t) async {
    await oeffnen(t, mitKlasse: false);
    expect(hoehe(t, 'Klasse und Inhalte'), lessThan(hoehe(t, 'Fortschritt')));
    expect(hoehe(t, 'Fortschritt'), lessThan(hoehe(t, 'Belohnungen')));
    expect(hoehe(t, 'Hilfe und Sicherheit'), greaterThan(hoehe(t, 'Üben')));
  });

  testWidgets('a reward for learning time: chosen, numbers, then its progress',
      (t) async {
    await oeffnen(t, mitKlasse: false);
    await oeffneUnterseite(t, 'Belohnungen');
    await t.tap(find.text('Belohnung hinzufügen'));
    await t.pumpAndSettle();
    await t.tap(find.text('Lernzeit je Woche'));
    await t.pumpAndSettle();
    expect(find.text('Wie viele Wochen hintereinander?'), findsOneWidget);
    expect(find.text('Gezählt wird ab heute.'), findsOneWidget);
    final felder = find.descendant(
        of: find.byType(AlertDialog), matching: find.byType(TextField));
    await t.enterText(felder.at(0), '30');
    await t.enterText(felder.at(1), '2');
    await t.enterText(felder.at(2), 'Kino');
    await t.tap(find.text('Speichern'));
    for (var i = 0; i < 10; i++) {
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await t.pump();
    }
    final b = Reise.belohnungen.single;
    expect((b.art, b.wert, b.wochen, b.text), ('lernzeit', 30, 2, 'Kino'));
    expect(b.seit, isNotNull);
    expect(find.text('2 Wochen hintereinander je 30 Minuten'), findsOneWidget);
    expect(find.text('Woche 1 von 2: noch 30 Minuten diese Woche'),
        findsOneWidget);
  });
}
