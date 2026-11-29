import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/daten/gliederung.dart';
import 'package:heftpilot/daten/listendatei.dart';
import 'package:heftpilot/daten/listenstand.dart';
import 'package:heftpilot/utilities/inhalte.dart';
import 'package:heftpilot/utilities/vorlesen.dart';
import 'package:heftpilot/widgets/ergebnis_seite.dart';
import 'package:heftpilot/widgets/karteikarten_seite.dart';
import 'package:heftpilot/widgets/schreiben_seite.dart';

import 'hilfen.dart';

String _liste(String titel, int reihe) => jsonEncode({
      'title': titel,
      'art': 'eintrag',
      'ort': {'heft': 1, 'thema': 't', 'reihenfolge': reihe},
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
    tmp = Directory.systemTemp.createTempSync('heftpilot_weiter');
    Inhalte.zugangFuerTests = () => null;
    Vorlesen.autoAn = false; // no speech engine in a test
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('flutter_tts'), (call) async => 1);
  });
  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('flutter_tts'), null);
    Vorlesen.autoAn = true;
    Inhalte.zugangFuerTests = null;
    await testEnde(tmp);
  });

  Future<void> warten(WidgetTester t) async {
    for (var i = 0; i < 30; i++) {
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await t.pump();
    }
  }

  /// Three lists of one topic; the results of a round of list [nr] (1 to 3)
  /// open over a start page.
  Future<void> ergebnisZeigen(WidgetTester t, int nr) async {
    t.view.physicalSize = const Size(800, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    late Listenstand stand;
    await t.runAsync(() async {
      await testUmgebung(tmp);
      await Ablage.uebernehmen([
        listeLesen(_liste('Geographie: Eins', 1), klasse: 'k'),
        listeLesen(_liste('Geographie: Zwei', 2), klasse: 'k'),
        listeLesen(_liste('Geographie: Drei', 3), klasse: 'k'),
      ], paket: 'geo', gliederung: const PaketGliederung('Geographie', [
        Heft('geo', 1, 'Heft', 'datum'),
      ], [
        Thema('geo', 't', 1, '1', 'Die Erde', '1 Die Erde'),
      ]));
      final alle = await Ablage.listen();
      final liste = alle.firstWhere((l) => l.titel.endsWith(['Eins', 'Zwei', 'Drei'][nr - 1]));
      stand = await Listenstand.laden(liste);
    });
    await t.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => ErgebnisSeite(
                        richtig: stand.karten,
                        zumUeben: const [],
                        stand: stand,
                        geprueft: true,
                        nochmal: () => const SizedBox(),
                      ))),
              child: const Text('start'),
            ),
          ),
        ),
      ),
    ));
    await t.tap(find.text('start'));
    await warten(t);
  }

  testWidgets('after a round: "Nächste Liste" is the list that follows, and '
      'starts a round of it', (t) async {
    await ergebnisZeigen(t, 1);
    final knopf = find.byKey(const ValueKey('naechste-liste'));
    expect(knopf, findsOneWidget);
    expect(find.text('Nächste Liste: Geographie: Zwei'), findsOneWidget);
    await t.ensureVisible(knopf);
    await t.tap(knopf);
    await warten(t);
    // the results are gone, a round of the next list runs
    expect(find.byType(ErgebnisSeite), findsNothing);
    expect(
        find.byType(SchreibenSeite).evaluate().length +
            find.byType(KarteikartenSeite).evaluate().length,
        1);
    await t.pumpWidget(const SizedBox());
    // the exercise clock writes its time when the round is left
    await warten(t);
    await t.pump(const Duration(seconds: 30)); // timers of the round
  });

  testWidgets('the middle list leads to the last, the last one has no '
      '"Nächste Liste" but still "Fertig"', (t) async {
    await ergebnisZeigen(t, 2);
    expect(find.text('Nächste Liste: Geographie: Drei'), findsOneWidget);
    await t.pumpWidget(const SizedBox());

    await ergebnisZeigen(t, 3);
    expect(find.byKey(const ValueKey('naechste-liste')), findsNothing);
    expect(find.text('Fertig'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
}
