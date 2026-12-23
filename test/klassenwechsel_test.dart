import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/utilities/inhalte.dart';
import 'package:heftpilot/utilities/probe.dart';
import 'package:heftpilot/utilities/verbinden.dart';
import 'package:heftpilot/utilities/zugaenge.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'hilfen.dart';

class _Speicher implements ZugaengeSpeicher {
  final Map<String, String> m = {};
  @override
  Future<String?> lesen(String s) async => m[s];
  @override
  Future<void> schreiben(String s, String w) async => m[s] = w;
  @override
  Future<void> loeschen(String s) async => m.remove(s);
}

const _a = ServerZugang('https://example.org/h/5c', 'a', 'pa');
const _b = ServerZugang('https://example.org/h/9c', 'b', 'pb');

List<int> _zip(String titel) {
  final liste = File('test/fixtures/definition_format.json').readAsBytesSync();
  final a = Archive()..addFile(ArchiveFile('$titel.json', liste.length, liste));
  return ZipEncoder().encodeBytes(a);
}

void main() {
  late Directory tmp;
  late int abrufe;
  late Map<String, List<int>> zips;
  var offline = <String>{};

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('heftpilot_wechsel');
    await testUmgebung(tmp);
    Inhalte.zugangFuerTests = null;
    Inhalte.zugangSetzenFuerTests = null;
    Zugaenge.speicher = _Speicher();
    Zugaenge.zuruecksetzen();
    abrufe = 0;
    offline = {};
    zips = {'5c': _zip('a'), '9c': _zip('b')};
    Inhalte.client = MockClient((r) async {
      final klasse = r.url.pathSegments[1];
      if (offline.contains(klasse)) throw const SocketException('weg');
      final z = zips[klasse]!;
      if (r.url.path.endsWith('katalog.json')) {
        return http.Response.bytes(
            utf8.encode(jsonEncode({
              'anzeige': 'Klasse $klasse',
              'pakete': [
                {
                  'id': 'englisch',
                  'titel': 'Englisch',
                  'version': 'v-$klasse',
                  'datei': 'pakete/englisch.zip',
                  'sha256': sha256.convert(z).toString(),
                }
              ]
            })),
            200);
      }
      // an older server has no ich.json; it is no download
      if (r.url.path.endsWith('ich.json')) return http.Response('', 404);
      abrufe++;
      return http.Response.bytes(z, 200);
    });
    await Zugaenge.hinzufuegen(_a, aktivSetzen: true);
    await Zugaenge.hinzufuegen(_b);
  });

  tearDown(() async {
    await testEnde(tmp);
    Zugaenge.zuruecksetzen();
  });

  test('hourly check marks a parked class with new contents', () async {
    final k = await Inhalte.katalog();
    await Inhalte.laden(k.single);
    // 9c is parked and was never loaded: its cache is empty
    expect(await Inhalte.geparkteKlassenPruefen(jetzt: DateTime(2026, 12, 5, 8)),
        isTrue);
    expect((await Zugaenge.eintrag('example.org/9c'))!.neu, isTrue);
    expect((await Zugaenge.eintrag('example.org/9c'))!.name, 'Klasse 9c');
    // within the hour the server is not asked again
    final vorher = abrufe;
    expect(
        await Inhalte.geparkteKlassenPruefen(jetzt: DateTime(2026, 12, 5, 8, 30)),
        isFalse);
    // switching to the class clears the mark
    await Inhalte.klasseWechseln('example.org/9c');
    expect((await Zugaenge.eintrag('example.org/9c'))!.neu, isFalse);
    expect(abrufe, greaterThan(vorher));
    // 5c is parked now with its ZIP in the cache: nothing new
    expect(await Inhalte.geparkteKlassenPruefen(jetzt: DateTime(2026, 12, 5, 10)),
        isFalse);
    expect((await Zugaenge.eintrag('example.org/5c'))!.neu, isFalse);
    // the server has another package for 5c: the mark comes
    zips['5c'] = _zip('neu');
    expect(await Inhalte.geparkteKlassenPruefen(jetzt: DateTime(2026, 12, 5, 12)),
        isTrue);
    expect((await Zugaenge.eintrag('example.org/5c'))!.neu, isTrue);
    // offline: the mark stays
    offline = {'5c'};
    await Inhalte.geparkteKlassenPruefen(jetzt: DateTime(2026, 12, 5, 14));
    expect((await Zugaenge.eintrag('example.org/5c'))!.neu, isTrue);
    // switching back loads the new package and clears the mark
    offline = {};
    await Inhalte.klasseWechseln('example.org/5c');
    expect((await Zugaenge.eintrag('example.org/5c'))!.neu, isFalse);
  });

  test('draft link: the class of the link decides whether to switch', () async {
    ProbeLink link(String klasse) => probeAusLink(Uri.parse(
        'heftpilot://probe?basis=https://example.org/api/v1/klassen/$klasse/'
        'entwuerfe/e1/&entwurf=e1&klasse=$klasse'))!;
    // 5c is active: nothing to do
    var r = await Probe.klasseZumLink(link('5c'));
    expect((r.wechseln, r.fehler), (null, null));
    // 9c is parked: switch to it first
    r = await Probe.klasseZumLink(link('9c'));
    expect(r.wechseln!.kennung, 'example.org/9c');
    expect(r.fehler, isNull);
    // a class that is not on the device: says so
    r = await Probe.klasseZumLink(link('7a'));
    expect(r.wechseln, isNull);
    expect(r.fehler, contains('7a'));
  });

  test('catalogue reads the new fields and copes without them', () {
    final k = Katalog.fromJson({
      'anzeige': ' 5c ',
      'gueltig_bis': '2027-01-31',
      'quelltext': 'Hefte',
      'pakete': []
    });
    expect((k.anzeige, k.gueltigBis, k.quelltext), ('5c', '2027-01-31', 'Hefte'));
    final alt = Katalog.fromJson({'pakete': []});
    expect((alt.anzeige, alt.gueltigBis, alt.quelltext), (null, null, null));
  });

  test('switch brings the lists of the target and parks the state', () async {
    final k = await Inhalte.katalog();
    await Inhalte.laden(k.single);
    expect((await Ablage.listen()).single.klasse, '5c');
    await Inhalte.abwaehlen('mathe', true);

    await Inhalte.klasseWechseln('example.org/9c');

    expect((await Zugaenge.aktiv())!.zugang.klasse, '9c');
    final l = (await Ablage.listen()).single;
    expect(l.klasse, '9c');
    expect(l.paket, 'englisch');
    expect(await Inhalte.abgewaehlt(), isEmpty);
    expect((await Zugaenge.eintrag('example.org/5c'))!.abgewaehlt, ['mathe']);
  });

  test('switching back restores the parked state from the cache', () async {
    final k = await Inhalte.katalog();
    await Inhalte.laden(k.single);
    await Inhalte.abwaehlen('mathe', true);
    await Inhalte.klasseWechseln('example.org/9c');
    final vorher = abrufe;
    await Inhalte.klasseWechseln('example.org/5c');
    expect((await Ablage.listen()).single.klasse, '5c');
    expect(await Inhalte.abgewaehlt(), {'mathe'});
    // ZIP of 5c was in the cache, nothing was downloaded again
    expect(abrufe, vorher);
  });

  test('target not available: nothing changes', () async {
    final k = await Inhalte.katalog();
    await Inhalte.laden(k.single);
    offline = {'9c'};
    await expectLater(
        Inhalte.klasseWechseln('example.org/9c'), throwsA(isA<InhalteFehler>()));
    expect((await Zugaenge.aktiv())!.zugang.klasse, '5c');
    expect((await Ablage.listen()).single.klasse, '5c');
  });

  test('unknown or already active class: no change', () async {
    await expectLater(
        Inhalte.klasseWechseln('example.org/xx'), throwsA(isA<InhalteFehler>()));
    await Inhalte.klasseWechseln('example.org/5c');
    expect((await Zugaenge.aktiv())!.zugang.klasse, '5c');
    expect(SharedPreferences.getInstance(), isNotNull);
  });

  test('401 for a class that worked marks its entry, success clears it',
      () async {
    final k = await Inhalte.katalog();
    await Inhalte.laden(k.single);
    final ok = Inhalte.client;
    Inhalte.client = MockClient((r) async => http.Response('', 401));
    await expectLater(Inhalte.katalog(), throwsA(isA<InhalteFehler>()));
    expect((await Zugaenge.eintrag('example.org/5c'))!.gesperrtSeit, isNotNull);
    // the other class is not touched
    expect((await Zugaenge.eintrag('example.org/9c'))!.gesperrtSeit, isNull);
    Inhalte.client = ok;
    await Inhalte.katalog();
    expect((await Zugaenge.eintrag('example.org/5c'))!.gesperrtSeit, isNull);
  });

  group('connecting adds instead of replacing', () {
    final code = VerbindenCode(Uri.parse('https://example.org'), 'a' * 20);
    late List<Map<String, dynamic>> posts;

    setUp(() {
      posts = [];
      final basis = Inhalte.client;
      Inhalte.client = MockClient((r) async {
        if (r.method == 'POST') {
          posts.add(jsonDecode(r.body) as Map<String, dynamic>);
          return http.Response(
              jsonEncode({
                'server': 'https://example.org/h/7a/',
                'klasse': '7a',
                'benutzer': 'c',
                'passwort': 'pc',
                'geraet': 'Handy',
                'bestaetigt': true,
              }),
              200);
        }
        if (r.url.pathSegments[1] == '7a') {
          final z = _zip('c');
          if (r.url.path.endsWith('katalog.json')) {
            return http.Response(
                jsonEncode({
                  'anzeige': 'Klasse 7a',
                  'pakete': [
                    {
                      'id': 'mathe',
                      'titel': 'Mathe',
                      'version': 'v-7a',
                      'datei': 'pakete/mathe.zip',
                      'sha256': sha256.convert(z).toString(),
                    }
                  ]
                }),
                200);
          }
          return http.Response.bytes(z, 200);
        }
        return basis.get(r.url, headers: r.headers);
      });
    });

    test('a third class: added and active, the class before parked, '
        '"bisher" sent', () async {
      final k = await Inhalte.katalog();
      await Inhalte.laden(k.single);
      final v = await Inhalte.verbinden(code);
      expect(v.ladefehler, isNull);
      expect(v.anzahl, 1);
      expect(posts.single['bisher'],
          {'klasse': '5c', 'benutzer': 'a', 'passwort': 'pa'});
      expect((await Zugaenge.laden()).length, 3);
      final aktiv = (await Zugaenge.aktiv())!;
      expect(aktiv.zugang.klasse, '7a');
      expect(aktiv.name, 'Klasse 7a');
      expect(aktiv.geraet, 'Handy');
      expect((await Ablage.listen()).single.klasse, '7a');
    });

    test('the demo class is an entry of its own and does not replace a class',
        () async {
      Inhalte.client = MockClient((r) async {
        final z = _zip('d');
        if (r.url.path.endsWith('katalog.json')) {
          return http.Response(
              jsonEncode({
                'pakete': [
                  {
                    'id': 'demo',
                    'titel': 'Demo',
                    'version': 'v1',
                    'datei': 'pakete/demo.zip',
                    'sha256': sha256.convert(z).toString(),
                  }
                ]
              }),
              200);
        }
        return http.Response.bytes(z, 200);
      });
      expect(await Inhalte.demoEintragen(), 1);
      expect((await Zugaenge.aktiv())!.zugang.klasse, 'demo-2026-27-5x');
      expect((await Zugaenge.laden()).length, 3);
      // again: switched to, not added twice
      expect(await Inhalte.demoEintragen(), 1);
      expect((await Zugaenge.laden()).length, 3);
    });

    test('demo that cannot be loaded is taken back', () async {
      Inhalte.client = MockClient((r) async => throw const SocketException('x'));
      await expectLater(Inhalte.demoEintragen(), throwsA(isA<InhalteFehler>()));
      expect((await Zugaenge.laden()).length, 2);
      expect((await Zugaenge.aktiv())!.zugang.klasse, '5c');
    });

    test('signing off the active class: the next one takes over, '
        'the entry and its cache go', () async {
      final k = await Inhalte.katalog();
      await Inhalte.laden(k.single);
      await Inhalte.klasseAbmelden();
      expect((await Zugaenge.laden()).length, 1);
      expect((await Zugaenge.aktiv())!.zugang.klasse, '9c');
      expect((await Ablage.listen()).single.klasse, '9c');
      expect(await (await Inhalte.paketDatei('5c', 'englisch')).exists(), isFalse);
    });
  });
}
