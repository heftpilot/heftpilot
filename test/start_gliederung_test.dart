import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/daten/gliederung.dart';
import 'package:heftpilot/daten/listendatei.dart';
import 'package:heftpilot/main.dart';
import 'package:heftpilot/utilities/darstellung.dart';
import 'package:heftpilot/utilities/inhalte.dart';
import 'package:heftpilot/utilities/vorlesen.dart';
import 'package:heftpilot/widgets/listen_seite.dart';
import 'package:heftpilot/widgets/schreiben_seite.dart';
import 'package:heftpilot/widgets/wochenplan_seite.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'hilfen.dart';

String _datei(String titel, int heft, String? thema, int reihe, String dok,
        {String art = 'eintrag'}) =>
    jsonEncode({
      'title': titel,
      'art': art,
      'ort': {'heft': heft, 'thema': thema, 'reihenfolge': reihe},
      'words': [
        for (final w in ['a', 'b', 'c'])
          {
            'word': '$w?',
            'definition': w.toUpperCase(),
            'dokument': dok,
            'schluessel': '$dok-$w',
            'richtung': 'hin',
          }
      ],
    });

void main() {
  late Directory tmp;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('heftpilot_start');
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
    Darstellung.stil = Stil.verspielt;
    Darstellung.entschieden = false;
    await testEnde(tmp);
  });

  /// A tall screen: the outline lies below the header and is built lazily.
  void hoherBildschirm(WidgetTester t) {
    t.view.physicalSize = const Size(800, 4000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
  }

  Future<void> warten(WidgetTester t) async {
    for (var i = 0; i < 25; i++) {
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await t.pump();
    }
  }

  /// English with two exercise books and topics, geography with one book
  /// and one topic.
  Future<void> inhalteLaden(WidgetTester t,
      {Map<String, Object> einstellungen = const {}}) async {
    await t.runAsync(() async {
      await testUmgebung(tmp, einstellungen: einstellungen);
      await Ablage.uebernehmen([
        listeLesen(_datei('Englisch → Deutsch: Unit 1', 1, 't1', 1, 'e/s1',
            art: 'vokabeln'), klasse: 'k'),
        listeLesen(_datei('Englisch: Personalpronomen', 2, 't2', 1, 'e/p'),
            klasse: 'k'),
      ], paket: 'englisch', gliederung: const PaketGliederung('Englisch', [
        Heft('englisch', 1, 'Vokabelheft', 'seite'),
        Heft('englisch', 2, 'Schulheft', 'datum'),
      ], [
        Thema('englisch', 't1', 1, '1', 'Unit 1', '1 Unit 1'),
        Thema('englisch', 't2', 2, '1', 'Unit 1', '1 Unit 1'),
      ]));
      await Ablage.uebernehmen([
        listeLesen(_datei('Geographie: Die Erde', 1, 't3', 1, 'g/erde'),
            klasse: 'k'),
      ], paket: 'geo', gliederung: const PaketGliederung('Geographie', [
        Heft('geo', 1, 'Heft', 'datum'),
      ], [
        Thema('geo', 't3', 1, '1', 'Die Erde', '1 Die Erde'),
      ]));
    });
  }

  testWidgets('outline: subjects fold, levels with one child are left out',
      (t) async {
    await inhalteLaden(t);
    hoherBildschirm(t);
    await t.pumpWidget(const HeftpilotApp());
    await warten(t);

    // the way to the newest list is open: no date, so the last one loaded
    // (geography); geography has one book and one topic: its list directly
    expect(find.text('Englisch'), findsOneWidget);
    expect(find.text('Geographie'), findsOneWidget);
    expect(find.text('Geographie: Die Erde'), findsOneWidget);
    expect(find.text('Heft'), findsNothing);
    expect(find.text('1 Die Erde'), findsNothing);
    // English is folded
    expect(find.text('Vokabelheft'), findsNothing);

    await t.tap(find.text('Englisch'));
    await warten(t);
    expect(find.text('Vokabelheft'), findsOneWidget);
    expect(find.text('Schulheft'), findsOneWidget);

    await t.tap(find.text('Schulheft'));
    await warten(t);
    // one topic only: its list directly under the book
    expect(find.text('Englisch: Personalpronomen'), findsOneWidget);
    expect(find.text('1 Unit 1'), findsNothing);

    await t.tap(find.text('Englisch'));
    await warten(t);
    expect(find.text('Vokabelheft'), findsNothing);
  });

  testWidgets('"Neu" mark until the list is opened', (t) async {
    await inhalteLaden(t);
    await t.runAsync(() async {
      // a third list appears in the geography package
      await Ablage.uebernehmen([
        listeLesen(_datei('Geographie: Die Erde', 1, 't3', 1, 'g/erde'),
            klasse: 'k'),
        listeLesen(_datei('Geographie: Karten', 1, 't3', 2, 'g/karten'),
            klasse: 'k'),
      ], paket: 'geo', gliederung: const PaketGliederung('Geographie', [
        Heft('geo', 1, 'Heft', 'datum'),
      ], [
        Thema('geo', 't3', 1, '1', 'Die Erde', '1 Die Erde'),
      ]));
    });
    hoherBildschirm(t);
    await t.pumpWidget(const HeftpilotApp());
    await warten(t);
    expect(find.text('Neu'), findsOneWidget);

    await t.tap(find.textContaining('Geographie: Karten'));
    await warten(t);
    expect(find.byType(ListenSeite), findsOneWidget);
    expect(await t.runAsync(Ablage.neuSchluessel), isEmpty);
  });

  testWidgets('highlight on top with reason and days; ends with its date',
      (t) async {
    await inhalteLaden(t);
    final morgen = DateTime.now().add(const Duration(days: 1));
    String tag(DateTime d) =>
        '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    await t.runAsync(() async {
      final themen = await Ablage.themen();
      final id = themen.firstWhere((x) => x.paket == 'englisch' && x.id == 't1').id;
      await Ablage.hervorhebungenErsetzen([
        Hervorhebung('h1', 'Schulaufgabe Englisch', tag(morgen), [id], const []),
        Hervorhebung('h2', 'Schon vorbei', '2020-01-01', [id], const []),
      ]);
    });
    hoherBildschirm(t);
    await t.pumpWidget(const HeftpilotApp());
    await warten(t);
    expect(find.textContaining('Schulaufgabe Englisch'), findsOneWidget);
    expect(find.text('morgen'), findsOneWidget);
    expect(find.textContaining('Schon vorbei'), findsNothing);
    // the list of the topic is inside the box
    expect(find.text('Englisch → Deutsch: Unit 1'), findsOneWidget);
  });

  testWidgets('a pinned occasion folds to one line, the choice is kept',
      (t) async {
    await inhalteLaden(t);
    final morgen = DateTime.now().add(const Duration(days: 1));
    String tag(DateTime d) =>
        '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    await t.runAsync(() => Ablage.hervorhebungenErsetzen([
          Hervorhebung('h1', 'Schulaufgabe Englisch', tag(morgen), const ['t1'],
              const []),
          Hervorhebung('h2', 'Test Geographie', tag(morgen), const ['t3'],
              const []),
        ]));
    hoherBildschirm(t);
    await t.pumpWidget(const HeftpilotApp());
    await warten(t);
    // both are open: the lists of their topics show
    expect(find.text('Englisch → Deutsch: Unit 1'), findsOneWidget);
    expect(find.text('Geographie: Die Erde'), findsWidgets);

    // fold the first one: one line with the number of lists, its list is gone
    await t.tap(find.text('Schulaufgabe Englisch'));
    await warten(t);
    expect(find.text('Schulaufgabe Englisch · 1 Liste'), findsOneWidget);
    expect(find.text('Englisch → Deutsch: Unit 1'), findsNothing);
    // the second stays open: each occasion folds on its own
    expect(find.text('Test Geographie'), findsOneWidget);

    // the choice is kept: a new start shows the first one still folded
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(const HeftpilotApp());
    await warten(t);
    expect(find.text('Schulaufgabe Englisch · 1 Liste'), findsOneWidget);
    expect(find.text('Test Geographie'), findsOneWidget);

    // open it again with the arrow
    await t.tap(find.byIcon(Icons.expand_more).first);
    await warten(t);
    expect(find.text('Schulaufgabe Englisch'), findsOneWidget);
    expect(find.text('Englisch → Deutsch: Unit 1'), findsOneWidget);
  });

  testWidgets('hiding an exercise book takes it off the start page',
      (t) async {
    await inhalteLaden(t);
    await t.runAsync(() => Ablage.heftAusblenden('englisch', 1, true));
    hoherBildschirm(t);
    await t.pumpWidget(const HeftpilotApp());
    await warten(t);
    await t.tap(find.text('Englisch'));
    await warten(t);
    expect(find.text('Vokabelheft'), findsNothing);
    expect(find.text('1 Heft ausgeblendet'), findsOneWidget);
    // one book left: its list is shown without the book row
    expect(find.text('Schulheft'), findsNothing);
    expect(find.text('Englisch: Personalpronomen'), findsOneWidget);
  });

  testWidgets('the plain look shows favourites as rows', (t) async {
    await inhalteLaden(t,
        einstellungen: {'darstellung': 'sachlich'});
    await t.runAsync(Darstellung.laden);
    await t.runAsync(() => Ablage.favoritSetzen('k|g/erde', true));
    hoherBildschirm(t);
    await t.pumpWidget(const HeftpilotApp());
    await warten(t);
    expect(find.text('Favoriten'), findsOneWidget);
    expect(find.text('Weiterlernen'), findsOneWidget);
    expect(find.text('Hallo Pilot! 👋'), findsNothing);
  });

  for (final stil in ['sachlich', 'verspielt']) {
    testWidgets('the weekly plan line shows in the $stil look and opens the plan',
        (t) async {
      await inhalteLaden(t, einstellungen: {'darstellung': stil});
      await t.runAsync(Darstellung.laden);
      final bis = DateTime.now().add(const Duration(days: 3));
      await t.runAsync(() => Ablage.hervorhebungenErsetzen([
            Hervorhebung(
                'p-1',
                'Woche',
                '${bis.year}-${bis.month.toString().padLeft(2, '0')}-'
                    '${bis.day.toString().padLeft(2, '0')}',
                const ['t3'],
                const [])
          ]));
      hoherBildschirm(t);
      await t.pumpWidget(const HeftpilotApp());
      await warten(t);
      await warten(t); // the plan line comes after the stands are loaded
      expect(find.byKey(const ValueKey('plan-zeile')), findsOneWidget);
      expect(find.textContaining('Wochenplan: 0 von 1 geübt'), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('plan-zeile')));
      await warten(t);
      expect(find.byType(WochenplanSeite), findsOneWidget);
    });
  }

  testWidgets("\"Los geht's\" starts a round, not the page of the list",
      (t) async {
    await inhalteLaden(t);
    hoherBildschirm(t);
    await t.pumpWidget(const HeftpilotApp());
    await warten(t);
    await t.tap(find.text("Los geht's"));
    await warten(t);
    expect(find.byType(SchreibenSeite), findsOneWidget);
    expect(find.byType(ListenSeite), findsNothing);
    // leave the round: its exercise clock writes the time, then its timers end
    await t.pumpWidget(const SizedBox());
    await warten(t);
    await t.pump(const Duration(seconds: 30));
  });

  test('look: year 7 and older get the plain one suggested', () {
    expect(Darstellung.vorschlag(null), isNull);
    expect(Darstellung.vorschlag(5), Stil.verspielt);
    expect(Darstellung.vorschlag(6), Stil.verspielt);
    expect(Darstellung.vorschlag(7), Stil.sachlich);
    expect(Darstellung.vorschlag(9), Stil.sachlich);
  });

  test('look: choice is kept', () async {
    SharedPreferences.setMockInitialValues({});
    await Darstellung.laden();
    expect(Darstellung.entschieden, isFalse);
    await Darstellung.setzen(Stil.sachlich);
    Darstellung.stil = Stil.verspielt;
    await Darstellung.laden();
    expect(Darstellung.sachlich, isTrue);
    expect(Darstellung.entschieden, isTrue);
  });
}
