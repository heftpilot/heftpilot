import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/main.dart';
import 'package:heftpilot/utilities/inhalte.dart';
import 'package:heftpilot/utilities/vorlesen.dart';
import 'package:heftpilot/vorschau/vorschau.dart';
import 'package:heftpilot/widgets/listen_seite.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

import 'hilfen.dart';

Vorschau? _aus(String adresse) =>
    Vorschau.ausAdresse(Uri.parse('https://example.org$adresse'));

List<int> _liste(String titel, String dokument) => utf8.encode(jsonEncode({
      'title': titel,
      'art': 'eintrag',
      'words': [
        for (final w in ['a', 'b', 'c'])
          {
            'word': '$w?',
            'definition': w.toUpperCase(),
            'dokument': dokument,
            'schluessel': '$dokument-$w',
            'richtung': 'hin',
          }
      ],
    }));

/// A preview server: catalogue and ZIP with two lists, or one error.
MockClient _server({http.Response? fehler, String? eintrag}) {
  final a = Archive();
  for (final (name, titel, dok) in [
    ('1.json', 'Mathematik: Runden', 'mathe/2026-10-06-runden'),
    ('2.json', 'Mathematik: Brüche', 'mathe/2026-10-08-brueche'),
  ]) {
    final b = _liste(titel, dok);
    a.addFile(ArchiveFile(name, b.length, b));
  }
  final zip = ZipEncoder().encodeBytes(a);
  final katalog = {
    'format': 1,
    'pakete': [
      {
        'id': 'mathe',
        'titel': 'Mathematik',
        'version': 'v',
        'datei': 'pakete/mathe.zip',
        'inhalt': [],
      }
    ],
    if (eintrag != null) 'vorschau': {'eintrag': eintrag},
  };
  return MockClient((r) async {
    if (fehler != null) return fehler;
    return r.url.path.endsWith('katalog.json')
        ? http.Response.bytes(utf8.encode(jsonEncode(katalog)), 200)
        : http.Response.bytes(zip, 200);
  });
}

http.Response _json(Object j, int status) =>
    http.Response.bytes(utf8.encode(jsonEncode(j)), status);

