import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/daten/inhalt.dart';
import 'package:heftpilot/daten/schluessel.dart';
import 'package:heftpilot/utilities/lernhilfe.dart';
import 'package:heftpilot/utilities/nutzung.dart';
import 'package:heftpilot/utilities/wortkasten.dart';
import 'package:heftpilot/vorschau/vorschau.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'hilfen.dart';

const _a = Karte(
    frage: 'a?',
    antworten: ['A'],
    klasse: 'k',
    dokument: 'g/x',
    schluessel: 'a',
    richtung: Richtung.hin);

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  late DateTime t;
  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('heftpilot_nutzung');
    await testUmgebung(tmp);
    t = DateTime(2026, 10, 23, 9);
    Nutzung.jetzt = () => t;
  });
  tearDown(() async {
    Nutzung.jetzt = DateTime.now;
    await testEnde(tmp);
  });

  void spaeter(Duration d) => t = t.add(d);

  group('times of day', () {
    test('four parts without clock times', () {
      expect(Nutzung.fensterVon(DateTime(2026, 10, 23, 11, 59)), 'morgens');
      expect(Nutzung.fensterVon(DateTime(2026, 10, 23, 12)), 'mittags');
      expect(Nutzung.fensterVon(DateTime(2026, 10, 23, 14)), 'nachmittags');
      expect(Nutzung.fensterVon(DateTime(2026, 10, 23, 18)), 'abends');
    });

    test('a time over a border is split, also over midnight', () {
      expect(
          Nutzung.aufteilen(
              DateTime(2026, 10, 23, 11, 50), DateTime(2026, 10, 23, 12, 5)),
          [('2026-10-23', 'morgens', 600), ('2026-10-23', 'mittags', 300)]);
      expect(
          Nutzung.aufteilen(
              DateTime(2026, 10, 23, 23, 59), DateTime(2026, 10, 24, 0, 1)),
          [('2026-10-23', 'abends', 60), ('2026-10-24', 'morgens', 60)]);
      expect(Nutzung.aufteilen(t, t), isEmpty);
    });

    test('ISO weeks', () {
      expect(Nutzung.woche(DateTime(2026, 10, 23)), '2026-W43');
      expect(Nutzung.woche(DateTime(2026, 1, 1)), '2026-W01');
      expect(Nutzung.woche(DateTime(2027, 1, 1)), '2026-W53');
    });
  });

  group('clock', () {
    test('learning goes into the use and the minutes of the child; playing '
        'only into the use', () async {
      final lernen = Nutzungsuhr(Nutzung.rechnen);
      final spiel = Nutzungsuhr(Nutzung.spiel);
      spaeter(const Duration(minutes: 3));
      await lernen.ende();
      await spiel.ende();
      final n = await Ablage.nutzung();
      expect({for (final z in n) z.art: (z.fenster, z.sekunden)},
          {'rechnen': ('morgens', 180), 'spiel': ('morgens', 180)});
      expect((await Ablage.uebungstage()).single.sekunden, 180);
    });

    test('at most 15 minutes after the last input', () async {
      final uhr = Nutzungsuhr(Nutzung.karteikarten);
      spaeter(const Duration(minutes: 5));
      Eingabe.jetzt();
      spaeter(const Duration(minutes: 40)); // lying unused
      expect(uhr.sekunden, 20 * 60);
      Eingabe.jetzt(); // back: counts again from now
      spaeter(const Duration(minutes: 2));
      await uhr.ende();
      expect((await Ablage.uebungstage()).single.sekunden, 22 * 60);
    });

    test('a long round with input all the time counts fully', () async {
      final uhr = Nutzungsuhr(Nutzung.schreiben);
      for (var i = 0; i < 4; i++) {
        spaeter(const Duration(minutes: 10));
        Eingabe.jetzt();
      }
      await uhr.ende();
      expect((await Ablage.uebungstage()).single.sekunden, 40 * 60);
    });

    test('written when the app goes to the background', () async {
      final uhr = Nutzungsuhr(Nutzung.pruefen);
      spaeter(const Duration(minutes: 1));
      binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await pumpEventQueue();
      expect((await Ablage.nutzung()).single.sekunden, 60);
      binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      spaeter(const Duration(minutes: 1));
      await uhr.ende();
      expect((await Ablage.nutzung()).single.sekunden, 120);
    });

    test('by hand (a video): only while it plays', () async {
      final uhr = Nutzungsuhr(Nutzung.video, laeuft: false);
      spaeter(const Duration(minutes: 1));
      uhr.start();
      spaeter(const Duration(seconds: 45));
      uhr.stop();
      spaeter(const Duration(minutes: 1));
      await uhr.ende();
      expect(uhr.sekunden, 45);
    });

    test('the browser preview writes nothing', () async {
      Vorschau.aktuell = const Vorschau('/konto/vorschau/e/1/');
      addTearDown(() => Vorschau.aktuell = null);
      final uhr = Nutzungsuhr(Nutzung.karteikarten);
      spaeter(const Duration(minutes: 5));
      await uhr.ende();
      expect(VideoZaehler.oeffnen(), isNull);
      Vorschau.aktuell = null;
      expect(await Ablage.nutzung(), isEmpty);
      expect(await Ablage.uebungstage(), isEmpty);
    });
  });

  group('sessions', () {
    test('a break under 2 minutes is the same session', () async {
      final s = Sitzungen();
      await s.vorne(t);
      spaeter(const Duration(minutes: 10));
      await s.weg(t);
      spaeter(const Duration(minutes: 1));
      await s.vorne(t);
      spaeter(const Duration(minutes: 5));
      await s.weg(t);
      spaeter(const Duration(minutes: 30));
      await s.vorne(t); // new session
      spaeter(const Duration(minutes: 3));
      await s.weg(t);
      final tag = (await Ablage.sitzungen()).single;
      expect((tag.anzahl, tag.sekunden, tag.laengste), (2, 18 * 60, 15 * 60));
    });
  });

  group('videos', () {
    test('opened, watched, seconds per day', () async {
      final z = VideoZaehler.oeffnen()!;
      await pumpEventQueue();
      await z.ende(sekunden: 70, angesehen: true);
      await z.ende(sekunden: 70, angesehen: true); // once only
      final z2 = VideoZaehler.oeffnen()!;
      await z2.ende(sekunden: 10, angesehen: false);
      final v = (await Ablage.videoTage()).single;
      expect((v.geoeffnet, v.angesehen, v.sekunden), (2, 1, 80));
    });
  });

  test('the first day a card becomes "sicher" is kept', () async {
    Lernhilfe.aktiv = true;
    final tage = [
      DateTime(2026, 10, 1, 9),
      DateTime(2026, 10, 2, 9), // box 3: sicher
      DateTime(2026, 10, 5, 9), // higher: the first day stays
    ];
    for (final d in tage) {
      await Wortkasten.antwort(_a, true, jetzt: d);
    }
    expect(await Ablage.sicherSeit('2026-10-02'), 1);
    expect(await Ablage.sicherSeit('2026-10-03'), 0);
  });

  test('after 12 weeks only minutes per week and kind stay', () async {
    await Ablage.nutzungAddieren(Nutzung.karteikarten, [
      ('2026-07-01', 'morgens', 60),
      ('2026-07-02', 'abends', 120),
      ('2026-10-20', 'morgens', 30),
    ]);
    await Ablage.sitzungNeu('2026-07-01');
    await Ablage.videoGeoeffnet('2026-07-01');
    await Nutzung.verdichten();
    expect([for (final z in await Ablage.nutzung()) z.tag], ['2026-10-20']);
    expect(await Ablage.nutzungWochen(),
        {('2026-W27', Nutzung.karteikarten): 180});
    expect(await Ablage.sitzungen(), isEmpty);
    expect(await Ablage.videoTage(), isEmpty);
    // once a day
    await Ablage.nutzungAddieren(
        Nutzung.spiel, [('2026-07-03', 'morgens', 10)]);
    await Nutzung.verdichten();
    expect((await Ablage.nutzung()).length, 2);
  });

  test('"Statistik löschen" removes all of it', () async {
    await Ablage.nutzungAddieren(
        Nutzung.spiel, [('2026-10-20', 'morgens', 30)]);
    await Ablage.nutzungVerdichten('2026-10-21');
    await Ablage.nutzungAddieren(
        Nutzung.spiel, [('2026-10-22', 'morgens', 30)]);
    await Ablage.sitzungNeu('2026-10-22');
    await Ablage.videoGeoeffnet('2026-10-22');
    await Ablage.sicherErreicht(_a, '2026-10-22');
    await Ablage.statistikLoeschen();
    expect(await Ablage.nutzung(), isEmpty);
    expect(await Ablage.nutzungWochen(), isEmpty);
    expect(await Ablage.sitzungen(), isEmpty);
    expect(await Ablage.videoTage(), isEmpty);
    expect(await Ablage.sicherSeit('2000-01-01'), 0);
  });

  test('upgrade from version 3: rewards stay, as stamp rules', () async {
    await Ablage.schliessen();
    final datei = p.join(tmp.path, 'v3.sqlite');
    final v3 = await databaseFactoryFfi.openDatabase(datei,
        options: OpenDatabaseOptions(
            version: 3,
            onCreate: (db, _) => Ablage.aufruestenFuerTests(db, 0, 3)));
    await v3.insert('belohnung', {'stempel': 5, 'text': 'Eis', 'eingeloest': 1});
    await v3.insert(
        'uebungstag', {'tag': '2026-10-20', 'sekunden': 300, 'antworten': 4});
    await v3.close();
    Ablage.pfadFuerTests = datei;
    final b = (await Ablage.belohnungen()).single;
    expect((b.stempel, b.text, b.eingeloest), (5, 'Eis', true));
    final roh = (await (await Ablage.db).query('belohnung')).single;
    expect((roh['art'], roh['wert'], roh['wochen']), ('stempel', 5, 1));
    expect((await Ablage.uebungstage()).single.sekunden, 300);
    expect(await Ablage.nutzung(), isEmpty);
  });
}
