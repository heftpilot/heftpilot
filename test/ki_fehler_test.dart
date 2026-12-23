import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/daten/inhalt.dart';
import 'package:heftpilot/daten/listendatei.dart';
import 'package:heftpilot/utilities/meldungen.dart';
import 'package:heftpilot/utilities/wortkasten.dart';
import 'package:heftpilot/widgets/melde_knopf.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'hilfen.dart';

const _klasse = '2026-27-demo';

String _json({bool versteckt = true, bool? meldeknopf, bool mitRichtig = false}) =>
    jsonEncode({
      'title': 'Simple present',
      if (versteckt) 'versteckte_fehler': true,
      if (meldeknopf != null) 'meldeknopf': meldeknopf,
      'words': [
        {
          'word': 'he/she/it + Verb',
          'definition': 'Verb + -s',
          'dokument': 'englisch/2026-11-03',
          'schluessel': 'f3',
        },
        {
          'word': 'Verneinung im simple present (he)',
          'definition': "he doesn't play",
          'dokument': 'englisch/2026-11-03',
          'schluessel': 'f4',
          'ki_fehler': {
            'falsch': 'he not plays',
            'warum': 'Verneinung mit doesn\'t + Grundform',
            'heftstelle': 'Heft 2, 03.11.2026',
          },
        },
        if (mitRichtig)
          {
            'word': 'Mehrfach',
            'dokument': 'englisch/2026-11-03',
            'schluessel': 'f5',
            'richtig': ['a', 'b'],
            'ki_fehler': {'falsch': 'x'},
          },
      ],
    });

Future<Liste> _laden(String json) async {
  await Ablage.uebernehmen([listeLesen(json, klasse: _klasse)], paket: 'g');
  return (await Ablage.listen()).single;
}