void main() {
  group('preview address', () {
    test('without basis: the normal app', () {
      expect(_aus('/konto/app-vorschau/'), isNull);
      expect(_aus('/konto/app-vorschau/?eintrag=mathe/x'), isNull);
    });

    test('basis and entry of the preview are taken', () {
      final v = _aus('/konto/app-vorschau/?basis=/konto/vorschau/e/12/'
          '&eintrag=mathe/2026-10-06-runden')!;
      expect(v.gueltig, isTrue);
      expect(v.basis, '/konto/vorschau/e/12/');
      expect(v.eintrag, 'mathe/2026-10-06-runden');
      expect(_aus('/?basis=/konto/vorschau/d/7/')!.eintrag, isNull);
      expect(_aus('/?basis=/konto/vorschau/d/7/&eintrag=')!.eintrag, isNull);
    });

    test('only the path of the preview, no other address', () {
      for (final basis in [
        'https://example.com/konto/vorschau/e/1/',
        '//example.com/konto/vorschau/e/1/',
        '/konto/vorschau/e/1', // no slash at the end
        '/konto/vorschau/',
        '/konto/vorschau/e/../../admin/',
        '/konto/vorschau/e//1/',
        '/konto/andere/e/1/',
        '/konto/vorschau/e/1/?x=1',
      ]) {
        final v = _aus('/?basis=${Uri.encodeQueryComponent(basis)}')!;
        expect(v.gueltig, isFalse, reason: basis);
      }
    });

    test('the built web app is only the preview; a debug run without basis '
        'is the normal app', () {
      final ohne = Uri.parse('https://example.org/konto/app-vorschau/');
      expect(Vorschau.imBrowser(ohne, release: true)!.gueltig, isFalse);
      expect(Vorschau.imBrowser(ohne, release: false), isNull);
      final mit = ohne.replace(queryParameters: {'basis': '/konto/vorschau/e/1/'});
      expect(Vorschau.imBrowser(mit, release: true)!.gueltig, isTrue);
      expect(Vorschau.imBrowser(mit, release: false)!.gueltig, isTrue);
    });

    test('settings of the preview live in memory only', () async {
      final vorher = SharedPreferencesStorePlatform.instance;
      addTearDown(() => SharedPreferencesStorePlatform.instance = vorher);
      Vorschau.nichtsSpeichern();
      expect(SharedPreferencesStorePlatform.instance,
          isA<InMemorySharedPreferencesStore>());
    });
  });

  group('preview page', () {
    late Directory tmp;
    late http.Client vorher;
    setUp(() {
      tmp = Directory.systemTemp.createTempSync('heftpilot_vorschau');
      vorher = Inhalte.client;
      Vorlesen.autoAn = false; // no speech engine in a test
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
              const MethodChannel('flutter_tts'), (call) async => 1);
    });
    tearDown(() async {
      Inhalte.client = vorher;
      Vorschau.aktuell = null;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('flutter_tts'), null);
      Vorlesen.autoAn = true;
      await testEnde(tmp);
    });

    Future<void> warten(WidgetTester t) async {
      for (var i = 0; i < 30; i++) {
        await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
        await t.pump();
      }
    }

    Future<void> zeigen(WidgetTester t, Vorschau v,
        {MockClient? server}) async {
      Inhalte.client = server ?? _server();
      Vorschau.aktuell = v;
      await t.runAsync(() => testUmgebung(tmp));
      await t.pumpWidget(HeftpilotApp(vorschau: v));
      await warten(t);
    }

    Future<void> ende(WidgetTester t) async {
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 1)); // speech set-up
    }

    testWidgets('band on top, no navigation, no parents\' area', (t) async {
      await zeigen(t, const Vorschau('/konto/vorschau/e/1/'));
      expect(find.text('Vorschau – nichts wird gespeichert'), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.byType(NavigationRail), findsNothing);
      expect(find.text('Einstellungen'), findsNothing);
      await ende(t);
    });

    testWidgets('without an entry: all lists of the package', (t) async {
      await zeigen(t, const Vorschau('/konto/vorschau/e/1/'));
      expect(find.byType(ListenSeite), findsNothing);
      expect(find.text('Mathematik: Runden'), findsOneWidget);
      expect(find.text('Mathematik: Brüche'), findsOneWidget);
      await ende(t);
    });

    testWidgets('the entry opens straight away, without deleting; back to all '
        'lists', (t) async {
      await zeigen(
          t,
          const Vorschau('/konto/vorschau/e/1/',
              eintrag: 'mathe/2026-10-08-brueche'));
      expect(find.byType(ListenSeite), findsOneWidget);
      expect(find.text('Mathematik: Brüche'), findsWidgets);
      expect(find.byTooltip('Liste löschen'), findsNothing);
      expect(find.text('Vorschau – nichts wird gespeichert'), findsOneWidget);
      t.state<NavigatorState>(find.byType(Navigator).first).pop();
      await warten(t);
      expect(find.byType(ListenSeite), findsNothing);
      expect(find.text('Mathematik: Runden'), findsOneWidget);
      await ende(t);
    });

    testWidgets('the entry of the catalogue when the address has none',
        (t) async {
      await zeigen(t, const Vorschau('/konto/vorschau/e/1/'),
          server: _server(eintrag: 'mathe/2026-10-06-runden'));
      expect(find.byType(ListenSeite), findsOneWidget);
      expect(find.text('Mathematik: Runden'), findsWidgets);
      await ende(t);
    });

    testWidgets('401: the text of the server and the way to the login',
        (t) async {
      await zeigen(t, const Vorschau('/konto/vorschau/e/1/'),
          server: _server(
              fehler: _json({'text': 'Bitte bei Heftpilot anmelden.'}, 401)));
      expect(find.text('Bitte bei Heftpilot anmelden.'), findsOneWidget);
      expect(find.text('Anmelden'), findsOneWidget);
      await ende(t);
    });

    testWidgets('409: the errors of the draft are listed', (t) async {
      await zeigen(t, const Vorschau('/konto/vorschau/e/1/'),
          server: _server(
              fehler: _json({
            'text': 'Der Entwurf hat noch Fehler – erst beheben.',
            'fehler': ['Zeile 3: Antwort fehlt'],
          }, 409)));
      expect(find.text('Der Entwurf hat noch Fehler – erst beheben.'),
          findsOneWidget);
      expect(find.text('• Zeile 3: Antwort fehlt'), findsOneWidget);
      expect(find.text('Anmelden'), findsNothing);
      expect(find.text('Nochmal laden'), findsNothing);
      await ende(t);
    });

    testWidgets('404: the text of the server', (t) async {
      await zeigen(t, const Vorschau('/konto/vorschau/e/1/'),
          server: _server(fehler: _json({'text': 'Gibt es nicht.'}, 404)));
      expect(find.text('Gibt es nicht.'), findsOneWidget);
      await ende(t);
    });

    testWidgets('a foreign address is refused, nothing is fetched', (t) async {
      var abgerufen = false;
      await zeigen(t, const Vorschau('https://x/', gueltig: false),
          server: MockClient((r) async {
        abgerufen = true;
        return http.Response('', 200);
      }));
      expect(find.text('Diese Adresse ist keine Vorschau von Heftpilot.'),
          findsOneWidget);
      expect(abgerufen, isFalse);
      await ende(t);
    });
  });
}
