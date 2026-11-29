import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/daten/gliederung.dart';
import 'package:heftpilot/daten/inhalt.dart';
import 'package:heftpilot/daten/listendatei.dart';
import 'package:heftpilot/utilities/inhalte.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:path/path.dart' as p;

import 'hilfen.dart';

const _klasse = '5c';

/// A list file as the server writes it from format 2 on.
String _datei(String titel, String art, Map<String, Object?> ort,
        {List<(String, String)> woerter = const [],
        String richtung = 'hin',
        String dok = 'englisch/s1'}) =>
    jsonEncode({
      'title': titel,
      'art': art,
      'ort': ort,
      'words': [
        for (final (w, d) in woerter)
          {
            'word': w,
            'definition': d,
            'dokument': dok,
            'schluessel': w,
            'richtung': richtung,
          },
      ],
      'subsets': [
        {'from': 0, 'to': woerter.length - 1, 'dokument': dok, 'titel': 'S. 1'},
      ],
    });

void main() {
  wegTests();
  late Directory tmp;
  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('heftpilot_gliederung');
    await testUmgebung(tmp);
  });
  tearDown(() => testEnde(tmp));

  group('outline', () {
    Liste l(int nr, String paket, int? heft, String? thema, int? reihe,
            {List<String> dok = const []}) =>
        Liste(
            nr: nr,
            schluessel: 'k$nr',
            titel: 'L$nr',
            paket: paket,
            heft: heft,
            thema: thema,
            reihenfolge: reihe,
            dokumente: dok);

    test('subjects, exercise books and topics follow the catalogue order', () {
      final fach = gliederungBauen(
        listen: [
          l(1, 'englisch', 2, 't2', 2),
          l(2, 'englisch', 2, 't2', 1),
          l(3, 'englisch', 1, 't1', 1),
          l(4, 'englisch', 2, null, 1),
          l(5, 'mathe', null, null, null),
          l(6, '', null, null, null),
        ],
        fachTitel: {'englisch': 'Englisch', 'mathe': 'Mathe'},
        hefte: const [
          Heft('englisch', 1, 'Vokabelheft', 'seite'),
          Heft('englisch', 2, 'Schulheft', 'datum'),
        ],
        themen: const [
          Thema('englisch', 't1', 1, '1', 'Unit 1', '1 Unit 1'),
          Thema('englisch', 't2', 2, '1', 'Unit 1', '1 Unit 1'),
        ],
      );
      expect([for (final f in fach) f.titel],
          ['Englisch', 'Mathematik', 'Eigene Listen']);
      final e = fach.first;
      expect([for (final h in e.hefte) h.name], ['Vokabelheft', 'Schulheft']);
      final schulheft = e.hefte[1];
      // topic first, "ohne Thema" last; lists by their order in the topic
      expect([for (final t in schulheft.themen) t.name], ['1 Unit 1', 'Ohne Thema']);
      expect([for (final x in schulheft.themen.first.listen) x.nr], [2, 1]);
      // lists without a place sit under "Ohne Heft"
      expect(fach[1].hefte.single.name, 'Ohne Heft');
    });

    test('levels with one child can be left out', () {
      final fach = gliederungBauen(
        listen: [l(1, 'mathe', 1, 't', 1), l(2, 'mathe', 1, 't', 2)],
        fachTitel: {'mathe': 'Mathe'},
        hefte: const [Heft('mathe', 1, 'Heft', 'datum')],
        themen: const [Thema('mathe', 't', 1, '1', 'Brüche', '1 Brüche')],
      ).single;
      expect(fach.heftEbeneWeg, isTrue);
      expect(fach.hefte.single.themenEbeneWeg, isTrue);
    });

    test('hidden exercise books are left out and counted', () {
      final fach = gliederungBauen(
        listen: [l(1, 'e', 1, null, 1), l(2, 'e', 2, null, 1)],
        fachTitel: {'e': 'E'},
        hefte: const [Heft('e', 1, 'A', 'seite'), Heft('e', 2, 'B', 'datum')],
        themen: const [],
        ausgeblendet: {heftSchluessel('e', 1)},
      ).single;
      expect([for (final h in fach.hefte) h.name], ['B']);
      expect(fach.ausgeblendet, 1);
    });
  });

  group('highlights', () {
    test('run until the end day and say how long', () {
      const h = Hervorhebung('h', 'Schulaufgabe', '2026-10-22', [], []);
      expect(h.aktivAm(DateTime(2026, 10, 22, 23)), isTrue);
      expect(h.aktivAm(DateTime(2026, 10, 23)), isFalse);
      expect(h.restText(DateTime(2026, 10, 22)), 'heute');
      expect(h.restText(DateTime(2026, 10, 21)), 'morgen');
      expect(h.restText(DateTime(2026, 10, 17)), 'noch 5 Tage');
    });

    test('point at topics and single entries', () {
      const h = Hervorhebung('h', 'A', '2026-10-22', ['t1'], ['g/x']);
      final listen = [
        const Liste(nr: 1, schluessel: 'a', titel: 'a', thema: 't1'),
        const Liste(nr: 2, schluessel: 'b', titel: 'b', dokumente: ['g/x']),
        const Liste(nr: 3, schluessel: 'c', titel: 'c', thema: 't2'),
      ];
      expect([for (final x in h.listen(listen)) x.nr], [1, 2]);
    });

    test('"Neu" ends after two weeks', () {
      final seit = DateTime(2026, 10, 1).toIso8601String();
      expect(neuAktiv(seit, DateTime(2026, 10, 14)), isTrue);
      expect(neuAktiv(seit, DateTime(2026, 10, 16)), isFalse);
    });
  });

  group('reading the catalogue and the lists', () {
    test('format 2 catalogue with outline and highlights', () {
      final k = Katalog.fromJson({
        'format': 2,
        'jahrgang': 5,
        'hervorgehoben': [
          {
            'id': 'h1',
            'anlass': 'Schulaufgabe',
            'bis': '2026-10-22',
            'themen': ['t1'],
            'dokumente': ['e/x']
          }
        ],
        'pakete': [
          {
            'id': 'englisch',
            'titel': 'Englisch',
            'version': 'v',
            'datei': 'pakete/englisch.zip',
            'hefte': [
              {'nummer': 1, 'name': 'Vokabelheft', 'ordnung': 'seite'}
            ],
            'themen': [
              {'id': 't1', 'heft': 1, 'nummer': '1', 'name': 'Unit 1', 'anzeige': '1 Unit 1'}
            ],
          }
        ],
      });
      expect(k.jahrgang, 5);
      expect(k.hervorgehoben.single.themen, ['t1']);
      final p = k.pakete.single;
      expect(p.format, 2);
      expect(p.hefte.single.anzeige, 'Vokabelheft');
      expect(p.themen.single.text, '1 Unit 1');
    });

    test('an old catalogue (no format) still reads', () {
      final k = Katalog.fromJson({
        'pakete': [
          {'id': 'e', 'version': 'v', 'datei': 'pakete/e.zip'}
        ]
      });
      expect(k.format, 1);
      expect(k.pakete.single.hefte, isEmpty);
    });

    test('a list carries kind and place; one without stays valid', () {
      final e = listeLesen(_datei('Englisch → Deutsch: 1 Unit 1', 'vokabeln',
          {'heft': 1, 'thema': 't1', 'reihenfolge': 4, 'heftseite': 7},
          woerter: [('cat', 'Katze')]));
      expect(e.art, ListenArt.vokabeln);
      expect((e.heft, e.thema, e.reihenfolge, e.heftseite), (1, 't1', 4, 7));
      expect(e.dokumente, ['englisch/s1']);
      final alt = listeLesen('{"title": "x", "words": []}');
      expect(alt.art, isNull);
      expect(alt.heft, isNull);
    });

    test('multiple choice card: the right answers are its answers', () {
      final e = listeLesen(jsonEncode({
        'title': 'Biologie',
        'words': [
          {
            'word': 'Verdauung?',
            'definition': 'Mund, Magen',
            'richtig': ['Mund', 'Magen'],
            'falsch': ['Lunge'],
            'dokument': 'bio/x',
            'schluessel': 'v',
          }
        ]
      }));
      final k = e.karten.single;
      expect(k.mehrfach, isTrue);
      expect(k.richtig, ['Mund', 'Magen']);
      expect(k.antworten, ['Mund', 'Magen']);
      expect(k.falsch, ['Lunge']);
    });
  });

  group('database', () {
    const gl = PaketGliederung('Englisch', [
      Heft('englisch', 1, 'Vokabelheft', 'seite')
    ], [
      Thema('englisch', 't1', 1, '1', 'Unit 1', '1 Unit 1'),
    ]);

    Future<void> laden(List<ListenEntwurf> e) =>
        Ablage.uebernehmen(e, paket: 'englisch', gliederung: gl);

    ListenEntwurf liste(String titel, String dok, {String art = 'eintrag'}) =>
        listeLesen(
            _datei(titel, art, {'heft': 1, 'thema': 't1', 'reihenfolge': 1},
                woerter: [('a', 'b'), ('c', 'd'), ('e', 'f')], dok: dok),
            klasse: _klasse);

    test('outline and places are stored and read back', () async {
      await laden([liste('Englisch: A', 'englisch/a')]);
      final l = (await Ablage.listen()).single;
      expect((l.art, l.heft, l.thema, l.reihenfolge),
          (ListenArt.eintrag, 1, 't1', 1));
      expect(l.dokumente, ['englisch/a']);
      expect(await Ablage.faecher(), {'englisch': 'Englisch'});
      expect((await Ablage.hefte()).single.anzeige, 'Vokabelheft');
      expect((await Ablage.themen()).single.text, '1 Unit 1');
    });

    test('a new list in a known package is "Neu" until it is opened', () async {
      await laden([liste('Englisch: A', 'englisch/a')]);
      expect(await Ablage.neuSchluessel(), isEmpty); // first load: nothing new
      await laden([
        liste('Englisch: A', 'englisch/a'),
        liste('Englisch: B', 'englisch/b'),
      ]);
      final neu = await Ablage.neuSchluessel();
      expect(neu, {'$_klasse|englisch/b'});
      await Ablage.neuLoeschen('$_klasse|englisch/b');
      expect(await Ablage.neuSchluessel(), isEmpty);
    });

    test('"Neu" marks expire', () async {
      await laden([liste('Englisch: A', 'englisch/a')]);
      await laden([
        liste('Englisch: A', 'englisch/a'),
        liste('Englisch: B', 'englisch/b'),
      ]);
      final spaeter = DateTime.now().add(const Duration(days: 15));
      expect(await Ablage.neuSchluessel(jetzt: spaeter), isEmpty);
    });

    test('highlights are replaced, exercise books can be hidden', () async {
      await Ablage.hervorhebungenErsetzen(
          [const Hervorhebung('h1', 'A', '2026-10-22', ['t1'], [])]);
      await Ablage.hervorhebungenErsetzen(
          [const Hervorhebung('h2', 'B', '2026-10-30', [], ['x'])]);
      expect([for (final h in await Ablage.hervorhebungen()) h.id], ['h2']);
      await Ablage.heftAusblenden('englisch', 1, true);
      expect(await Ablage.ausgeblendet(), {heftSchluessel('englisch', 1)});
      await Ablage.heftAusblenden('englisch', 1, false);
      expect(await Ablage.ausgeblendet(), isEmpty);
    });

    test('a package that is gone from the catalogue loses its lists',
        () async {
      await laden([liste('Englisch: A', 'englisch/a')]);
      await Ablage.uebernehmen([listeLesen('{"title":"Eigene"}')]); // by hand
      await Inhalte.abgleichen(const Katalog(2, 5, [], [
        Paket(
            id: 'mathe',
            titel: 'Mathe',
            version: 'v',
            stand: '',
            datei: '',
            groesse: 0,
            sha256: '',
            inhalt: []),
      ]));
      final rest = await Ablage.listen();
      expect(rest.single.titel, 'Eigene'); // the hand-loaded list stays
      expect(await Ablage.faecher(), isEmpty);
      expect(await Inhalte.jahrgang(), 5);
    });

    test('an empty catalogue does not wipe the device', () async {
      await laden([liste('Englisch: A', 'englisch/a')]);
      await Inhalte.abgleichen(const Katalog(2, null, [], []));
      expect(await Ablage.listen(), hasLength(1));
    });

    test('hand-loaded lists get no outline and no "Neu"', () async {
      await Ablage.uebernehmen([listeLesen('{"title":"Eigene"}')]);
      await Ablage.uebernehmen([listeLesen('{"title":"Eigene"}')]);
      expect(await Ablage.neuSchluessel(), isEmpty);
    });
  });

  group('change to vocabulary lists per topic', () {
    test('stars of the old list and its pages go to the new lists', () async {
      // old format: one list per direction, no kind
      final alt = listeLesen(
          jsonEncode({
            'title': 'Englisch → Deutsch',
            'words': [
              for (final (i, d) in ['englisch/s1', 'englisch/s2'].indexed)
                {
                  'word': 'w$i',
                  'definition': 'x',
                  'dokument': d,
                  'schluessel': 'w$i',
                  'richtung': 'hin'
                }
            ],
            'subsets': [
              {'from': 0, 'to': 0, 'dokument': 'englisch/s1', 'titel': 'S. 1'},
              {'from': 1, 'to': 1, 'dokument': 'englisch/s2', 'titel': 'S. 2'},
            ],
          }),
          klasse: _klasse);
      await Ablage.uebernehmen([alt], paket: 'englisch');
      await Ablage.sternHinzu('${alt.schluessel}#englisch/s2');
      await Ablage.sternHinzu(alt.schluessel);
      await Ablage.favoritSetzen(alt.schluessel, true);

      ListenEntwurf neu(String dok, int thema) => listeLesen(
          _datei('Englisch → Deutsch: Unit $thema', 'vokabeln',
              {'heft': 1, 'thema': 't$thema', 'reihenfolge': thema},
              woerter: [('w$thema', 'x')], dok: dok),
          klasse: _klasse);
      final t1 = neu('englisch/s1', 1), t2 = neu('englisch/s2', 2);
      await Ablage.uebernehmen([t1, t2], paket: 'englisch');

      final sterne = await Ablage.sterne();
      expect(sterne, contains('${t2.schluessel}#englisch/s2')); // its page
      // (the first new list keeps the key of the old one, so the old star of
      // page 2 stays under it; no page of that list uses it)
      expect(sterne, containsAll([t1.schluessel, t2.schluessel])); // whole list
      expect(await Ablage.neuSchluessel(), isEmpty); // update is not "Neu"
      // the pinned old list pins the first new list of its direction only
      expect(await Ablage.favoriten(), {t1.schluessel});
    });

    test('a pinned old list pins the first new list in outline order',
        () async {
      final alt = listeLesen(
          jsonEncode({
            'title': 'Englisch → Deutsch',
            'words': [
              for (final d in ['englisch/s1', 'englisch/s2'])
                {
                  'word': d,
                  'definition': 'x',
                  'dokument': d,
                  'schluessel': d,
                  'richtung': 'hin'
                }
            ],
          }),
          klasse: _klasse);
      await Ablage.uebernehmen([alt], paket: 'englisch');
      await Ablage.favoritSetzen(alt.schluessel, true);
      await Ablage.favoritSetzen('$_klasse|anderes', true);

      ListenEntwurf neu(String dok, String thema, int reihe) => listeLesen(
          _datei('Englisch → Deutsch: $thema', 'vokabeln',
              {'heft': 1, 'thema': thema, 'reihenfolge': reihe},
              woerter: [(dok, 'x')], dok: dok),
          klasse: _klasse);
      // the old key belongs to the list of topic "b", which comes second
      final b = neu('englisch/s1', 'tb', 1), a = neu('englisch/s2', 'ta', 1);
      await Ablage.uebernehmen([b, a], paket: 'englisch',
          gliederung: const PaketGliederung('Englisch', [
            Heft('englisch', 1, 'Vokabelheft', 'seite')
          ], [
            Thema('englisch', 'ta', 1, '1', 'A', '1 A'),
            Thema('englisch', 'tb', 1, '2', 'B', '2 B'),
          ]));
      expect(await Ablage.favoriten(), {a.schluessel, '$_klasse|anderes'});
    });

    test('later loads do not transfer again', () async {
      ListenEntwurf neu(String dok, int thema) => listeLesen(
          _datei('Englisch → Deutsch: Unit $thema', 'vokabeln',
              {'heft': 1, 'thema': 't$thema', 'reihenfolge': thema},
              woerter: [('w$thema', 'x')], dok: dok),
          klasse: _klasse);
      final t1 = neu('englisch/s1', 1), t2 = neu('englisch/s2', 2);
      await Ablage.uebernehmen([t1, t2], paket: 'englisch');
      await Ablage.sternHinzu(t1.schluessel);
      await Ablage.uebernehmen([t1, t2], paket: 'englisch');
      expect(await Ablage.sterne(), {t1.schluessel});
    });
  });

  test('upgrade from database version 1 loses nothing', () async {
    await Ablage.schliessen();
    final datei = p.join(tmp.path, 'v1.sqlite');
    final v1 = await databaseFactoryFfi.openDatabase(datei,
        options: OpenDatabaseOptions(
            version: 1,
            onCreate: (db, _) => Ablage.aufruestenFuerTests(db, 0, 1)));
    await v1.insert('liste', {
      'schluessel': '5c|englisch/a',
      'titel': 'Englisch: A',
      'paket': 'englisch',
      'klasse': '5c',
      'geladen': 1,
    });
    await v1.insert('karte', {
      'liste': 1,
      'pos': 0,
      'frage': 'f',
      'antworten': '["a"]',
      'luecken': '[]',
      'falsch': '[]',
      'dokument': 'englisch/a',
      'schluessel': 'f',
    });
    await v1.insert('lernstand', {
      'klasse': '5c',
      'dokument': 'englisch/a',
      'schluessel': 'f',
      'richtung': '',
      'fach': 3,
      'zuletzt': '2026-10-01T10:00:00',
    });
    await v1.insert('stempel', {
      'schluessel': '5c|englisch/a',
      'kapitel': 'K',
      'stadt': 'Rom',
      'flagge': 'IT',
      'datum': '2026-10-01T10:00:00',
      'folge': 1,
    });
    await v1.insert('stern', {'schluessel': 's', 'datum': '2026-10-01'});
    await v1.insert('favorit', {'schluessel': '5c|englisch/a'});
    await v1.close();

    Ablage.pfadFuerTests = datei;
    final l = (await Ablage.listen()).single;
    expect(l.titel, 'Englisch: A');
    expect(l.art, isNull); // no place until the package is loaded again
    expect(await Ablage.listenOhneOrt('englisch'), isTrue);
    expect((await Ablage.karten(l.nr)).single.richtig, isEmpty);
    expect((await Ablage.lernstaende()).values.single.$1, 3);
    expect((await Ablage.stempel()).single.stadt, 'Rom');
    expect(await Ablage.sterne(), {'s'});
    expect(await Ablage.favoriten(), {'5c|englisch/a'});
    // the new tables are there and empty
    expect(await Ablage.hefte(), isEmpty);
    expect(await Ablage.neuSchluessel(), isEmpty);
    expect(await Ablage.hervorhebungen(), isEmpty);
    // version 3 (statistics): there and empty, and the app can count
    expect(await Ablage.zaehler(), isEmpty);
    expect(await Ablage.uebungstage(), isEmpty);
    await Ablage.zeitAddieren('2026-10-16', 30);
    expect((await Ablage.uebungstage()).single.sekunden, 30);
    await Ablage.statistikLoeschen();
    // deleting the statistics leaves everything the child achieved
    expect(await Ablage.sterne(), {'s'});
    expect((await Ablage.stempel()).single.stadt, 'Rom');
  });

  test('a package loaded before the outline is loaded again', () async {
    const gl = PaketGliederung('Englisch', [], []);
    await Ablage.uebernehmen([listeLesen('{"title":"Englisch: A"}')],
        paket: 'englisch');
    const p1 = Paket(
        id: 'englisch',
        titel: 'Englisch',
        version: 'v',
        stand: '',
        datei: '',
        groesse: 0,
        sha256: '',
        inhalt: ['Englisch: A'],
        format: 1);
    final p2 = Paket(
        id: p1.id,
        titel: p1.titel,
        version: p1.version,
        stand: '',
        datei: '',
        groesse: 0,
        sha256: '',
        inhalt: p1.inhalt,
        format: 2);
    expect(await Inhalte.mussNachgeladen(p1), isFalse); // old server: leave it
    expect(await Inhalte.mussNachgeladen(p2), isTrue);
    await Ablage.uebernehmen(
        [listeLesen(_datei('Englisch: A', 'eintrag', {'heft': 1}))],
        paket: 'englisch', gliederung: gl);
    expect(await Inhalte.mussNachgeladen(p2), isFalse);
  });
}