void main() {
  late Directory tmp;
  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('heftpilot_ki');
    await testUmgebung(tmp);
    Meldungen.an = true;
    Meldungen.kiAn = false;
  });
  tearDown(() => testEnde(tmp));

  group('Paketformat', () {
    test('ki_fehler und Schalter der Liste werden gelesen', () {
      final e = listeLesen(_json(meldeknopf: false), klasse: _klasse);
      expect(e.versteckteFehler, isTrue);
      expect(e.meldeknopf, isFalse);
      final k = e.karten.last;
      expect(k.antworten, ["he doesn't play"]); // the card keeps the right one
      expect(k.kiAktiv, isFalse);
      expect(k.kiFehler!.falsch, 'he not plays');
      expect(k.kiFehler!.heftstelle, 'Heft 2, 03.11.2026');
      expect(e.karten.first.kiFehler, isNull);
      final a = k.alsKiAktiv();
      expect(a.kiAktiv, isTrue);
      expect(a.antworten, ['he not plays']);
      expect(a.kiFehler!.aufloesung, contains("Richtig ist: he doesn't play"));
      expect(a.kiFehler!.aufloesung, contains('(Heft 2, 03.11.2026)'));
      expect(a.lernSchluessel, k.lernSchluessel);
    });

    test('ohne Angaben: Knopf an, keine versteckten Fehler', () {
      final e = listeLesen(_json(versteckt: false), klasse: _klasse);
      expect(e.meldeknopf, isTrue);
      expect(e.versteckteFehler, isFalse);
      // a card says ki_fehler in a list that does not: ordinary card
      expect(e.karten.last.kiFehler, isNull);
    });

    test('Mehrfachauswahl trägt nie einen ki_fehler', () {
      final e = listeLesen(_json(mitRichtig: true), klasse: _klasse);
      expect(e.karten.last.kiFehler, isNull);
    });

    test('Datenbank: ki-Karten getrennt, Schalter der Liste gespeichert',
        () async {
      final l = await _laden(_json(meldeknopf: false));
      expect(l.versteckteFehler, isTrue);
      expect(l.meldeknopf, isFalse);
      // by default an ordinary card; without the hidden-error cards on request
      expect((await Ablage.karten(l.nr)).map((k) => k.schluessel), ['f3', 'f4']);
      expect((await Ablage.karten(l.nr, ohneKi: true)).map((k) => k.schluessel),
          ['f3']);
      final ki = await Ablage.kiKarten(l.nr);
      expect(ki.single.schluessel, 'f4');
      expect(ki.single.kiFehler!.warum, contains('doesn'));
    });
  });

  group('Verhalten', () {
    test('Schalter aus: keine ki-Karten; an: höchstens zwei', () async {
      final l = await _laden(_json());
      expect(await Meldungen.kiKartenFuer(l), isEmpty);
      SharedPreferences.setMockInitialValues({});
      await Meldungen.kiSetzen(true);
      expect(Meldungen.kiAn, isTrue);
      expect(Meldungen.ohneKi(l), isTrue);
      final k = (await Meldungen.kiKartenFuer(l)).single;
      expect(k.kiAktiv, isTrue);
      expect(k.antworten, ['he not plays']);
      expect(await Meldungen.kiKartenFuer(null), isEmpty);
    });

    test('Liste ohne versteckte_fehler: nichts', () async {
      final l = await _laden(_json(versteckt: false));
      SharedPreferences.setMockInitialValues({});
      await Meldungen.kiSetzen(true);
      expect(await Meldungen.kiKartenFuer(l), isEmpty);
    });

    test('Hinweis für das Kind: einmal nach dem Einschalten', () async {
      SharedPreferences.setMockInitialValues({});
      expect(await Meldungen.kiHinweisFaellig(), isFalse);
      await Meldungen.kiSetzen(true);
      expect(await Meldungen.kiHinweisFaellig(), isTrue);
      expect(await Meldungen.kiHinweisFaellig(), isFalse);
      await Meldungen.kiSetzen(false);
      expect(await Meldungen.kiHinweisFaellig(), isFalse);
    });

    test('Schalter aus: die Karte ist eine gewöhnliche, mit Lernstand', () async {
      final l = await _laden(_json());
      expect(Meldungen.ohneKi(l), isFalse);
      final k = (await Ablage.karten(l.nr)).last;
      await Wortkasten.antwort(k, true);
      expect(Wortkasten.neu(k), isFalse);
    });

    test('eine falsch gezeigte Karte ändert weder Lernstand noch Statistik',
        () async {
      final l = await _laden(_json());
      final ki = (await Ablage.kiKarten(l.nr)).single.alsKiAktiv();
      final vorher = await Ablage.lernstaende();
      await Wortkasten.antwort(ki, true);
      await Wortkasten.antwort(ki, false);
      await Wortkasten.nurZaehlen(ki, true);
      expect(await Ablage.lernstaende(), vorher);
      expect(Wortkasten.neu(ki), isTrue);
    });

    test('Datenbank der Version 5 wird aufgerüstet', () async {
      await Ablage.schliessen();
      final datei = p.join(tmp.path, 'v5.sqlite');
      final v5 = await databaseFactoryFfi.openDatabase(datei,
          options: OpenDatabaseOptions(
              version: 5,
              onCreate: (db, _) => Ablage.aufruestenFuerTests(db, 0, 5)));
      await v5.insert('favorit', {'schluessel': 'bleibt'});
      await v5.close();
      Ablage.pfadFuerTests = datei;
      final l = await _laden(_json());
      expect(l.versteckteFehler, isTrue);
      expect((await (await Ablage.db).query('favorit')).single['schluessel'],
          'bleibt');
    });
  });

  group('Knopf', () {
    Future<void> warten(WidgetTester t) async {
      for (var i = 0; i < 8; i++) {
        await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 100)));
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    testWidgets('auf einer ki-Karte: nichts wird gespeichert, Seite erfährt es',
        (t) async {
      late Karte ki;
      await t.runAsync(() async {
        final l = await _laden(_json());
        ki = (await Ablage.kiKarten(l.nr)).single.alsKiAktiv();
      });
      var erkannt = false;
      await t.pumpWidget(MaterialApp(
          home: Scaffold(
              body: Column(children: [
        MeldeKnopf(key: ValueKey(ki), karte: ki, onKiErkannt: () => erkannt = true),
      ]))));
      await warten(t);
      expect(find.text('Hier stimmt was nicht'), findsOneWidget);
      await t.tap(find.text('Hier stimmt was nicht'));
      await t.pumpAndSettle();
      await t.tap(find.text('Rechtschreibfehler'));
      await warten(t);
      expect(erkannt, isTrue);
      late int n;
      await t.runAsync(() async => n = await Meldungen.anzahl());
      expect(n, 0);
    });

    testWidgets('meldeknopf aus: kein Knopf auf normalen Karten', (t) async {
      late Karte k;
      await t.runAsync(() async {
        final l = await _laden(_json(versteckt: false, meldeknopf: false));
        k = (await Ablage.karten(l.nr)).first;
      });
      await t.pumpWidget(MaterialApp(
          home: Scaffold(body: MeldeKnopf(key: ValueKey(k), karte: k))));
      await warten(t);
      expect(find.text('Hier stimmt was nicht'), findsNothing);
    });

    testWidgets('Link im Panel: gewöhnliche Meldung der Karte', (t) async {
      late Karte ki;
      await t.runAsync(() async {
        final l = await _laden(_json());
        ki = (await Ablage.kiKarten(l.nr)).single.alsKiAktiv();
      });
      await t.pumpWidget(MaterialApp(
          home: Scaffold(body: KiAufloesung(karte: ki, erkannt: true))));
      await t.tap(find.textContaining('Stimmt sonst noch etwas nicht?'));
      await warten(t);
      await t.tap(find.text('Etwas fehlt'));
      await warten(t);
      expect(find.textContaining('Danke, gut aufgepasst!'), findsOneWidget);
      late List<Meldung> alle;
      await t.runAsync(() async => alle = await Meldungen.alle());
      expect(alle, hasLength(1));
      expect(alle.single.karte, 'f4');
      expect(alle.single.grund, MeldeGrund.fehlt);
    });

    testWidgets('Panel zeigt Lösung mit Grund und Stelle', (t) async {
      const k = Karte(
          frage: 'f',
          kiAktiv: true,
          kiFehler: KiFehler(
              falsch: 'F',
              richtig: 'R',
              warum: 'W',
              heftstelle: 'Heft S. 12'));
      await t.pumpWidget(const MaterialApp(
          home: Scaffold(body: KiAufloesung(karte: k, erkannt: true))));
      expect(find.textContaining('Gut erkannt!'), findsOneWidget);
      expect(find.textContaining('Richtig ist: R'), findsOneWidget);
      expect(find.textContaining('(Heft S. 12)'), findsOneWidget);
    });
  });
}
