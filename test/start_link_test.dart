import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/utilities/inhalte.dart';
import 'package:heftpilot/utilities/verbinden.dart';
import 'package:heftpilot/utilities/zugaenge.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _code = 'AbCdEfGhIjKlMnOpQrStUv';
const _connect = 'ZyXwVuTsRqPoNmLkJiHgFe';
final _server = Uri.parse('https://www.heftpilot.de');

class _Speicher implements ZugaengeSpeicher {
  final Map<String, String> m = {};
  @override
  Future<String?> lesen(String s) async => m[s];
  @override
  Future<void> schreiben(String s, String w) async => m[s] = w;
  @override
  Future<void> loeschen(String s) async => m.remove(s);
}

void main() {
  group('links of the website', () {
    test('start link and connect link as https', () {
      final s = startAusLink(Uri.parse('https://www.heftpilot.de/konto/start/$_code'));
      expect(s, StartCode(_server, _code));
      expect(s!.appAdresse.toString(),
          'https://www.heftpilot.de/konto/start/$_code/app');
      expect(
          verbindenAusLink(
              Uri.parse('https://www.heftpilot.de/konto/verbinden/$_code')),
          VerbindenCode(_server, _code));
      // the old link keeps working
      expect(
          verbindenAusLink(Uri.parse(
              'heftpilot://verbinden?server=https://www.heftpilot.de&code=$_code')),
          VerbindenCode(_server, _code));
    });

    test('other links are none of them', () {
      for (final l in [
        'http://www.heftpilot.de/konto/start/$_code',
        'https://www.heftpilot.de/konto/start/kurz',
        'https://www.heftpilot.de/konto/start',
        'https://www.heftpilot.de/konto/start/$_code/app',
        'https://www.heftpilot.de/konto/verbinden/$_code',
        'https://user:pw@www.heftpilot.de/konto/start/$_code',
      ]) {
        expect(startAusLink(Uri.parse(l)), isNull, reason: l);
      }
      expect(
          verbindenAusLink(Uri.parse('https://www.heftpilot.de/konto/start/$_code')),
          isNull);
    });

    test('the clipboard: only heftpilot-code:<code>', () {
      expect(startAusZwischenablage('heftpilot-code:$_code'),
          StartCode(_server, _code));
      expect(startAusZwischenablage(' heftpilot-code:$_code \n'),
          StartCode(_server, _code));
      for (final t in [
        null,
        '',
        _code,
        'heftpilot-code:kurz',
        'heftpilot-code:$_code und mehr',
        'ein ganz anderer Text',
        'https://www.heftpilot.de/konto/start/$_code',
      ]) {
        expect(startAusZwischenablage(t), isNull, reason: '$t');
      }
    });

    test('whatsapp address', () {
      expect(whatsappAdresse('498928787449'),
          'https://wa.me/498928787449?text=HALLO');
    });
  });

  group('start code turned into a connect code', () {
    tearDown(() => Inhalte.client = http.Client());
    final start = StartCode(_server, _code);

    test('the redirect is read, not followed', () async {
      late http.BaseRequest gesehen;
      Inhalte.client = MockClient.streaming((r, _) async {
        gesehen = r;
        return http.StreamedResponse(const Stream.empty(), 303, headers: {
          'location':
              'heftpilot://verbinden?server=https%3A%2F%2Fwww.heftpilot.de&code=$_connect'
        });
      });
      final c = await Inhalte.startEinloesen(start);
      expect(c, VerbindenCode(_server, _connect));
      expect(gesehen.method, 'GET');
      expect(gesehen.url.toString(),
          'https://www.heftpilot.de/konto/start/$_code/app');
      expect((gesehen as http.Request).followRedirects, isFalse);
    });

    test('expired: a page without redirect says so', () async {
      Inhalte.client = MockClient.streaming((r, _) async =>
          http.StreamedResponse(Stream.value(utf8.encode('abgelaufen')), 200));
      expect(
          () => Inhalte.startEinloesen(start),
          throwsA(isA<InhalteFehler>().having(
              (e) => e.text, 'text', contains('abgelaufen'))));
    });

    test('a redirect to another host is refused', () async {
      Inhalte.client = MockClient.streaming((r, _) async =>
          http.StreamedResponse(const Stream.empty(), 303, headers: {
            'location':
                'heftpilot://verbinden?server=https%3A%2F%2Fboese.example&code=$_connect'
          }));
      expect(() => Inhalte.startEinloesen(start), throwsA(isA<InhalteFehler>()));
    });

    test('no connection: a friendly text', () async {
      Inhalte.client = MockClient.streaming(
          (r, _) async => throw const SocketException('weg'));
      expect(() => Inhalte.startEinloesen(start), throwsA(isA<InhalteFehler>()));
    });
  });

  group('ich.json', () {
    const z = ServerZugang('https://example.org/h/5c', 'a', 'pa');
    late _Speicher speicher;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      Inhalte.zugangFuerTests = null;
      Inhalte.zugangSetzenFuerTests = null;
      speicher = _Speicher();
      Zugaenge.speicher = speicher;
      Zugaenge.zuruecksetzen();
      await Zugaenge.hinzufuegen(z, aktivSetzen: true);
    });
    tearDown(() => Inhalte.client = http.Client());

    void antwort(int status, [Object? json]) {
      Inhalte.client = MockClient((r) async {
        expect(r.url.toString(), 'https://example.org/h/5c/ich.json');
        expect(r.headers['Authorization'], startsWith('Basic '));
        return http.Response(json == null ? '' : jsonEncode(json), status);
      });
    }

    test('takes over the name only while the device has none', () async {
      antwort(200, {'eigener_name': 'Mias Klasse', 'whatsapp': '498928787449'});
      await Inhalte.ichMerken(z);
      expect((await Zugaenge.aktiv())!.eigenerName, 'Mias Klasse');
      expect(await Inhalte.whatsappNummer(), '498928787449');
      // the parents' own name on the device stays
      await Zugaenge.aendern(
          'example.org/5c', (e) => e.kopie(eigenerName: 'Unsere 5c'));
      antwort(200, {'eigener_name': 'Anderer Name', 'whatsapp': null});
      await Inhalte.ichMerken(z);
      expect((await Zugaenge.aktiv())!.eigenerName, 'Unsere 5c');
      expect(await Inhalte.whatsappNummer(), isNull);
    });

    test('404 (older server), 401 and nonsense are ignored', () async {
      antwort(200, {'eigener_name': 'Mias Klasse', 'whatsapp': '498928787449'});
      await Inhalte.ichMerken(z);
      for (final status in [404, 401, 500]) {
        antwort(status);
        await Inhalte.ichMerken(z);
      }
      Inhalte.client = MockClient((r) async => http.Response('kein json', 200));
      await Inhalte.ichMerken(z);
      Inhalte.client = MockClient((r) async => throw const SocketException('x'));
      await Inhalte.ichMerken(z);
      // nothing was taken away
      expect((await Zugaenge.aktiv())!.eigenerName, 'Mias Klasse');
      expect(await Inhalte.whatsappNummer(), '498928787449');
    });

    test('a number that is not a number is dropped, a long name cut', () async {
      antwort(200, {'eigener_name': 'x' * 60, 'whatsapp': '+49 evil'});
      await Inhalte.ichMerken(z);
      expect((await Zugaenge.aktiv())!.eigenerName.length, 40);
      expect(await Inhalte.whatsappNummer(), isNull);
    });
  });
}
