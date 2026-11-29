import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/daten/inhalt.dart';
import 'package:heftpilot/daten/schluessel.dart';
import 'package:heftpilot/utilities/lernhilfe.dart';
import 'package:heftpilot/utilities/nutzung.dart';
import 'package:heftpilot/utilities/runden.dart';
import 'package:heftpilot/utilities/uebungsuhr.dart';
import 'package:heftpilot/utilities/wortkasten.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'hilfen.dart';

const _a = Karte(
    frage: 'a?',
    antworten: ['A'],
    klasse: 'k',
    dokument: 'g/x',
    schluessel: 'a',
    richtung: Richtung.hin);
const _b = Karte(
    frage: 'b?', antworten: ['B'], klasse: 'k', dokument: 'g/x', schluessel: 'b');

void main() {
  late Directory tmp;
  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('heftpilot_stat');
    await testUmgebung(tmp);
    Lernhilfe.aktiv = true;
  });
  tearDown(() => testEnde(tmp));

  test('every answer is counted: how often, how often wrong, first and last day',
      () async {
    await Wortkasten.antwort(_a, false, jetzt: DateTime(2026, 10, 1, 9));
    await Wortkasten.antwort(_a, false, jetzt: DateTime(2026, 10, 2, 9));
    await Wortkasten.antwort(_a, true, jetzt: DateTime(2026, 10, 5, 9));
    await Wortkasten.antwort(_b, true, jetzt: DateTime(2026, 10, 5, 9));

    final z = await Ablage.zaehler();
    final a = z[_a.lernSchluessel]!;
    expect((a.anzahl, a.falsch, a.richtig), (3, 2, 1));
    expect((a.erster, a.letzter), ('2026-10-01', '2026-10-05'));
    final b = z[_b.lernSchluessel]!;
    expect((b.anzahl, b.falsch, b.erster), (1, 0, '2026-10-05'));
    // the learning progress is as before
    expect(Wortkasten.fach(_a), 2);
  });

  test('a repeat round counts in the statistics but changes no box', () async {
    await Wortkasten.antwort(_a, false, jetzt: DateTime(2026, 10, 1));
    final boxVorher = Wortkasten.fach(_a);
    await Wortkasten.nurZaehlen(_a, true, jetzt: DateTime(2026, 10, 2));
    await Wortkasten.nurZaehlen(_a, true, jetzt: DateTime(2026, 10, 3));
    expect(Wortkasten.fach(_a), boxVorher);
    final a = (await Ablage.zaehler())[_a.lernSchluessel]!;
    expect((a.anzahl, a.falsch, a.richtig), (3, 1, 2));
    expect(a.letzter, '2026-10-03');
  });

  test('flashcard answers count too (not yet = wrong)', () async {
    await Wortkasten.antwort(_a, false, sanft: true);
    await Wortkasten.antwort(_a, true, bisFach: Wortkasten.bisFachKarteikarten);
    final a = (await Ablage.zaehler())[_a.lernSchluessel]!;
    expect((a.anzahl, a.falsch), (2, 1));
  });

  test('days: answers and time are summed, no time of day', () async {
    await Wortkasten.antwort(_a, true, jetzt: DateTime(2026, 10, 5, 9));
    await Wortkasten.antwort(_b, true, jetzt: DateTime(2026, 10, 5, 23, 59));
    await Ablage.zeitAddieren('2026-10-05', 120);
    await Ablage.zeitAddieren('2026-10-05', 61);
    await Ablage.zeitAddieren('2026-10-06', 30);
    final tage = await Ablage.uebungstage();
    expect([for (final t in tage) t.tag], ['2026-10-05', '2026-10-06']);
    expect((tage[0].sekunden, tage[0].antworten, tage[0].minuten), (181, 2, 4));
    expect((tage[1].sekunden, tage[1].antworten, tage[1].minuten), (30, 0, 1));
  });

  test('the clock adds its time once to the day it ends', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    var t = DateTime(2026, 10, 7, 9);
    Nutzung.jetzt = () => t;
    addTearDown(() => Nutzung.jetzt = DateTime.now);
    final uhr = Nutzungsuhr(Nutzung.schreiben);
    t = t.add(const Duration(seconds: 90));
    await uhr.ende();
    await uhr.ende(); // twice: nothing more
    final tage = await Ablage.uebungstage();
    expect(tage.single.tag, '2026-10-07');
    expect(tage.single.sekunden, 90);
  });

  test('the clock stands still while the app is not in front', () async {
    final binding = TestWidgetsFlutterBinding.ensureInitialized();
    var t = DateTime(2026, 10, 8, 9);
    Nutzung.jetzt = () => t;
    addTearDown(() => Nutzung.jetzt = DateTime.now);
    final uhr = Nutzungsuhr(Nutzung.karteikarten);
    t = t.add(const Duration(seconds: 30));
    binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    t = t.add(const Duration(minutes: 5)); // away: does not count
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    t = t.add(const Duration(seconds: 20));
    await uhr.ende();
    await pumpEventQueue();
    expect((await Ablage.uebungstage()).single.sekunden, 50);
  });

  test('"Statistik löschen" removes counts and times, not the progress',
      () async {
    await Wortkasten.antwort(_a, true);
    await Ablage.zeitAddieren('2026-10-05', 60);
    await Ablage.sternHinzu('s');
    await Ablage.favoritSetzen('f', true);
    await Ablage.statistikLoeschen();
    expect(await Ablage.zaehler(), isEmpty);
    expect(await Ablage.uebungstage(), isEmpty);
    expect(Wortkasten.fach(_a), 2); // box stays in memory …
    expect((await Ablage.lernstaende()).length, 1); // … and in the database
    expect(await Ablage.sterne(), {'s'});
    expect(await Ablage.favoriten(), {'f'});
  });

  test('"seit": the first day is kept and can start again', () async {
    SharedPreferences.setMockInitialValues({});
    await StatistikSeit.laden(jetzt: DateTime(2026, 10, 16));
    expect(StatistikSeit.tag, '2026-10-16');
    await StatistikSeit.laden(jetzt: DateTime(2026, 10, 20));
    expect(StatistikSeit.tag, '2026-10-16');
    await StatistikSeit.neu(jetzt: DateTime(2026, 10, 21));
    expect(StatistikSeit.tag, '2026-10-21');
  });

  test('upgrade from database version 2 loses nothing, counters start at 0',
      () async {
    await Ablage.schliessen();
    final datei = p.join(tmp.path, 'v2.sqlite');
    final v2 = await databaseFactoryFfi.openDatabase(datei,
        options: OpenDatabaseOptions(
            version: 2,
            onCreate: (db, _) => Ablage.aufruestenFuerTests(db, 0, 2)));
    await v2.insert('liste', {
      'schluessel': 'k|g/x',
      'titel': 'Geographie: A',
      'paket': 'geo',
      'klasse': 'k',
      'geladen': 1,
      'art': 'eintrag',
      'heft': 1,
      'thema': 't1',
      'reihenfolge': 1,
      'dokumente': '["g/x"]',
    });
    await v2.insert('lernstand', {
      'klasse': 'k',
      'dokument': 'g/x',
      'schluessel': 'a',
      'richtung': 'hin',
      'fach': 4,
      'zuletzt': '2026-10-01T10:00:00',
    });
    await v2.insert('stempel', {
      'schluessel': 'k|g/x',
      'kapitel': 'K',
      'stadt': 'Rom',
      'flagge': 'IT',
      'datum': '2026-10-01T10:00:00',
      'folge': 1,
    });
    await v2.insert('stern', {'schluessel': 's', 'datum': '2026-10-01'});
    await v2.insert('favorit', {'schluessel': 'k|g/x'});
    await v2.insert('hervorhebung', {
      'id': 'h',
      'anlass': 'A',
      'bis': '2026-10-24',
      'themen': '["t1"]',
      'dokumente': '[]',
      'pos': 0
    });
    await v2.insert('neu', {'schluessel': 'k|g/x', 'seit': '2026-10-10'});
    await v2.close();

    // settings that live next to the database (puzzle, rounds) stay as well
    SharedPreferences.setMockInitialValues(
        {'puzzle_1': 3, 'runden_tage': ['2026-10-15:2']});
    await Runden.laden();

    Ablage.pfadFuerTests = datei;
    expect((await Ablage.listen()).single.titel, 'Geographie: A');
    expect((await Ablage.lernstaende()).values.single.$1, 4);
    expect((await Ablage.stempel()).single.stadt, 'Rom');
    expect(await Ablage.sterne(), {'s'});
    expect(await Ablage.favoriten(), {'k|g/x'});
    expect((await Ablage.hervorhebungen()).single.anlass, 'A');
    expect(await Ablage.neuSchluessel(jetzt: DateTime(2026, 10, 12)),
        {'k|g/x'});
    expect(await Runden.puzzleStand(1), 3);
    expect(Runden.rundenGesamt, 2);
    // the statistics start empty
    expect(await Ablage.zaehler(), isEmpty);
    expect(await Ablage.uebungstage(), isEmpty);
    await Wortkasten.laden();
    await Wortkasten.antwort(_a, true);
    expect((await Ablage.zaehler()).length, 1);
  });
}
