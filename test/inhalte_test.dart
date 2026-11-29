import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/daten/listendatei.dart';
import 'package:heftpilot/utilities/inhalte.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'hilfen.dart';

const _zugang = ServerZugang(
    'https://example.org/heftpilot/2026-27-5c', '5c-2026', 'geheim');

final _katalog = {
  'pakete': [
    {
      'id': 'englisch',
      'titel': 'Englisch',
      'version': '2026-10-04.abc',
      'stand': '2026-10-04',
      'datei': 'pakete/englisch.zip',
      'groesse': 3,
      'sha256': 'falsch',
      'inhalt': ['Englisch → Deutsch'],
    }
  ]
};

void main() {
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('heftpilot_inhalte');
    await testUmgebung(tmp);
    Inhalte.zugangFuerTests = () => _zugang;
  });

  tearDown(() async {
    await testEnde(tmp);
    Inhalte.zugangFuerTests = null;
  });

  test('catalogue is read with user and password, from the class folder', () async {
    Inhalte.client = MockClient((r) async {
      expect(r.url.toString(), 'https://example.org/heftpilot/2026-27-5c/katalog.json');
      expect(r.headers['Authorization'],
          'Basic ${base64Encode(utf8.encode('5c-2026:geheim'))}');
      return http.Response.bytes(utf8.encode(jsonEncode(_katalog)), 200);
    });
    final pakete = await Inhalte.katalog();
    expect(pakete.single.titel, 'Englisch');
    expect(await Inhalte.istNeu(pakete.single), isTrue);
    expect((await Inhalte.neue()).length, 1);
  });

  test('wrong password and offline give plain messages', () async {
    Inhalte.client = MockClient((r) async => http.Response('', 401));
    await expectLater(() => Inhalte.katalog(),
        throwsA(isA<InhalteFehler>().having((e) => e.text, 'text', contains('Passwort'))));
    Inhalte.client = MockClient((r) async => throw const SocketException('weg'));
    Inhalte.aufloesbar = (host) async => false; // flight mode: no names at all
    await expectLater(() => Inhalte.katalog(),
        throwsA(isA<InhalteFehler>().having((e) => e.text, 'text', contains('Flugmodus'))));
    expect(await Inhalte.neue(), isEmpty); // offline: nothing new, no crash
  });

  test('wrong address and silent server are told apart from no internet',
      () async {
    Inhalte.client = MockClient((r) async => throw const SocketException('weg'));
    Inhalte.aufloesbar = (host) async => host == 'example.com';
    await expectLater(
        () => Inhalte.katalog(),
        throwsA(isA<InhalteFehler>().having(
            (e) => e.text, 'text', contains('„example.org“ gibt es nicht'))));
    Inhalte.aufloesbar = (host) async => true;
    await expectLater(
        () => Inhalte.katalog(),
        throwsA(isA<InhalteFehler>()
            .having((e) => e.text, 'text', contains('antwortet nicht'))));
  });

  test('a damaged package is rejected before anything is replaced', () async {
    Inhalte.client = MockClient((r) async => http.Response.bytes([1, 2, 3], 200));
    final p = Paket.fromJson(_katalog['pakete']!.first);
    await expectLater(() => Inhalte.laden(p),
        throwsA(isA<InhalteFehler>().having((e) => e.text, 'text', contains('beschädigt'))));
  });

  test('a package whose lists were deleted can be loaded again', () async {
    final liste = File('test/fixtures/definition_format.json').readAsStringSync();
    final titel = (jsonDecode(liste) as Map)['title'] as String;
    final p = Paket.fromJson({..._katalog['pakete']!.first, 'inhalt': [titel]});
    SharedPreferences.setMockInitialValues({'paket_englisch': p.version});
    await Ablage.uebernehmen([listeLesen(liste)], paket: 'englisch');
    expect(await Inhalte.installierteVersion(p), p.version);
    expect(await Inhalte.istNeu(p), isFalse);

    final l = (await Ablage.listen()).single;
    await Ablage.listeLoeschen(l.nr);
    expect(await Inhalte.installierteVersion(p), isNull); // "Laden" again
    expect(await Inhalte.istNeu(p), isFalse); // but no hint on the start page
  });

  test('https only', () {
    expect(Inhalte.adressePruefen('http://example.org/'), isNotNull);
    expect(Inhalte.adressePruefen('https://example.org/heftpilot/2026-27-5c/'), isNull);
  });

  test('parents account page is next to the class folder', () {
    // class folder directly below the domain, with and without slash
    expect(Inhalte.kontoAdresse('https://example.org/schule-2026-27-5c/'),
        'https://example.org/konto/');
    expect(Inhalte.kontoAdresse('https://example.org/schule-2026-27-5c'),
        'https://example.org/konto/');
    // class folder below a path
    expect(Inhalte.kontoAdresse('https://example.org/heftpilot/2026-27-5c/'),
        'https://example.org/heftpilot/konto/');
    expect(Inhalte.kontoAdresse(' https://example.org/heftpilot/schule-2026-27-5c '),
        'https://example.org/heftpilot/konto/');
    // no class folder, no https, no address
    expect(Inhalte.kontoAdresse('https://example.org/'), isNull);
    expect(Inhalte.kontoAdresse('https://example.org'), isNull);
    expect(Inhalte.kontoAdresse('http://example.org/heftpilot/2026-27-5c/'), isNull);
    expect(Inhalte.kontoAdresse('https://'), isNull);
    expect(Inhalte.kontoAdresse(''), isNull);
  });

  test('updating a package replaces only its lists', () async {
    final liste = File('test/fixtures/definition_format.json').readAsStringSync();
    await Ablage.uebernehmen([listeLesen(liste)]); // imported by hand
    await Ablage.uebernehmen([listeLesen(liste)], paket: 'englisch');
    expect((await Ablage.listen()).length, 2);
    await Ablage.uebernehmen([listeLesen(liste)], paket: 'englisch');
    final listen = await Ablage.listen();
    expect(listen.length, 2);
    expect(listen.where((l) => l.paket == 'englisch').length, 1);
    expect(listen.where((l) => l.paket == null).length, 1);
  });

  test('class folder from the address', () {
    expect(_zugang.klasse, '2026-27-5c');
    expect(const ServerZugang('https://example.org/x/5c/', 'u', 'p').klasse, '5c');
  });

  test('a package from the server is loaded with its id and class', () async {
    final liste = File('test/fixtures/definition_format.json').readAsBytesSync();
    final a = Archive()..addFile(ArchiveFile('1.json', liste.length, liste));
    final zip = ZipEncoder().encodeBytes(a);
    final p = Paket.fromJson({
      ..._katalog['pakete']!.first,
      'sha256': sha256.convert(zip).toString(),
    });
    Inhalte.client = MockClient((r) async => http.Response.bytes(zip, 200));
    expect(await Inhalte.laden(p), 1);
    final l = (await Ablage.listen()).single;
    expect(l.paket, 'englisch');
    expect(l.klasse, '2026-27-5c');
    expect(await Inhalte.installierteVersion(p), p.version);
  });
}
