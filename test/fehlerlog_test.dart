import 'dart:io';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/utilities/fehlerlog.dart';
import 'package:heftpilot/utilities/inhalte.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:heftpilot/widgets/eltern_page.dart';
import 'package:heftpilot/widgets/problem_melden_page.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'hilfen.dart';

void main() {
  late Directory tmp;
  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('heftpilot_log');
    await testUmgebung(tmp, einstellungen: {'elternPin': '1234'});
    PackageInfo.setMockInitialValues(
        appName: 'Heftpilot',
        packageName: 'de.mistit.heftpilot',
        version: '26.10.31',
        buildNumber: '1',
        buildSignature: '');
    await Fehlerlog.loeschen();
  });
  tearDown(() async {
    Fehlerlog.jetzt = DateTime.now;
    Inhalte.zugangFuerTests = null;
    await testEnde(tmp);
  });

  test('an error is written with time, kind, text and the top of the stack',
      () async {
    Fehlerlog.jetzt = () => DateTime(2026, 10, 18, 7, 30, 15);
    await Fehlerlog.eintragen(
        StateError('kaputt'), StackTrace.fromString('#0 a\n#1 b\n'),
        quelle: 'flutter');
    final log = await Fehlerlog.lesen();
    expect(log, startsWith('--- 2026-10-18T07:30:15 [flutter]\n'));
    expect(log, contains('Bad state: kaputt'));
    expect(log, contains('#0 a'));
    expect(await Fehlerlog.anzahl(), 1);
  });

  test('the same error again and again is written once', () async {
    for (var i = 0; i < 5; i++) {
      await Fehlerlog.eintragen(StateError('immer wieder'), null);
    }
    expect(await Fehlerlog.anzahl(), 1);
    await Fehlerlog.eintragen(StateError('etwas anderes'), null);
    expect(await Fehlerlog.anzahl(), 2);
  });

  test('the log stays small: the oldest entries go, an entry is cut', () async {
    for (var i = 0; i < 60; i++) {
      await Fehlerlog.eintragen(StateError('fehler $i ${'x' * 1500}'), null);
    }
    final log = await Fehlerlog.lesen();
    expect(log.length, lessThanOrEqualTo(Fehlerlog.maxZeichen));
    expect(log, startsWith('--- ')); // at an entry boundary
    expect(log, contains('fehler 59'));
    expect(log, isNot(contains('fehler 0 ')));
    await Fehlerlog.loeschen();
    await Fehlerlog.eintragen(StateError('y' * 9000), null);
    expect((await Fehlerlog.lesen()).length, lessThan(Fehlerlog.maxProEintrag + 100));
  });

  test('installed: Flutter errors and platform errors end up in the log',
      () async {
    final altFlutter = FlutterError.onError;
    final altPlattform = PlatformDispatcher.instance.onError;
    addTearDown(() {
      FlutterError.onError = altFlutter;
      PlatformDispatcher.instance.onError = altPlattform;
    });
    var weitergereicht = 0;
    FlutterError.onError = (_) => weitergereicht++; // not the test's own
    Fehlerlog.installieren();
    FlutterError.onError!(FlutterErrorDetails(
        exception: StateError('aus flutter'), stack: StackTrace.current));
    final behandelt = PlatformDispatcher.instance.onError!(
        StateError('aus der plattform'), StackTrace.current);
    expect(behandelt, isTrue); // the app goes on
    expect(weitergereicht, 1); // the earlier handler still gets it
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final log = await Fehlerlog.lesen();
    expect(log, contains('[flutter]'));
    expect(log, contains('aus flutter'));
    expect(log, contains('[plattform]'));
    expect(log, contains('aus der plattform'));
  });

  test('delete empties it', () async {
    await Fehlerlog.eintragen(StateError('x'), null);
    await Fehlerlog.loeschen();
    expect(await Fehlerlog.lesen(), '');
    expect(await Fehlerlog.anzahl(), 0);
  });

  test('the report: version, system, note, log - and nothing private',
      () async {
    await Fehlerlog.eintragen(StateError('kaputt'), null);
    final b = await Fehlerlog.bericht(notiz: ' Es ist beim Üben passiert ');
    expect(b, startsWith('Heftpilot – Problembericht\nVersion: 26.10.31 (1)\n'));
    expect(b, contains('System: ${Platform.operatingSystem}'));
    expect(b, contains('Fehler im Log: 1'));
    expect(b, contains('Hinweis:\nEs ist beim Üben passiert'));
    expect(b, contains('Bad state: kaputt'));
    // no class, no access
    expect(b.toLowerCase(), isNot(contains('passwort')));
    expect(b, isNot(contains('https://')));
  });

  test('mail addresses: only what is safe in a mailto: link', () {
    expect(Inhalte.mailAdresse('kontakt@heftpilot.de'), 'kontakt@heftpilot.de');
    expect(Inhalte.mailAdresse(' a.b+c@example.org '), 'a.b+c@example.org');
    for (final falsch in [
      null,
      42,
      '',
      'keine-adresse',
      'a@b',
      'a b@example.org',
      'a@example.org?bcc=x@example.org',
      'a@example.org,b@example.org',
      'a@example.org&body=x',
      '<a@example.org>',
      'a@example.org\nBcc: x@example.org',
      '${'a' * 130}@example.org',
    ]) {
      expect(Inhalte.mailAdresse(falsch), isNull, reason: '$falsch');
    }
  });

  test('the catalogue brings the address; it is kept, a bad one is ignored',
      () async {
    final k = Katalog.fromJson({'pakete': [], 'kontakt': 'hilfe@heftpilot.de'});
    expect(k.kontakt, 'hilfe@heftpilot.de');
    expect(Katalog.fromJson({'pakete': []}).kontakt, isNull);
    expect(Katalog.fromJson({'pakete': [], 'kontakt': 'x y'}).kontakt, isNull);

    // read from the server: remembered; a later catalogue without it keeps it
    Inhalte.zugangFuerTests = () =>
        const ServerZugang('https://example.org/heftpilot/5c/', 'u', 'p');
    Inhalte.zugangSetzenFuerTests = (z) async {};
    var mitKontakt = true;
    Inhalte.client = MockClient((r) async => http.Response(
        '{"format": 2, "pakete": [], ${mitKontakt ? '"kontakt": "hilfe@heftpilot.de",' : ''} "jahrgang": 5}',
        200));
    expect(await Inhalte.kontakt(), isNull);
    await Inhalte.katalogLesen();
    expect(await Inhalte.kontakt(), 'hilfe@heftpilot.de');
    mitKontakt = false;
    await Inhalte.katalogLesen();
    expect(await Inhalte.kontakt(), 'hilfe@heftpilot.de');
    Inhalte.zugangSetzenFuerTests = null;
  });

  test('a short report for the mail link: the newest entries, told', () async {
    for (var i = 0; i < 12; i++) {
      await Fehlerlog.eintragen(StateError('fehler $i ${'x' * 600}'), null);
    }
    final kurz = await Fehlerlog.bericht(maxLog: 3500);
    expect(kurz, contains('fehler 11'));
    expect(kurz, isNot(contains('fehler 0 ')));
    expect(kurz, contains('(gekürzt: ältere Einträge fehlen)'));
    expect(kurz.length, lessThan(4500));
    final voll = await Fehlerlog.bericht();
    expect(voll, contains('fehler 0 '));
    expect(voll, isNot(contains('gekürzt')));
  });

  test('an empty log says so', () async {
    expect(await Fehlerlog.bericht(), contains('(keine Fehler gespeichert)'));
  });

  Future<void> oeffnen(WidgetTester t) async {
    t.view.physicalSize = const Size(800, 6000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    Inhalte.zugangFuerTests = () => null;
    await t.pumpWidget(const MaterialApp(home: ElternPage()));
    await t.pump();
    await t.enterText(find.byType(TextField), '1234');
    for (var i = 0; i < 8; i++) {
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)));
      await t.pump();
    }
  }

  testWidgets('parents area: "Problem melden" says how many errors, opens '
      'the report', (t) async {
    await t.runAsync(() => Fehlerlog.eintragen(StateError('kaputt'), null));
    await oeffnen(t);
    expect(find.textContaining('1 gemerkt'), findsOneWidget);
    await t.tap(find.text('Hilfe und Sicherheit'));
    await t.pumpAndSettle();
    expect(find.text('Problem melden'), findsOneWidget);
    await t.tap(find.text('Problem melden'));
    for (var i = 0; i < 20; i++) {
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)));
      await t.pump();
    }
    expect(find.byType(ProblemMeldenPage), findsOneWidget);
    expect(find.text('Bericht teilen'), findsOneWidget);
    expect(find.textContaining('Bad state: kaputt', findRichText: true),
        findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('the report page offers the mail only with an address from '
      'the server', (t) async {
    t.view.physicalSize = const Size(800, 3000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    Future<void> zeigen() async {
      await t.pumpWidget(const MaterialApp(home: ProblemMeldenPage()));
      for (var i = 0; i < 8; i++) {
        await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 25)));
        await t.pump();
      }
    }

    await zeigen();
    expect(find.text('Per Mail senden'), findsNothing);
    expect(find.text('Bericht teilen'), findsOneWidget);
    await t.pumpWidget(const SizedBox());

    SharedPreferences.setMockInitialValues({'kontakt': 'hilfe@heftpilot.de'});
    await zeigen();
    expect(find.text('Per Mail senden'), findsOneWidget);
    expect(find.text('Bericht teilen'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('no errors: says so', (t) async {
    await oeffnen(t);
    await t.tap(find.text('Hilfe und Sicherheit'));
    await t.pumpAndSettle();
    expect(find.textContaining('keinen Fehler gemerkt'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
}
