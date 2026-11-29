import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/daten/inhalt.dart';
import 'package:heftpilot/utilities/elternkonto.dart';
import 'package:heftpilot/utilities/inhalte.dart';
import 'package:heftpilot/utilities/probe.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'hilfen.dart';

const _zugang = ServerZugang(
    'https://example.org/heftpilot/2026-27-5c', '5c-2026', 'geheim');
const _basis = 'https://example.org/api/v1/klassen/5c/entwuerfe/abc-123/';

Uri _link(
        {String basis = _basis,
        String entwurf = 'abc-123',
        String klasse = '5c'}) =>
    Uri(scheme: 'heftpilot', host: 'probe', queryParameters: {
      'basis': basis,
      'entwurf': entwurf,
      'klasse': klasse,
    });

void main() {
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('heftpilot_probe');
    await testUmgebung(tmp);
    Inhalte.zugangFuerTests = () => _zugang;
  });

  tearDown(() async {
    await testEnde(tmp);
    Inhalte.zugangFuerTests = null;
  });

  group('the link', () {
    test('a good link is taken', () {
      final l = probeAusLink(_link())!;
      expect(l.entwurf, 'abc-123');
      expect(l.klasse, '5c');
      expect('${l.basis}', _basis);
      expect('${l.stand}',
          'https://example.org/api/v1/klassen/5c/entwuerfe/stand');
    });

    test('anything else is not', () {
      expect(probeAusLink(Uri.parse('heftpilot://verbinden?x=1')), isNull);
      expect(
          probeAusLink(_link(
              basis: 'http://example.org/api/v1/klassen/5c/entwuerfe/abc-123/')),
          isNull);
      expect(
          probeAusLink(_link(
              basis: 'https://example.org/api/v1/klassen/5d/entwuerfe/abc-123/')),
          isNull);
      expect(probeAusLink(_link(basis: 'https://example.org/andere/pfade/')),
          isNull);
      expect(probeAusLink(_link(entwurf: 'abc/../x')), isNull);
      expect(probeAusLink(_link(klasse: '')), isNull);
      expect(probeAusLink(Uri.parse('heftpilot://probe')), isNull);
    });

    test('the account page hands it to the app instead of the system', () {
      final start = Uri.parse('https://example.org/konto/');
      expect(Elternkonto.ziel('${_link()}', start: start, hauptseite: true),
          KontoZiel.probe);
      expect(
          Elternkonto.ziel('heftpilot://probe?basis=x',
              start: start, hauptseite: true),
          KontoZiel.nichts);
    });
  });

  group('the answer of a card with gaps', () {
    test('the gap words get their brackets back', () {
      const k = Karte(
          frage: 'Wo?',
          antworten: ['Die Sonne scheint hell'],
          luecken: ['Sonne', 'hell']);
      expect(Probe.antwortMitLuecken(k), 'Die [Sonne] scheint [hell]');
      expect(Probe.antwortMitLuecken(const Karte(frage: 'x', antworten: ['a', 'b'])), 'a\nb');
      expect(
          Probe.antwortMitLuecken(const Karte(
              frage: 'x', antworten: ['a', 'b'], richtig: ['a', 'b'], falsch: ['c'])),
          'a\nb');
    });

    test('the draft of a package', () {
      expect(Probe.entwurfAusPaket('probe-abc-123.mathe'), 'abc-123');
      expect(Probe.entwurfAusPaket('mathe'), isNull);
      expect(Probe.entwurfAusPaket(null), isNull);
    });
  });

  group('drafts are kept apart', () {
    final liste = File('test/fixtures/definition_format.json').readAsBytesSync();
    late List<int> zip;

    String katalog({String geaendert = 't1'}) => jsonEncode({
          'pakete': [
            {
              'id': 'englisch',
              'titel': 'Englisch',
              'version': 'v1',
              'stand': '2026-11-27',
              'datei': 'pakete/englisch.zip',
              'groesse': 3,
              'sha256': sha256.convert(zip).toString(),
              'inhalt': ['x'],
            }
          ],
          'probe': {
            'entwurf': 'abc-123',
            'pfad': 'englisch/unit-1.md',
            'titel': 'Unit 1 (Entwurf)',
            'geaendert': geaendert,
            'karten': {
              'k1': {
                'frage': 'Wo scheint was?',
                'antwort': 'Die [Sonne] scheint',
                'richtig': <String>[],
                'falsch': ['Mond'],
              },
              'k2': {
                'frage': 'Welche?',
                'antwort': null,
                'richtig': ['a', 'b'],
                'falsch': ['c'],
              },
            },
          },
        });

    setUp(() {
      final a = Archive()..addFile(ArchiveFile('1.json', liste.length, liste));
      zip = ZipEncoder().encodeBytes(a);
    });

    http.Response antwort(http.Request r,
        {String stand = 'offen', String geaendert = 't1'}) {
      expect(r.headers['Authorization'], startsWith('Basic '));
      if (r.url.path.endsWith('katalog.json')) {
        return http.Response(katalog(geaendert: geaendert), 200);
      }
      if (r.url.path.endsWith('.zip')) return http.Response.bytes(zip, 200);
      if (r.url.path.endsWith('/stand')) {
        return http.Response(
            jsonEncode({
              'abc-123': {'stand': stand, 'geaendert': geaendert}
            }),
            200);
      }
      return http.Response('', 404);
    }

    test('a draft is loaded, kept apart from the lists of the class', () async {
      Inhalte.client = MockClient((r) async => antwort(r));
      final e = await Probe.laden(probeAusLink(_link())!);
      expect(e.titel, 'Unit 1 (Entwurf)');
      // the children's lists, packages and statistics do not see it
      expect(await Ablage.listen(), isEmpty);
      expect(await Ablage.pakete(), isEmpty);
      final p = await Ablage.probeListen();
      expect(p.length, 1);
      expect(p.single.istProbe, isTrue);
      expect(p.single.klasse, '2026-27-5c'); // progress keys of the real class
      expect((await Probe.eintraege()).single.entwurf, 'abc-123');
      // the cards as written, with the brackets of the gaps, are remembered
      final k = (await Probe.eintraege()).single.karten;
      expect(k['k1']!.antwort, 'Die [Sonne] scheint');
      expect(k['k1']!.falsch, ['Mond']);
      expect(k['k2']!.mehrfach, isTrue);
      expect(k['k2']!.richtig, ['a', 'b']);
      // a second time replaces, no copy
      await Probe.laden(probeAusLink(_link())!);
      expect((await Ablage.probeListen()).length, 1);
    });

    test('only the draft is tried out, not the rest of its subject package',
        () async {
      String liste(String titel, String dok) => jsonEncode({
            'title': titel,
            'words': [
              {
                'word': 'Frage $titel',
                'definition': 'Antwort',
                'dokument': dok,
                'schluessel': 'k-$titel',
              }
            ],
          });
      final a = Archive()
        ..addFile(ArchiveFile('1.json', 6, utf8.encode(liste('Zahlenstrahl', 'mathe/2026-11-03-zahlenstrahl'))))
        ..addFile(ArchiveFile('2.json', 6, utf8.encode(liste('Multiplikation', 'mathe/2026-11-24-multiplikation'))))
        ..addFile(ArchiveFile('3.json', 6, utf8.encode(liste('Runden', 'mathe/2026-11-10-runden'))));
      final paket = ZipEncoder().encodeBytes(a);
      Inhalte.client = MockClient((r) async {
        if (r.url.path.endsWith('katalog.json')) {
          return http.Response(
              jsonEncode({
                'pakete': [
                  {
                    'id': 'mathe',
                    'titel': 'Mathematik',
                    'version': 'v1',
                    'stand': '2026-11-27',
                    'datei': 'pakete/mathe.zip',
                    'groesse': 3,
                    'sha256': sha256.convert(paket).toString(),
                    'inhalt': ['x'],
                  }
                ],
                'probe': {
                  'entwurf': 'abc-123',
                  'pfad': 'mathe/2026-11-24-multiplikation.md',
                  'titel': 'Multiplikation',
                  'geaendert': 't1',
                },
                'vorschau': {'eintrag': 'mathe/2026-11-24-multiplikation'},
              }),
              200);
        }
        return http.Response.bytes(paket, 200);
      });
      await Probe.laden(probeAusLink(_link())!);
      final p = await Ablage.probeListen();
      expect(p.map((l) => l.titel), ['Multiplikation']);
    });

    test('changing a card goes to the server and loads the draft again',
        () async {
      Inhalte.client = MockClient((r) async => antwort(r));
      final e = await Probe.laden(probeAusLink(_link())!);
      Uri? gepostet;
      Map<String, dynamic>? koerper;
      Inhalte.client = MockClient((r) async {
        if (r.method == 'POST') {
          gepostet = r.url;
          koerper = jsonDecode(r.body) as Map<String, dynamic>;
          expect(r.headers['Authorization'], startsWith('Basic '));
          expect(r.headers['Content-Type'], contains('json'));
          return http.Response(
              jsonEncode({'geaendert': 't2', 'hinweise': ['Beachte das.']}),
              200);
        }
        return antwort(r, geaendert: 't2');
      });
      final hinweise = await Probe.karteAendern(
          e, 'id mit/Zeichen', {'frage': 'Neu?', 'falsch': ['a', 'b']});
      expect(hinweise, ['Beachte das.']);
      expect('$gepostet',
          '${_basis}karten/id%20mit%2FZeichen');
      expect(koerper, {'frage': 'Neu?', 'falsch': ['a', 'b']});
      // loaded again with the new time stamp
      expect((await Probe.eintraege()).single.geaendert, 't2');
      expect((await Ablage.probeListen()).length, 1);
    });

    test('a new card is posted without a key and the draft loaded again',
        () async {
      Inhalte.client = MockClient((r) async => antwort(r));
      final e = await Probe.laden(probeAusLink(_link())!);
      Uri? gepostet;
      Map<String, dynamic>? koerper;
      Inhalte.client = MockClient((r) async {
        if (r.method == 'POST') {
          gepostet = r.url;
          koerper = jsonDecode(r.body) as Map<String, dynamic>;
          return http.Response(
              jsonEncode({'geaendert': 't2', 'schluessel': 'neu', 'hinweise': []}),
              200);
        }
        return antwort(r, geaendert: 't2');
      });
      final hinweise = await Probe.karteNeu(
          e, {'frage': 'Neu?', 'richtig': ['a', 'b'], 'falsch': ['c']});
      expect(hinweise, isEmpty);
      expect('$gepostet', '${_basis}karten');
      expect(koerper, {'frage': 'Neu?', 'richtig': ['a', 'b'], 'falsch': ['c']});
      expect((await Probe.eintraege()).single.geaendert, 't2');
    });

    test('a server without new cards says so', () async {
      Inhalte.client = MockClient((r) async => antwort(r));
      final e = await Probe.laden(probeAusLink(_link())!);
      Inhalte.client = MockClient((r) async =>
          r.method == 'POST' ? http.Response('', 405) : http.Response('', 500));
      await expectLater(
          Probe.karteNeu(e, {'frage': 'x', 'antwort': 'y'}),
          throwsA(isA<InhalteFehler>().having(
              (x) => x.text, 'text', contains('keine neuen Karten'))));
    });

    test('a format error of the server is shown and nothing is reloaded',
        () async {
      Inhalte.client = MockClient((r) async => antwort(r));
      final e = await Probe.laden(probeAusLink(_link())!);
      Inhalte.client = MockClient((r) async => r.method == 'POST'
          ? http.Response.bytes(
              utf8.encode(jsonEncode(
                  {'fehler': 'Eine Lücke braucht mehr als ein Zeichen.'})),
              400)
          : http.Response('', 500));
      await expectLater(
          Probe.karteAendern(e, 'k', {'antwort': '[a]'}),
          throwsA(isA<InhalteFehler>().having(
              (x) => x.text, 'text', 'Eine Lücke braucht mehr als ein Zeichen.')));
      expect((await Probe.eintraege()).single.geaendert, 't1');
    });

    test('credentials go only to the server of the class', () async {
      var gefragt = false;
      Inhalte.client = MockClient((r) async {
        gefragt = true;
        return http.Response('', 200);
      });
      final fremd = probeAusLink(_link(
          basis: 'https://boese.example/api/v1/klassen/5c/entwuerfe/abc-123/'))!;
      await expectLater(Probe.laden(fremd), throwsA(isA<InhalteFehler>()));
      expect(gefragt, isFalse);
    });

    test('errors say what to do', () async {
      Inhalte.client = MockClient((r) async => http.Response('', 403));
      await expectLater(
          Probe.laden(probeAusLink(_link())!),
          throwsA(isA<InhalteFehler>()
              .having((e) => e.text, 'text', contains('Moderatoren'))));
      Inhalte.client = MockClient((r) async =>
          http.Response(jsonEncode({'text': 'Noch nicht baubar.'}), 409));
      await expectLater(
          Probe.laden(probeAusLink(_link())!),
          throwsA(isA<InhalteFehler>()
              .having((e) => e.text, 'text', 'Noch nicht baubar.')));
      expect(await Ablage.probeListen(), isEmpty);
    });

    test('clearing up: approved goes, open stays, changed is loaded again',
        () async {
      Inhalte.client = MockClient((r) async => antwort(r));
      await Probe.laden(probeAusLink(_link())!);
      // still open, unchanged: stays
      expect(await Probe.aufraeumen(), isEmpty);
      expect((await Ablage.probeListen()).length, 1);
      // changed: loaded again with the new time stamp
      Inhalte.client = MockClient((r) async => antwort(r, geaendert: 't2'));
      await Probe.aufraeumen();
      expect((await Probe.eintraege()).single.geaendert, 't2');
      expect((await Ablage.probeListen()).length, 1);
      // approved: gone, and the title is reported
      Inhalte.client = MockClient((r) async => antwort(r, stand: 'freigegeben'));
      expect(await Probe.aufraeumen(), ['Unit 1 (Entwurf)']);
      expect(await Ablage.probeListen(), isEmpty);
      expect(await Probe.eintraege(), isEmpty);
    });

    test('deleted goes too; offline changes nothing', () async {
      Inhalte.client = MockClient((r) async => antwort(r));
      await Probe.laden(probeAusLink(_link())!);
      Inhalte.client =
          MockClient((r) async => throw const SocketException('weg'));
      await Probe.aufraeumen();
      expect((await Ablage.probeListen()).length, 1);
      Inhalte.client = MockClient((r) async => antwort(r, stand: 'geloescht'));
      await Probe.aufraeumen();
      expect(await Ablage.probeListen(), isEmpty);
    });
  });
}
