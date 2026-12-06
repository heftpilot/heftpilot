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
  setUp(() {
    tmp = Directory.systemTemp.createTempSync('heftpilot_pin');
    // the summary of the statistics is not what these tests are about
    elternStatistikLader = () async => throw Exception('not here');
  });
  tearDown(() async {
    elternStatistikLader = StatistikDaten.laden;
    Inhalte.zugangFuerTests = null;
    await testEnde(tmp);
  });

  Future<void> start(WidgetTester t,
      {String? pin, bool elternGeraet = false}) async {
    await t.runAsync(() async {
      await testUmgebung(tmp, einstellungen: {
        if (pin != null) 'elternPin': pin,
        if (elternGeraet) 'elternGeraet': true,
      });
    });
    Inhalte.zugangFuerTests = () => null;
    // tall enough for the account card at the top and the list below it
    t.view.physicalSize = const Size(800, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(home: ElternPage()));
    await t.pump();
  }

  Future<void> tippen(WidgetTester t, String ziffern) async {
    await t.enterText(find.byType(TextField), ziffern);
    await t.pump();
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await t.pump();
  }

  test('a PIN has 4 or 6 digits, only digits', () {
    expect(Reise.pinGueltig('1234'), isTrue);
    expect(Reise.pinGueltig('123456'), isTrue);
    expect(Reise.pinGueltig('12345'), isFalse);
    expect(Reise.pinGueltig('123'), isFalse);
    expect(Reise.pinGueltig('12a4'), isFalse);
    expect(Reise.pinGueltig(''), isFalse);
  });

  testWidgets('new PIN: 4 digits by default, entered twice', (t) async {
    await start(t);
    expect(find.text('Eltern-PIN festlegen (4 Ziffern)'), findsOneWidget);
    expect(find.text('4 Stellen'), findsOneWidget);
    expect(find.text('6 Stellen'), findsOneWidget);
    await tippen(t, '1234');
    expect(find.text('PIN wiederholen'), findsOneWidget);
    await tippen(t, '1234');
    expect((ElternPin.gesetzt, ElternPin.laenge), (true, 4));
    expect(find.text('Fortschritt'), findsOneWidget); // the area is open
  });

  testWidgets('new PIN of 6 digits', (t) async {
    await start(t);
    await t.tap(find.text('6 Stellen'));
    await t.pump();
    expect(find.text('Eltern-PIN festlegen (6 Ziffern)'), findsOneWidget);
    // four digits are not enough for a PIN of six
    await tippen(t, '1234');
    expect(find.text('PIN wiederholen'), findsNothing);
    await tippen(t, '123456');
    expect(find.text('PIN wiederholen'), findsOneWidget);
    await tippen(t, '123456');
    expect((ElternPin.gesetzt, ElternPin.laenge), (true, 6));
    expect(find.text('Fortschritt'), findsOneWidget);
  });

  testWidgets('the two entries must be the same', (t) async {
    await start(t);
    await t.tap(find.text('6 Stellen'));
    await t.pump();
    await tippen(t, '123456');
    await tippen(t, '123457');
    expect(find.textContaining('verschieden'), findsOneWidget);
    expect(ElternPin.gesetzt, isFalse);
  });

  testWidgets('a PIN of 6 digits is asked for with 6 digits', (t) async {
    await start(t, pin: '246810');
    expect(find.text('Eltern-PIN eingeben'), findsOneWidget);
    expect(find.text('4 Stellen'), findsNothing); // no choice any more
    await tippen(t, '2468'); // four digits: nothing yet
    expect(find.text('Falsche PIN'), findsNothing);
    expect(find.text('Fortschritt'), findsNothing);
    await tippen(t, '246811');
    expect(find.text('Falsche PIN'), findsOneWidget);
    await tippen(t, '246810');
    expect(find.text('Fortschritt'), findsOneWidget);
  });

  testWidgets('a PIN of 4 digits from an earlier version still works',
      (t) async {
    await start(t, pin: '4711');
    await tippen(t, '4711');
    expect(find.text('Fortschritt'), findsOneWidget);
  });

  testWidgets('changing the PIN asks for a new one with the choice again',
      (t) async {
    t.view.physicalSize = const Size(800, 5000); // the list builds what is visible
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await start(t, pin: '4711');
    await tippen(t, '4711');
    await t.tap(find.text('Hilfe und Sicherheit'));
    await t.pumpAndSettle();
    await t.tap(find.text('PIN ändern'));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await t.pump();
    expect(find.text('Neue PIN festlegen (4 Ziffern)'), findsOneWidget);
    expect(find.text('6 Stellen'), findsOneWidget);
    // the old PIN stays until the new one is confirmed
    expect(ElternPin.gesetzt, isTrue);
  });

  testWidgets('cancelling the change keeps the old PIN', (t) async {
    t.view.physicalSize = const Size(800, 5000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await start(t, pin: '4711');
    await tippen(t, '4711');
    await t.tap(find.text('Hilfe und Sicherheit'));
    await t.pumpAndSettle();
    await t.tap(find.text('PIN ändern'));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await t.pump();
    await t.tap(find.text('Abbrechen – die alte PIN bleibt'));
    await t.pumpAndSettle();
    expect(ElternPin.gesetzt, isTrue);
    expect(find.text('Hilfe und Sicherheit'), findsOneWidget);
  });

  testWidgets("a parents' device opens without the PIN", (t) async {
    await start(t, pin: '1234', elternGeraet: true);
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
    await t.pump();
    await t.pump();
    expect(ElternPin.elternGeraet, isTrue);
    expect(find.text('Eltern-PIN eingeben'), findsNothing);
    expect(find.text('Heftseiten pflegen'), findsOneWidget);
  });

  testWidgets("without a PIN set the device is never a parents' device",
      (t) async {
    await start(t, elternGeraet: true);
    expect(ElternPin.elternGeraet, isFalse);
    expect(find.text('Eltern-PIN festlegen (4 Ziffern)'), findsOneWidget);
  });

  testWidgets("a child's device still asks for the PIN", (t) async {
    await start(t, pin: '1234');
    expect(ElternPin.elternGeraet, isFalse);
    expect(find.text('Eltern-PIN eingeben'), findsOneWidget);
  });
}
