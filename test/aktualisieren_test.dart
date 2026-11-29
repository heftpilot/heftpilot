import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/main.dart';
import 'package:heftpilot/utilities/inhalte.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'hilfen.dart';

const _zugang = ServerZugang(
    'https://example.org/heftpilot/2026-27-5c', '5c-2026', 'geheim');

List<int> _zip() {
  final liste = File('test/fixtures/definition_format.json').readAsBytesSync();
  final a = Archive()..addFile(ArchiveFile('1.json', liste.length, liste));
  return ZipEncoder().encodeBytes(a);
}

String get _titel => (jsonDecode(
        File('test/fixtures/definition_format.json').readAsStringSync())
    as Map)['title'] as String;

/// A content server with one package of [version]; counts the downloads.
MockClient _server(String version, List<String> geholt) {
  final zip = _zip();
  final katalog = {
    'pakete': [
      {
        'id': 'englisch',
        'titel': 'Englisch',
        'version': version,
        'datei': 'pakete/englisch.zip',
        'sha256': sha256.convert(zip).toString(),
        'inhalt': [_titel],
      }
    ]
  };
  return MockClient((r) async {
    geholt.add(r.url.pathSegments.last);
    return r.url.path.endsWith('katalog.json')
        ? http.Response.bytes(utf8.encode(jsonEncode(katalog)), 200)
        : http.Response.bytes(zip, 200);
  });
}

void main() {
  late Directory tmp;
  late http.Client vorher;
  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('heftpilot_aktualisieren');
    await testUmgebung(tmp);
    Inhalte.zugangFuerTests = () => _zugang;
    vorher = Inhalte.client;
  });
  tearDown(() async {
    Inhalte.client = vorher;
    Inhalte.zugangFuerTests = null;
    await testEnde(tmp);
  });

  test('a changed version is loaded at once, an unchanged one is not '
      'fetched again', () async {
    final geholt = <String>[];
    Inhalte.client = _server('v1', geholt);
    expect(await Inhalte.jetztAktualisieren(), (1, 1));
    expect(geholt, ['katalog.json', 'englisch.zip']);

    geholt.clear();
    expect(await Inhalte.jetztAktualisieren(), (0, 0));
    expect(geholt, ['katalog.json']); // same version: no download

    geholt.clear();
    Inhalte.client = _server('v2', geholt);
    expect(await Inhalte.jetztAktualisieren(), (1, 1));
    expect(geholt, ['katalog.json', 'englisch.zip']);
    expect((await Ablage.listen()).single.paket, 'englisch');
  });

  test('it asks the server even right after the hourly check', () async {
    final geholt = <String>[];
    Inhalte.client = _server('v1', geholt);
    final jetzt = DateTime.now();
    SharedPreferences.setMockInitialValues(
        {'inhalte_geprueft': jetzt.toIso8601String()});
    expect(await Inhalte.neueWennFaellig(jetzt: jetzt), isEmpty);
    expect(geholt, isEmpty); // the hourly check waits
    expect(await Inhalte.jetztAktualisieren(), (1, 1)); // pulling does not
  });

  test('a switched-off subject is not loaded', () async {
    Inhalte.client = _server('v1', []);
    await Inhalte.abwaehlen('englisch', true);
    expect(await Inhalte.jetztAktualisieren(), (0, 0));
    expect(await Ablage.listen(), isEmpty);
  });

  test('offline: the plain message, nothing changes', () async {
    Inhalte.client =
        MockClient((r) async => throw const SocketException('weg'));
    Inhalte.aufloesbar = (host) async => false;
    addTearDown(() => Inhalte.aufloesbar = (host) async => true);
    await expectLater(
        Inhalte.jetztAktualisieren(),
        throwsA(isA<InhalteFehler>()
            .having((e) => e.text, 'text', contains('Flugmodus'))));
  });

  testWidgets('pulling the start page down loads and says so', (t) async {
    final geholt = <String>[];
    Inhalte.client = _server('v1', geholt);
    t.view.physicalSize = const Size(400, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    Future<void> warten() async {
      for (var i = 0; i < 30; i++) {
        await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
        await t.pump();
      }
    }

    // the start of the app already found and loaded nothing yet: load once
    await t.runAsync(() => Inhalte.jetztAktualisieren());
    await t.pumpWidget(const HeftpilotApp());
    await warten();
    geholt.clear();
    await t.fling(find.byType(CustomScrollView).first, const Offset(0, 400), 1500);
    await t.pump();
    await t.pump(const Duration(seconds: 1)); // the indicator's animation
    await warten();
    expect(geholt, contains('katalog.json'));
    expect(find.text('Alles aktuell.'), findsOneWidget);
    expect(find.byType(RefreshIndicator), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
}