void wegTests() {
  group('opened rows', () {
    const a = Liste(
        nr: 1, schluessel: 'a', titel: 'a', paket: 'e', heft: 1, thema: 't1', datum: '2026-10-01');
    const b = Liste(
        nr: 2, schluessel: 'b', titel: 'b', paket: 'e', heft: 2, thema: 't2', datum: '2026-10-05');
    const c = Liste(nr: 3, schluessel: 'c', titel: 'c', paket: 'e', heft: 2, thema: 't2');
    final faecher = gliederungBauen(
      listen: [a, b, c],
      fachTitel: {'e': 'E'},
      hefte: const [Heft('e', 1, 'A', 'seite'), Heft('e', 2, 'B', 'datum')],
      themen: const [
        Thema('e', 't1', 1, '1', 'X', '1 X'),
        Thema('e', 't2', 2, '1', 'Y', '1 Y'),
      ],
    );

    test('the way to a list names subject, book and topic', () {
      expect(wegZu(faecher, b), {'f:e', 'h:e:2', 't:e:2:t2'});
      expect(wegZu(faecher, const Liste(nr: 9, schluessel: 'z', titel: 'z')), isEmpty);
    });

    test('the newest list has the latest date, lists without date lose', () {
      expect(neuesteListe([a, b, c])!.nr, 2);
      expect(neuesteListe([a, c])!.nr, 1);
      expect(neuesteListe([c, const Liste(nr: 4, schluessel: 'd', titel: 'd')])!.nr, 4);
      expect(neuesteListe([]), isNull);
    });
  });
}
