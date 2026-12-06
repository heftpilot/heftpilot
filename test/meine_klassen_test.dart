import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/daten/listendatei.dart';
import 'package:heftpilot/main.dart';
import 'package:heftpilot/utilities/inhalte.dart';
import 'package:heftpilot/utilities/zugaenge.dart';
import 'package:heftpilot/widgets/eltern_page.dart';

import 'hilfen.dart';

class _Speicher implements ZugaengeSpeicher {
  final Map<String, String> m = {};
  @override
  Future<String?> lesen(String s) async => m[s];
  @override
  Future<void> schreiben(String s, String w) async => m[s] = w;
  @override
  Future<void> loeschen(String s) async => m.remove(s);
}

const _a = ServerZugang('https://example.org/h/5c', 'a', 'pa');
const _b = ServerZugang('https://example.org/h/9c', 'b', 'pb');

void main() {
  late Directory tmp;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('heftpilot_klassen');
    Inhalte.zugangFuerTests = () => _a;
    Zugaenge.speicher = _Speicher();
    Zugaenge.zuruecksetzen();
  });

  tearDown(() async {
    Inhalte.zugangFuerTests = null;
    Zugaenge.zuruecksetzen();
    await testEnde(tmp);
  });

  Future<void> warten(WidgetTester t) async {
    for (var i = 0; i < 20; i++) {
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await t.pump();
    }
  }

  Future<void> start(WidgetTester t) async {
    t.view.physicalSize = const Size(400, 900);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.runAsync(() async {
      await testUmgebung(tmp);
      await Ablage.uebernehmen([
        listeLesen(jsonEncode({
          'title': 'Englisch → Deutsch',
          'words': [
            {'word': 'dog', 'definition': 'Hund'}
          ]
        }))
      ]);
    });
    await t.pumpWidget(const HeftpilotApp());
    await warten(t);
  }

  testWidgets('start page: no class field, the switch is in the parents area', (t) async {
    await t.runAsync(() async {
      await Zugaenge.hinzufuegen(_a, name: '5c', aktivSetzen: true);
      await Zugaenge.hinzufuegen(_b, name: 'Klasse 9c');
    });
    await start(t);
    expect(find.byKey(const ValueKey('klassenfeld')), findsNothing);
  });

  Future<void> elternOeffnen(WidgetTester t) async {
    t.view.physicalSize = const Size(800, 5000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.runAsync(() => testUmgebung(tmp, einstellungen: {'elternPin': '1234'}));
    await t.pumpWidget(const MaterialApp(home: ElternPage()));
    await t.pump();
    await t.enterText(find.byType(TextField), '1234');
    await warten(t);
  }

  Future<void> klassenSeiteOeffnen(WidgetTester t) async {
    await elternOeffnen(t);
    await t.tap(find.byKey(const ValueKey('eltern-meine-klassen')));
    await t.pumpAndSettle();
  }

  testWidgets('parents area: "Meine Klassen" is a page of its own, with '
      'rename in the menu of a row', (t) async {
    await t.runAsync(() async {
      await Zugaenge.hinzufuegen(_a, name: '5c', aktivSetzen: true);
      await Zugaenge.hinzufuegen(_b, name: 'Klasse 9c');
    });
    await elternOeffnen(t);
    // the main page shows only the line, not the rows
    expect(find.byKey(const ValueKey('klasse-example.org/9c')), findsNothing);
    expect(find.textContaining('2 Klassen'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('eltern-meine-klassen')));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('klasse-example.org/5c')), findsOneWidget);
    expect(find.byKey(const ValueKey('klasse-example.org/9c')), findsOneWidget);
    // the active class has the filled radio button
    expect(find.byIcon(Icons.radio_button_checked), findsOneWidget);
    expect(find.byIcon(Icons.radio_button_unchecked), findsOneWidget);
    await t.tap(find.descendant(
        of: find.byKey(const ValueKey('klasse-example.org/9c')),
        matching: find.byType(PopupMenuButton<String>)));
    await t.pumpAndSettle();
    await t.tap(find.text('Umbenennen'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'Lea');
    await t.tap(find.text('Speichern'));
    await warten(t);
    expect((await t.runAsync(() => Zugaenge.eintrag('example.org/9c')))!.eigenerName,
        'Lea');
    expect(find.text('Lea · 9c'), findsOneWidget);
  });

  testWidgets('a parked class with new contents: a dot on the line and the row',
      (t) async {
    await t.runAsync(() async {
      await Zugaenge.hinzufuegen(_a, name: '5c', aktivSetzen: true);
      await Zugaenge.hinzufuegen(_b, name: 'Klasse 9c');
      await Zugaenge.aendern('example.org/9c', (e) => e.kopie(neu: true));
    });
    await elternOeffnen(t);
    expect(find.byKey(const ValueKey('eltern-meine-klassen-neu')),
        findsOneWidget);
    expect(find.textContaining('Neues in'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('eltern-meine-klassen')));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('klasse-neu-example.org/9c')),
        findsOneWidget);
    expect(find.byKey(const ValueKey('klasse-neu-example.org/5c')), findsNothing);
  });

  testWidgets('"Meine Klassen": a parked class can be removed', (t) async {
    await t.runAsync(() async {
      await Zugaenge.hinzufuegen(_a, name: '5c', aktivSetzen: true);
      await Zugaenge.hinzufuegen(_b, name: 'Klasse 9c');
    });
    await klassenSeiteOeffnen(t);
    await t.tap(find.descendant(
        of: find.byKey(const ValueKey('klasse-example.org/9c')),
        matching: find.byType(PopupMenuButton<String>)));
    await t.pumpAndSettle();
    await t.tap(find.text('Entfernen'));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(FilledButton, 'Entfernen'));
    await warten(t);
    expect(await t.runAsync(() => Zugaenge.eintrag('example.org/9c')), isNull);
    expect(find.byKey(const ValueKey('klasse-example.org/9c')), findsNothing);
    expect(find.byKey(const ValueKey('klasse-example.org/5c')), findsOneWidget);
  });

  testWidgets('"Meine Klassen" with one class: the row and the ways to add',
      (t) async {
    await t.runAsync(() async => Zugaenge.hinzufuegen(_a, aktivSetzen: true));
    await klassenSeiteOeffnen(t);
    expect(find.byKey(const ValueKey('klasse-example.org/5c')), findsOneWidget);
    expect(find.byKey(const ValueKey('klasse-hinzufuegen')), findsOneWidget);
    expect(find.byKey(const ValueKey('klasse-demo')), findsOneWidget);
    // adding offers the account in the app and the QR code
    await t.tap(find.byKey(const ValueKey('klasse-hinzufuegen')));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('klasse-hinzufuegen-konto')),
        findsOneWidget);
    expect(find.byKey(const ValueKey('klasse-hinzufuegen-qr')), findsOneWidget);
  });
}
