import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/daten/gliederung.dart';
import 'package:heftpilot/daten/listendatei.dart';
import 'package:heftpilot/main.dart';
import 'package:heftpilot/utilities/breite.dart';
import 'package:heftpilot/utilities/inhalte.dart';
import 'package:heftpilot/utilities/vorlesen.dart';
import 'package:heftpilot/daten/inhalt.dart';
import 'package:heftpilot/widgets/deko.dart';
import 'package:heftpilot/widgets/einstellungen_seite.dart';
import 'package:heftpilot/widgets/karteikarte.dart';
import 'package:heftpilot/widgets/listen_seite.dart';
import 'package:heftpilot/widgets/pruefen_page.dart';

import 'hilfen.dart';

String _liste(String titel) => jsonEncode({
      'title': titel,
      'art': 'eintrag',
      'ort': {'heft': 1, 'thema': 't', 'reihenfolge': 1},
      'words': [
        for (final w in ['a', 'b', 'c'])
          {
            'word': '$w?',
            'definition': w.toUpperCase(),
            'dokument': 'g/$titel',
            'schluessel': 'g/$titel-$w',
            'richtung': 'hin',
          }
      ],
    });

void main() {
  late Directory tmp;
  setUp(() {
    tmp = Directory.systemTemp.createTempSync('heftpilot_tablet');
    Inhalte.zugangFuerTests = () => null;
    Vorlesen.autoAn = false; // no speech engine in a test
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('flutter_tts'), (call) async => 1);
  });
  tearDown(() async {
    Inhalte.zugangFuerTests = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('flutter_tts'), null);
    Vorlesen.autoAn = true;
    await testEnde(tmp);
  });

  Future<void> warten(WidgetTester t) async {
    for (var i = 0; i < 30; i++) {
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await t.pump();
    }
  }

  Future<void> zeigen(WidgetTester t, Size groesse,
      {bool mitListen = false}) async {
    t.view.physicalSize = groesse;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.runAsync(() async {
      await testUmgebung(tmp);
      if (mitListen) {
        await Ablage.uebernehmen([
          listeLesen(_liste('Geographie: Die Erde'), klasse: 'k'),
        ], paket: 'geo', gliederung: const PaketGliederung('Geographie', [
          Heft('geo', 1, 'Heft', 'datum'),
        ], [
          Thema('geo', 't', 1, '1', 'Die Erde', '1 Die Erde'),
        ]));
        await Ablage.uebernehmen([
          listeLesen(_liste('Biologie: Wirbeltiere'), klasse: 'k'),
        ], paket: 'bio', gliederung: const PaketGliederung('Biologie', [
          Heft('bio', 1, 'Heft', 'datum'),
        ], [
          Thema('bio', 't', 1, '1', 'Tiere', '1 Tiere'),
        ]));
      }
    });
    await t.pumpWidget(const HeftpilotApp());
    await warten(t);
  }

  Future<void> ende(WidgetTester t) async {
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  }

  testWidgets('phone: the bar is at the bottom, no rail', (t) async {
    await zeigen(t, const Size(400, 800));
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
    expect(find.byType(HimmelKopf), findsOneWidget); // the sky with the plane
    await ende(t);
  });

  testWidgets('tablet portrait: a rail at the side, one column', (t) async {
    await zeigen(t, const Size(834, 1194), mitListen: true);
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.byType(CustomScrollView), findsOneWidget);
    await ende(t);
  });

  testWidgets('tablet landscape: the rail and two columns, the outline of '
      'all lists to the right of the header', (t) async {
    await zeigen(t, const Size(1180, 820), mitListen: true);
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(CustomScrollView), findsNWidgets(2));
    // a slim row instead of the sky
    expect(find.byType(HimmelKopf), findsNothing);
    expect(find.text("Los geht's"), findsOneWidget);
    final kopf = t.getTopLeft(find.text('Hallo Pilot! 👋'));
    final alle = t.getTopLeft(find.text('Alle Listen'));
    expect(alle.dx, greaterThan(kopf.dx + 300));
    await ende(t);
  });

  testWidgets('tablet landscape: the subjects are tabs, only the chosen one '
      'is shown', (t) async {
    await zeigen(t, const Size(1180, 820), mitListen: true);
    expect(find.byType(ChoiceChip), findsNWidgets(3)); // + Mathematik (Kopfrechnen)
    // only one subject at a time
    final geo = find.text('Geographie: Die Erde');
    final bio = find.text('Biologie: Wirbeltiere');
    expect(geo.evaluate().length + bio.evaluate().length, 1);
    await t.tap(find.byKey(const ValueKey('reiter-f:geo')));
    await warten(t);
    expect(find.text('Geographie: Die Erde'), findsOneWidget);
    expect(find.text('Biologie: Wirbeltiere'), findsNothing);
    await t.tap(find.widgetWithText(ChoiceChip, '🌱 Biologie'));
    await warten(t);
    expect(find.text('Biologie: Wirbeltiere'), findsOneWidget);
    expect(find.text('Geographie: Die Erde'), findsNothing);
    await ende(t);
  });

  testWidgets('tablet portrait and phone: no tabs, the outline as before',
      (t) async {
    await zeigen(t, const Size(834, 1194), mitListen: true);
    expect(find.byType(ChoiceChip), findsNothing);
    await ende(t);
  });

  testWidgets('tablet: settings stay in one column of 720, centred',
      (t) async {
    await zeigen(t, const Size(1180, 820));
    await t.tap(find.text('Einstellungen'));
    await warten(t);
    final breite = t.getSize(find.byType(EinstellungenSeite)).width;
    expect(breite, Breite.spalte);
    await ende(t);
  });

  testWidgets('tablet landscape: a list in two columns, the cards on the '
      'right', (t) async {
    await zeigen(t, const Size(1180, 820), mitListen: true);
    await t.tap(find.byKey(const ValueKey('reiter-f:geo')));
    await warten(t);
    await t.tap(find.text('Geographie: Die Erde').first);
    await warten(t);
    expect(find.byType(ListenSeite), findsOneWidget);
    expect(t.getSize(find.byType(ListenSeite)).width, 1180);
    final titel = t.getTopLeft(find.text('Geographie: Die Erde').last);
    final karten = t.getTopLeft(find.text('Alle Karten:'));
    expect(karten.dx, greaterThan(590));
    expect(titel.dx, lessThan(590));
    await ende(t);
  });

  for (final (name, groesse, breite) in [
    ('iPad portrait', const Size(1024, 1366), 960.0), // the window less 64
    ('phone landscape', const Size(932, 430), Breite.spalte),
  ]) {
    testWidgets('$name: a list in one column, the cards below', (t) async {
      await zeigen(t, groesse, mitListen: true);
      final liste = (await t.runAsync(Ablage.listen))!
          .firstWhere((l) => l.titel == 'Geographie: Die Erde');
      final nav = t.state<NavigatorState>(find.byType(Navigator).first);
      nav.push(ListenSeite.route(liste));
      await warten(t);
      final seite = find.descendant(
          of: find.byType(ListenSeite), matching: find.byType(Scaffold));
      expect(t.getSize(seite).width, breite);
      // the cards sit folded away below the exercises, in the same list
      final scroll = find.descendant(
          of: find.byType(ListenSeite), matching: find.byType(Scrollable));
      expect(scroll, findsOneWidget);
      await t.scrollUntilVisible(find.textContaining('Alle Karten ansehen'), 200,
          scrollable: scroll);
      expect(find.textContaining('Alle Karten ansehen'), findsOneWidget);
      expect(find.text('Alle Karten:'), findsNothing);
      await ende(t);
    });
  }

  testWidgets('columns: wide for lists and exercises on a tablet, narrow for '
      'text pages and on phones', (t) async {
    Future<(double, double)> breiten(Size groesse) async {
      t.view.physicalSize = groesse;
      t.view.devicePixelRatio = 1;
      late (double, double) b;
      await t.pumpWidget(MaterialApp(home: Builder(builder: (context) {
        b = (Breite.spalteFuer(context), Breite.spalteFuer(context, text: true));
        return const SizedBox();
      })));
      return b;
    }

    addTearDown(t.view.reset);
    expect(await breiten(const Size(400, 800)), (720, 720));
    expect(await breiten(const Size(932, 430)), (720, 720)); // phone sideways
    expect(await breiten(const Size(744, 1133)), (720, 720)); // small tablet
    expect(await breiten(const Size(1024, 1366)), (960, 720));
    expect(await breiten(const Size(1366, 1024)), (1000, 720));
    expect(await breiten(const Size(2000, 1157)), (1000, 720));
  });

  group('flashcard size', () {
    Future<(Size, double)> messen(WidgetTester t, Size groesse) async {
      t.view.physicalSize = groesse;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      late Size karte;
      late double faktor;
      await t.pumpWidget(MaterialApp(home: Builder(builder: (context) {
        karte = Karteikarte.groesse(context);
        faktor = Karteikarte.schriftFaktor(context);
        return const SizedBox();
      })));
      return (karte, faktor);
    }

    testWidgets('phone: as before', (t) async {
      expect(await messen(t, const Size(400, 800)), (const Size(360, 400), 1));
      // a phone turned sideways is no tablet
      expect(await messen(t, const Size(932, 430)), (const Size(420, 300), 1));
    });

    testWidgets('iPad portrait and landscape: larger, text a quarter larger',
        (t) async {
      expect(await messen(t, const Size(1024, 1366)),
          (const Size(900, 683), 1.25));
      expect(await messen(t, const Size(1366, 1024)),
          (const Size(900, 512), 1.25));
      // a small tablet: the column less 40
      expect(await messen(t, const Size(744, 1133)),
          (const Size(680, 566.5), 1.25));
    });
  });

  group('choice answers', () {
    const frage = Karte(
      nr: 1,
      frage: 'Welche gehören dazu?',
      richtig: ['Mund', 'Magen'],
      antworten: ['Mund', 'Magen'],
      falsch: ['Lunge', 'Herz'],
      klasse: 'k',
      dokument: 'bio/x',
      schluessel: 'v',
    );

    Future<void> zeigeFrage(WidgetTester t, Size groesse) async {
      t.view.physicalSize = groesse;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(const MaterialApp(
          home: PruefenPage(
              art: PruefArt.auswahl, karten: [frage], alle: [frage])));
      await t.pumpAndSettle();
    }

    List<double> zeilen(WidgetTester t) => {
          for (final o in ['Mund', 'Magen', 'Lunge', 'Herz'])
            t.getTopLeft(find.text(o)).dy
        }.toList();

    testWidgets('iPad: short answers in two columns', (t) async {
      await zeigeFrage(t, const Size(1024, 1366));
      expect(zeilen(t), hasLength(2));
      expect(t.takeException(), isNull);
      await t.pump(const Duration(seconds: 1)); // speech set-up
    });

    testWidgets('phone: one answer per row', (t) async {
      await zeigeFrage(t, const Size(400, 800));
      expect(zeilen(t), hasLength(4));
      await t.pump(const Duration(seconds: 1)); // speech set-up
    });
  });
}
