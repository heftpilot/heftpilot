import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/daten/listendatei.dart';
import 'package:heftpilot/main.dart';
import 'package:heftpilot/utilities/demo.dart';
import 'package:heftpilot/utilities/inhalte.dart';
import 'package:heftpilot/widgets/eltern_page.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'hilfen.dart';

const _eigene = ServerZugang('https://example.org/heftpilot/5c-2026', 'u', 'p');

/// A server with the demo class: catalogue (format 2) and one package.
MockClient _server({List<Uri>? anfragen, bool aus = false}) {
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
  return MockClient((r) async {
    anfragen?.add(r.url);
    if (aus) throw const SocketException('weg');
    final basic = 'Basic ${base64Encode(utf8.encode('demo:${Demo.passwort}'))}';
    if (r.headers['Authorization'] != basic ||
        !r.url.path.contains(Demo.klasse)) {
      return http.Response('', 401);
    }
    if (r.url.path.endsWith('katalog.json')) {
      return http.Response.bytes(utf8.encode(jsonEncode(katalog)), 200);
    }
    return http.Response.bytes(zip, 200);
  });
}

void main() {
  late Directory tmp;
  ServerZugang? aktuell;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('heftpilot_demo');
    await testUmgebung(tmp);
    aktuell = null;
    Inhalte.zugangFuerTests = () => aktuell;
    Inhalte.zugangSetzenFuerTests = (z) async => aktuell = z;
    Inhalte.aufloesbar = (host) async => true;
  });
  tearDown(() async {
    Inhalte.zugangFuerTests = null;
    Inhalte.zugangSetzenFuerTests = null;
    await testEnde(tmp);
  });

  test('the demo access: address, user, password, class folder', () {
    expect(Demo.adresse, 'https://www.heftpilot.de/demo-2026-27-5x/');
    expect(Demo.benutzer, 'demo');
    expect(Demo.zugang.klasse, 'demo-2026-27-5x');
    expect(Demo.istDemo(Demo.zugang), isTrue);
    expect(Demo.istDemo(_eigene), isFalse);
    expect(Demo.istDemo(null), isFalse);
    expect(Inhalte.adressePruefen(Demo.adresse), isNull); // https
  });

  group('entering the demo class', () {
    test('enters the access and loads the lists of the demo class', () async {
      final anfragen = <Uri>[];
      Inhalte.client = _server(anfragen: anfragen);
      final n = await Inhalte.demoEintragen();
      expect(n, 1);
      expect(Demo.istDemo(aktuell), isTrue);
      final l = (await Ablage.listen()).single;
      expect(l.klasse, Demo.klasse);
      expect(l.paket, 'englisch');
      // only the demo folder was asked
      expect(anfragen.every((u) => u.path.startsWith('/${Demo.klasse}/')), isTrue);
      expect(anfragen.first.path, endsWith('katalog.json'));
    });

    test('with a class of its own entered it does nothing and says so',
        () async {
      aktuell = _eigene;
      Inhalte.client = _server();
      await expectLater(
          Inhalte.demoEintragen(),
          throwsA(isA<InhalteFehler>()
              .having((e) => e.text, 'text', contains('eigene Klasse'))));
      expect(aktuell, _eigene); // untouched
      expect(await Ablage.listen(), isEmpty);
    });

    test('offline: the access is taken back, nothing stays, try again later',
        () async {
      Inhalte.client = _server(aus: true);
      await expectLater(Inhalte.demoEintragen(), throwsA(isA<InhalteFehler>()));
      expect(aktuell, isNull);
      expect(await Ablage.listen(), isEmpty);
      // later with a connection it works
      Inhalte.client = _server();
      expect(await Inhalte.demoEintragen(), 1);
      expect(Demo.istDemo(aktuell), isTrue);
    });

    test('entering twice does not duplicate the lists', () async {
      Inhalte.client = _server();
      await Inhalte.demoEintragen();
      await Inhalte.demoEintragen();
      expect(await Ablage.listen(), hasLength(1));
    });
  });

  group('taking the demo class away', () {
    test('its lists and access go; own lists and the progress stay',
        () async {
      Inhalte.client = _server();
      await Inhalte.demoEintragen();
      // a class of its own and a list loaded by hand
      await Ablage.uebernehmen([
        listeLesen('{"title":"Eigene Klasse: Liste"}', klasse: '5c')
      ], paket: 'mathe');
      await Ablage.uebernehmen([listeLesen('{"title":"Von Hand"}')]);
      final demoListe =
          (await Ablage.listen()).firstWhere((l) => l.klasse == Demo.klasse);
      await Ablage.sternHinzu('${demoListe.schluessel}#x');
      await Ablage.zeitAddieren('2026-10-16', 60);

      await Inhalte.demoEntfernen();
      expect(aktuell, isNull);
      final rest = await Ablage.listen();
      expect(rest.map((l) => l.titel).toSet(), {'Eigene Klasse: Liste', 'Von Hand'});
      expect(await Ablage.faecher(), isNot(contains('englisch')));
      // what the child has achieved stays
      expect(await Ablage.sterne(), isNotEmpty);
      expect((await Ablage.uebungstage()).length, 1);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('paket_englisch'), isNull);
    });

    test('does nothing when the entered class is not the demo class',
        () async {
      aktuell = _eigene;
      await Ablage.uebernehmen([
        listeLesen('{"title":"Eigene Klasse: Liste"}', klasse: '5c')
      ], paket: 'mathe');
      await Inhalte.demoEntfernen();
      expect(aktuell, _eigene);
      expect(await Ablage.listen(), hasLength(1));
    });
  });

  group('start page', () {
    void hoch(WidgetTester t) {
      t.view.physicalSize = const Size(800, 3000);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
    }

    Future<void> warten(WidgetTester t) async {
      for (var i = 0; i < 40; i++) {
        await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
        await t.pump();
      }
    }

    testWidgets('a new installation offers the demo class, a tap loads it',
        (t) async {
      hoch(t);
      Inhalte.client = _server();
      await t.pumpWidget(const HeftpilotApp());
      await warten(t);
      expect(find.text('Demo-Klasse ausprobieren'), findsOneWidget);
      expect(find.text(Demo.hinweis), findsOneWidget);

      await t.tap(find.text('Demo-Klasse ausprobieren'));
      await warten(t);
      expect(find.text('Demo-Klasse ausprobieren'), findsNothing);
      expect(Demo.istDemo(aktuell), isTrue);
      expect((await t.runAsync(Ablage.listen))!, hasLength(1));
      // the note that these are example contents
      expect(find.text(Demo.hinweis), findsOneWidget);
    });

    testWidgets('the demo button comes before the note about an invitation',
        (t) async {
      hoch(t);
      Inhalte.client = _server();
      await t.pumpWidget(const HeftpilotApp());
      await warten(t);
      expect(find.text('Erst mal anschauen? Die Demo-Klasse zeigt, wie es geht.'),
          findsOneWidget);
      final knopf = t.getTopLeft(find.text('Demo-Klasse ausprobieren')).dy;
      final einladung =
          t.getTopLeft(find.textContaining('Du brauchst eine Einladung')).dy;
      expect(knopf, lessThan(einladung));
    });

    testWidgets('with a class of its own there is no demo button', (t) async {
      hoch(t);
      aktuell = _eigene;
      Inhalte.client = _server();
      await t.pumpWidget(const HeftpilotApp());
      await warten(t);
      expect(find.text('Demo-Klasse ausprobieren'), findsNothing);
      expect(find.byKey(const ValueKey('start-zugang-vorhanden')), findsNothing);
    });

    testWidgets('a connected class without contents is told so, kindly',
        (t) async {
      hoch(t);
      aktuell = _eigene;
      Inhalte.client = _server();
      await t.pumpWidget(const HeftpilotApp());
      await warten(t);
      expect(find.byKey(const ValueKey('start-leer')), findsOneWidget);
      expect(find.textContaining('per WhatsApp schicken'), findsOneWidget);
      // no number from the server: no button, and no talk of an invitation
      expect(find.byKey(const ValueKey('start-whatsapp')), findsNothing);
      expect(find.textContaining('Du brauchst eine Einladung'), findsNothing);
    });

    testWidgets('a failed load says why and the button stays', (t) async {
      hoch(t);
      Inhalte.client = _server(aus: true);
      await t.pumpWidget(const HeftpilotApp());
      await warten(t);
      await t.tap(find.text('Demo-Klasse ausprobieren'));
      await warten(t);
      expect(find.textContaining('antwortet nicht'), findsWidgets);
      expect(find.text('Demo-Klasse ausprobieren'), findsOneWidget);
      expect(aktuell, isNull);
    });
  });

  group('parents area', () {
    Future<void> oeffnen(WidgetTester t) async {
      t.view.physicalSize = const Size(800, 5000);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.runAsync(() async {
        await SharedPreferences.getInstance().then((p) => p.setString('elternPin', '1234'));
      });
      await t.runAsync(() => testUmgebung(tmp, einstellungen: {'elternPin': '1234'}));
      await t.pumpWidget(const MaterialApp(home: ElternPage()));
      await t.pump();
      await t.enterText(find.byType(TextField), '1234');
      for (var i = 0; i < 5; i++) {
        await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
        await t.pump();
      }
    }

    testWidgets('no server: "Demo-Klasse" can be entered', (t) async {
      await oeffnen(t);
      expect(find.text('Demo-Klasse'), findsOneWidget);
      expect(find.textContaining('tippen zum Eintragen'), findsOneWidget);
    });

    testWidgets('a class of its own: the demo class is offered under '
        '"Inhalte und Fächer", the class stays', (t) async {
      aktuell = _eigene;
      await oeffnen(t);
      await t.tap(find.text('Inhalte und Fächer'));
      await t.pumpAndSettle();
      expect(find.textContaining('Nicht möglich'), findsNothing);
      expect(find.textContaining('tippen zum Eintragen'), findsOneWidget);
    });

    testWidgets('demo entered: can be removed', (t) async {
      aktuell = Demo.zugang;
      await oeffnen(t);
      await t.tap(find.text('Inhalte und Fächer'));
      await t.pumpAndSettle();
      expect(find.textContaining('tippen zum Entfernen'), findsOneWidget);
    });
  });
}
