import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/daten/listendatei.dart';
import 'package:heftpilot/main.dart';
import 'package:heftpilot/utilities/inhalte.dart';
import 'package:heftpilot/widgets/listen_seite.dart';

import 'hilfen.dart';

void main() {
  late Directory tmp;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('heftpilot_seiten');
    Inhalte.zugangFuerTests = () => null; // no content server
  });

  tearDown(() async {
    Inhalte.zugangFuerTests = null;
    await testEnde(tmp);
  });

  /// Lets the database work (it runs outside the test clock).
  Future<void> warten(WidgetTester t) async {
    for (var i = 0; i < 20; i++) {
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await t.pump();
    }
  }

  testWidgets('Start ohne Listen: Kopfrechnen und Hinweis, drei Bereiche',
      (t) async {
    // a phone: the bar at the bottom (the test screen is 800 wide, a tablet)
    t.view.physicalSize = const Size(400, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.runAsync(() => testUmgebung(tmp));
    await t.pumpWidget(const HeftpilotApp());
    await warten(t);
    expect(find.textContaining('Du brauchst eine Einladung'),
        findsOneWidget);
    expect(find.byKey(const ValueKey('start-webseite')), findsOneWidget);
    // a new installation with an existing access
    expect(find.byKey(const ValueKey('start-zugang-vorhanden')),
        findsOneWidget);
    expect(find.text('Kopfrechnen'), findsOneWidget);
    expect(find.text("Los geht's"), findsNothing);
    expect(find.byType(NavigationDestination), findsNWidgets(3));
  });

  Future<void> listeZeigen(WidgetTester t, Map<String, Object?> datei) async {
    await t.runAsync(() async {
      await testUmgebung(tmp);
      await Ablage.uebernehmen([listeLesen(jsonEncode(datei))]);
    });
    final l = (await t.runAsync(Ablage.listen))!.single;
    await t.pumpWidget(MaterialApp(home: ListenSeite(liste: l)));
    await warten(t);
  }

  testWidgets('Liste ohne Karten: keine Übungsknöpfe (K10)', (t) async {
    await listeZeigen(t, {'title': 'Geographie: leer'});
    expect(find.text('Karteikarten'), findsNothing);
    expect(find.text('Schreiben'), findsNothing);
    expect(find.text('Alle Karten:'), findsNothing);
    expect(find.textContaining('Alle Karten ansehen'), findsNothing);
  });

  testWidgets('„Prüfen“ nur mit einem Knopf darunter (K13); K11-Text',
      (t) async {
    await listeZeigen(t, {
      'title': 'Englisch → Deutsch',
      'words': [
        {'word': 'text', 'definition': 'a' * 70},
        {'word': 'dog', 'definition': 'Hund'},
      ],
    });
    expect(find.text('Karteikarten'), findsOneWidget);
    expect(find.text('Prüfen · zählt für den Stempel', findRichText: true),
        findsNothing);
    expect(find.text('Für einen Stempel braucht die Liste mindestens 3 Karten.'),
        findsOneWidget);
  });

  testWidgets('Vokabelliste mit kurzen Antworten: Schreiben, keine Auswahl',
      (t) async {
    await listeZeigen(t, {
      'title': 'Englisch → Deutsch',
      'words': [
        for (final (e, d) in [('dog', 'Hund'), ('cat', 'Katze'), ('cow', 'Kuh')])
          {'word': e, 'definition': d},
      ],
    });
    expect(find.text('Prüfen · zählt für den Stempel', findRichText: true),
        findsOneWidget);
    expect(find.text('Schreiben'), findsOneWidget);
    expect(find.textContaining('Antwort wählen'), findsNothing);
    expect(find.textContaining('Noch 3 Karten bis zum Stempel'), findsOneWidget);
  });
}
