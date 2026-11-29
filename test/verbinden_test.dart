import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/utilities/demo.dart';
import 'package:heftpilot/utilities/inhalte.dart';
import 'package:heftpilot/utilities/verbinden.dart';
import 'package:heftpilot/widgets/eltern_page.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'hilfen.dart';

const _code = 'AbCdEfGhIjKlMnOpQrStUv'; // 22 characters, Base64url
final _server = Uri.parse('https://www.heftpilot.de');

void main() {
  group('QR address', () {
    test('valid: https, /konto/verbinden/<code>', () {
      final c = verbindenAusQr('https://www.heftpilot.de/konto/verbinden/$_code');
      expect(c, VerbindenCode(_server, _code));
      expect(c!.adresse.toString(), 'https://www.heftpilot.de/konto/verbinden');
    });

    test('valid with a port, spaces around, a closing slash', () {
      final c = verbindenAusQr(' https://example.org:8443/konto/verbinden/$_code/ \n');
      expect(c!.server.toString(), 'https://example.org:8443');
      expect(c.code, _code);
    });

    test('Base64url characters - and _ are part of the code', () {
      const code = 'a-b_c-d_e-f_g-h_i-j_k-';
      expect(verbindenAusQr('https://h.de/konto/verbinden/$code')!.code, code);
    });

    test('http is refused', () {
      expect(verbindenAusQr('http://www.heftpilot.de/konto/verbinden/$_code'),
          isNull);
    });

    test('wrong path, no code, wrong code, other text', () {
      for (final text in [
        'https://www.heftpilot.de/konto/$_code',
        'https://www.heftpilot.de/konto/verbinden',
        'https://www.heftpilot.de/konto/verbinden/',
        'https://www.heftpilot.de/andere/konto/verbinden/$_code',
        'https://www.heftpilot.de/konto/verbinden/$_code/mehr',
        'https://www.heftpilot.de/konto/verbinden/kurz',
        'https://www.heftpilot.de/konto/verbinden/ab cd!ef$_code',
        'https://user:pw@www.heftpilot.de/konto/verbinden/$_code',
        'heftpilot://verbinden?server=https://www.heftpilot.de&code=$_code',
        'https:///konto/verbinden/$_code',
        'WIFI:S:netz;T:WPA;P:geheim;;',
        '',
      ]) {
        expect(verbindenAusQr(text), isNull, reason: text);
      }
    });
  });

  group('deep link', () {
    VerbindenCode? link(String s) => verbindenAusLink(Uri.parse(s));

    test('valid', () {
      expect(
          link('heftpilot://verbinden?server=https://www.heftpilot.de&code=$_code'),
          VerbindenCode(_server, _code));
    });

    test('server encoded, with a path or a port: only the origin counts', () {
      expect(
          link('heftpilot://verbinden?server=https%3A%2F%2Fwww.heftpilot.de%2F&code=$_code'),
          VerbindenCode(_server, _code));
      expect(
          link('heftpilot://verbinden?server=https://h.de:8443/x/y&code=$_code')!
              .server
              .toString(),
          'https://h.de:8443');
    });

    test('http server is refused', () {
      expect(
          link('heftpilot://verbinden?server=http://www.heftpilot.de&code=$_code'),
          isNull);
    });

    test('wrong scheme or host, missing or wrong parts', () {
      for (final s in [
        'https://verbinden?server=https://www.heftpilot.de&code=$_code',
        'heftpilot://anderes?server=https://www.heftpilot.de&code=$_code',
        'heftpilot://verbinden?code=$_code',
        'heftpilot://verbinden?server=https://www.heftpilot.de',
        'heftpilot://verbinden?server=https://www.heftpilot.de&code=kurz',
        'heftpilot://verbinden?server=ftp://www.heftpilot.de&code=$_code',
        'heftpilot://verbinden?server=www.heftpilot.de&code=$_code',
        'heftpilot://verbinden?server=https://u:p@www.heftpilot.de&code=$_code',
      ]) {
        expect(link(s), isNull, reason: s);
      }
    });
  });

  group('server answer', () {
    test('needs server, user and password', () {
      final a = VerbundenAntwort.ausJson({
        'server': 'https://www.heftpilot.de/k/',
        'klasse': '5c',
        'benutzer': 'u',
        'passwort': 'p',
        'geraet': 'Handy',
      })!;
      expect(a.klasse, '5c');
      expect(a.geraet, 'Handy');
      expect(VerbundenAntwort.ausJson({'server': 'x', 'benutzer': 'u'}), isNull);
      expect(VerbundenAntwort.ausJson({'server': 1, 'benutzer': 'u', 'passwort': 'p'}),
          isNull);
      expect(VerbundenAntwort.ausJson('text'), isNull);
    });
  });

  group('connecting', () {
    late Directory tmp;
    ServerZugang? aktuell;
    final posts = <http.Request>[];
    final gets = <Uri>[];

    final liste = File('test/fixtures/definition_format.json').readAsBytesSync();
    final titel = (jsonDecode(utf8.decode(liste)) as Map)['title'] as String;
    final zip = ZipEncoder()
        .encodeBytes(Archive()..addFile(ArchiveFile('1.json', liste.length, liste)));
    final katalog = {
      'format': 2,
      'jahrgang': 5,
      'pakete': [
        {
          'id': 'englisch',
          'titel': 'Englisch',
          'version': 'v1',
          'datei': 'pakete/englisch.zip',
          'sha256': sha256.convert(zip).toString(),
          'inhalt': [titel],
        }
      ],
    };
    const eigenerServer = 'https://www.heftpilot.de/2026-27-5c/';

    /// The server: POST /konto/verbinden hands out the access once; the class
    /// folder wants this access.
    MockClient server({
      int status = 200,
      Object? antwort,
      bool aus = false,
      bool paketKaputt = false,
      String paketId = 'englisch',
      String adresse = eigenerServer,
    }) =>
        MockClient((r) async {
          if (aus) throw const SocketException('weg');
          if (r.method == 'POST') {
            posts.add(r);
            return http.Response.bytes(
                utf8.encode(jsonEncode(antwort ??
                    {
                      'server': adresse,
                      'klasse': '5c',
                      'benutzer': 'geraet1',
                      'passwort': 'geheim',
                      'geraet': 'Kinder-Handy',
                    })),
                status,
                headers: {'content-type': 'application/json; charset=utf-8'});
          }
          gets.add(r.url);
          final basic = 'Basic ${base64Encode(utf8.encode('geraet1:geheim'))}';
          if (r.headers['Authorization'] != basic) {
            return http.Response('', 401);
          }
          if (paketKaputt) return http.Response('', 500);
          if (r.url.path.endsWith('katalog.json')) {
            final k = {
              ...katalog,
              'pakete': [
                {...(katalog['pakete'] as List).single as Map, 'id': paketId}
              ],
            };
            return http.Response.bytes(utf8.encode(jsonEncode(k)), 200);
          }
          return http.Response.bytes(zip, 200);
        });

    setUp(() async {
      tmp = await Directory.systemTemp.createTemp('heftpilot_verbinden');
      await testUmgebung(tmp);
      aktuell = null;
      posts.clear();
      gets.clear();
      Inhalte.zugangFuerTests = () => aktuell;
      Inhalte.zugangSetzenFuerTests = (z) async => aktuell = z;
      Inhalte.aufloesbar = (host) async => true;
    });
    tearDown(() async {
      Inhalte.zugangFuerTests = null;
      Inhalte.zugangSetzenFuerTests = null;
      await testEnde(tmp);
    });

    final code = VerbindenCode(_server, _code);

    test('hands the code in as JSON, enters the access, loads the lists',
        () async {
      Inhalte.client = server();
      final v = await Inhalte.verbinden(code);
      expect(posts, hasLength(1));
      expect(posts.single.url.toString(), 'https://www.heftpilot.de/konto/verbinden');
      expect(posts.single.headers['Content-Type'], startsWith('application/json'));
      expect(jsonDecode(posts.single.body), {'code': _code});
      expect(aktuell!.adresse, eigenerServer);
      expect(aktuell!.benutzer, 'geraet1');
      expect(aktuell!.passwort, 'geheim');
      expect(v.anzahl, 1);
      expect(v.ladefehler, isNull);
      expect(v.text, startsWith('Verbunden als Kinder-Handy (Klasse 5c)'));
      expect((await Ablage.listen()).single.klasse, '2026-27-5c');
    });

    test('code used up (410) or wrong (400): the text of the server, nothing '
        'entered, sent once', () async {
      for (final status in [410, 400]) {
        posts.clear();
        Inhalte.client = server(status: status, antwort: {'fehler': 'Code abgelaufen $status'});
        await expectLater(
            Inhalte.verbinden(code),
            throwsA(isA<InhalteFehler>()
                .having((e) => e.text, 'text', 'Code abgelaufen $status')));
        expect(aktuell, isNull);
        expect(posts, hasLength(1));
      }
    });

    test('410 without a readable text still says something', () async {
      Inhalte.client = MockClient((r) async => http.Response('<html>', 410));
      await expectLater(
          Inhalte.verbinden(code),
          throwsA(isA<InhalteFehler>()
              .having((e) => e.text, 'text', contains('abgelaufen'))));
    });

    test('other status: error with the number', () async {
      Inhalte.client = server(status: 503, antwort: {});
      await expectLater(
          Inhalte.verbinden(code),
          throwsA(isA<InhalteFehler>()
              .having((e) => e.text, 'text', contains('503'))));
      expect(aktuell, isNull);
    });

    test('no network: says so, nothing entered, not sent again', () async {
      Inhalte.client = server(aus: true);
      await expectLater(Inhalte.verbinden(code), throwsA(isA<InhalteFehler>()));
      expect(aktuell, isNull);
    });

    test('an access for another host is not taken over', () async {
      Inhalte.client = server(antwort: {
        'server': 'https://boese.example.org/k/',
        'benutzer': 'u',
        'passwort': 'p',
      });
      await expectLater(
          Inhalte.verbinden(code),
          throwsA(isA<InhalteFehler>()
              .having((e) => e.text, 'text', contains('passt nicht'))));
      expect(aktuell, isNull);
    });

    test('an http access is not taken over', () async {
      Inhalte.client = server(antwort: {
        'server': 'http://www.heftpilot.de/k/',
        'benutzer': 'u',
        'passwort': 'p',
      });
      await expectLater(Inhalte.verbinden(code), throwsA(isA<InhalteFehler>()));
      expect(aktuell, isNull);
    });

    test('an answer without password is no access', () async {
      Inhalte.client = server(antwort: {'server': eigenerServer, 'benutzer': 'u'});
      await expectLater(Inhalte.verbinden(code), throwsA(isA<InhalteFehler>()));
      expect(aktuell, isNull);
    });

    test('loading fails afterwards: the access stays (the code is used up)',
        () async {
      Inhalte.client = server(paketKaputt: true);
      final v = await Inhalte.verbinden(code);
      expect(aktuell!.benutzer, 'geraet1');
      expect(v.anzahl, 0);
      expect(v.ladefehler, isNotNull);
      expect(v.text, contains('noch nicht geladen'));
      expect(posts, hasLength(1));
    });

    /// The demo class with a package of its own name.
    MockClient demoServer() => MockClient((r) async {
          final basic = 'Basic ${base64Encode(utf8.encode('demo:${Demo.passwort}'))}';
          if (r.headers['Authorization'] != basic) return http.Response('', 401);
          if (r.url.path.endsWith('katalog.json')) {
            final k = {
              ...katalog,
              'pakete': [
                {
                  ...(katalog['pakete'] as List).single as Map,
                  'id': 'demopaket',
                }
              ],
            };
            return http.Response.bytes(utf8.encode(jsonEncode(k)), 200);
          }
          return http.Response.bytes(zip, 200);
        });

    test('switching from the demo class: its lists go, those of the class '
        'come', () async {
      Inhalte.client = demoServer();
      expect(await Inhalte.demoEintragen(), 1);
      expect((await Ablage.listen()).single.klasse, Demo.klasse);
      Inhalte.client = server();
      final v = await Inhalte.verbinden(code);
      expect(v.anzahl, 1);
      final listen = await Ablage.listen();
      expect(listen.single.klasse, '2026-27-5c');
      expect(listen.single.paket, 'englisch');
      expect(Demo.istDemo(aktuell), isFalse);
    });

    test('another class than before: its lists go, the same class keeps them',
        () async {
      // class A
      Inhalte.client = server(
          paketId: 'a-paket', adresse: 'https://www.heftpilot.de/2025-26-5a/');
      await Inhalte.verbinden(code);
      expect((await Ablage.listen()).single.klasse, '2025-26-5a');
      // class B: the lists of A are gone, those of B are there
      Inhalte.client = server(paketId: 'b-paket');
      await Inhalte.verbinden(code);
      final listen = await Ablage.listen();
      expect(listen.single.klasse, '2026-27-5c');
      expect(listen.single.paket, 'b-paket');
      // B again with a new access: the lists stay
      Inhalte.client = server(paketId: 'b-paket');
      await Inhalte.verbinden(code);
      expect(await Ablage.listen(), hasLength(1));
    });

    test('401 for an access that worked: friendly text, nothing is removed',
        () async {
      Inhalte.client = server();
      await Inhalte.verbinden(code);
      expect(await Ablage.listen(), hasLength(1));
      await Inhalte.abwaehlen('x-fach', true);
      final zugang = aktuell;
      // the server took the access away
      Inhalte.client = MockClient((r) async => http.Response('', 401));
      for (var i = 0; i < 2; i++) {
        await expectLater(
            Inhalte.katalog(),
            throwsA(isA<InhalteFehler>()
                .having((e) => e.text, 'text', Inhalte.zugangVorbei)));
      }
      expect(Inhalte.zugangVorbei, contains('Mit QR-Code verbinden'));
      // lists, access, chosen subjects and the memory of the package stay
      expect(await Ablage.listen(), hasLength(1));
      expect(aktuell, zugang);
      expect(await Inhalte.abgewaehlt(), {'x-fach'});
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('paket_englisch'), 'v1');
      // the start page's check is quiet: nothing found, nothing changed
      expect(await Inhalte.neue(), isEmpty);
      expect(await Ablage.listen(), hasLength(1));
    });

    test('401 at the first entry (nothing loaded yet): the old text',
        () async {
      aktuell = const ServerZugang(eigenerServer, 'u', 'falsch');
      Inhalte.client = MockClient((r) async => http.Response('', 401));
      await expectLater(
          Inhalte.katalog(),
          throwsA(isA<InhalteFehler>()
              .having((e) => e.text, 'text', Inhalte.zugangFalsch)));
      expect(Inhalte.zugangFalsch, 'Benutzer oder Passwort stimmen nicht.');
    });

    test('connecting with a code is not touched: its own texts', () async {
      Inhalte.client = server(status: 410, antwort: {'fehler': 'Code abgelaufen'});
      await expectLater(
          Inhalte.verbinden(code),
          throwsA(isA<InhalteFehler>()
              .having((e) => e.text, 'text', 'Code abgelaufen')));
    });

    test('signing off from the class removes its access and its lists',
        () async {
      Inhalte.client = server();
      await Inhalte.verbinden(code);
      expect(await Ablage.listen(), hasLength(1));
      await Inhalte.abwaehlen('englisch', true);
      await Inhalte.klasseAbmelden();
      expect(aktuell, isNull);
      expect(await Ablage.listen(), isEmpty);
      expect(await Inhalte.abgewaehlt(), isEmpty);
      // connecting again offers and loads the contents again
      Inhalte.client = server();
      final v = await Inhalte.verbinden(code);
      expect(v.anzahl, 1);
    });

    test('left-overs of the demo class next to a class of its own are '
        'removed (and only then)', () async {
      Inhalte.client = demoServer();
      await Inhalte.demoEintragen();
      // demo entered: nothing to remove
      expect(await Inhalte.fremdeKlassenEntfernen(), isFalse);
      expect(await Ablage.listen(), hasLength(1));
      // a class of its own, demo lists still there (as after an older switch)
      aktuell = const ServerZugang(eigenerServer, 'geraet1', 'geheim');
      expect(await Inhalte.fremdeKlassenEntfernen(), isTrue);
      expect(await Ablage.listen(), isEmpty);
      expect(await Inhalte.fremdeKlassenEntfernen(), isFalse);
      // no access at all: the lists stay
      Inhalte.client = demoServer();
      aktuell = null;
      await Inhalte.demoEintragen();
      aktuell = null;
      expect(await Inhalte.fremdeKlassenEntfernen(), isFalse);
      expect(await Ablage.listen(), hasLength(1));
    });

    testWidgets('a code from a link is handed in once the PIN was entered',
        (t) async {
      t.view.physicalSize = const Size(800, 5000);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.runAsync(
          () => testUmgebung(tmp, einstellungen: {'elternPin': '1234'}));
      Inhalte.client = server();
      await t.pumpWidget(MaterialApp(home: ElternPage(verbinden: code)));
      await t.pump();
      expect(posts, isEmpty); // not before the PIN
      await t.enterText(find.byType(TextField), '1234');
      for (var i = 0; i < 30 && posts.isEmpty; i++) {
        await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)));
        await t.pump();
      }
      expect(posts, hasLength(1));
      expect(jsonDecode(posts.single.body), {'code': _code});
      // until everything is loaded and the message is there
      for (var i = 0;
          i < 100 && find.textContaining('Verbunden als').evaluate().isEmpty;
          i++) {
        await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)));
        await t.pump();
      }
      expect(find.textContaining('Verbunden als Kinder-Handy (Klasse 5c)'),
          findsOneWidget);
      expect(aktuell?.benutzer, 'geraet1');
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('the parents area offers "Mit QR-Code verbinden" above the '
        'manual entry', (t) async {
      t.view.physicalSize = const Size(800, 5000);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.runAsync(
          () => testUmgebung(tmp, einstellungen: {'elternPin': '1234'}));
      await t.pumpWidget(const MaterialApp(home: ElternPage()));
      await t.pump();
      await t.enterText(find.byType(TextField), '1234');
      for (var i = 0; i < 5; i++) {
        await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
        await t.pump();
      }
      final qr = find.text('Mit QR-Code verbinden');
      final hand = find.text('Inhalte-Server von Hand eingeben');
      expect(qr, findsOneWidget);
      expect(hand, findsOneWidget);
      expect(t.getTopLeft(qr).dy, lessThan(t.getTopLeft(hand).dy));
    });
  });
}
