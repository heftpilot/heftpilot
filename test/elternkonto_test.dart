import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/utilities/demo.dart';
import 'package:heftpilot/utilities/elternkonto.dart';
import 'package:heftpilot/utilities/inhalte.dart';
import 'package:heftpilot/utilities/statistik_laden.dart';
import 'package:heftpilot/widgets/eltern_page.dart';

import 'hilfen.dart';

void main() {
  final start = Uri.parse('https://example.org/konto/');
  KontoZiel ziel(String url, {bool hauptseite = true}) =>
      Elternkonto.ziel(url, start: start, hauptseite: hauptseite);

  group('the app signs in by itself', () {
    const z = ServerZugang('https://example.org/heftpilot/2026-27-5c/', 'u', 'p');
    final konto = Uri.parse('https://example.org/heftpilot/konto/');

    test('a real class opens the entry with its class, on its own server', () {
      expect('${Elternkonto.anmeldeAdresse(z, konto)}',
          'https://example.org/heftpilot/konto/app-anmelden?klasse=2026-27-5c');
    });

    test('never for the demo, another server, plain http or no access', () {
      expect(Elternkonto.anmeldeAdresse(Demo.zugang, Uri.parse('https://www.heftpilot.de/konto/')),
          isNull);
      expect(Elternkonto.anmeldeAdresse(null, konto), isNull);
      expect(
          Elternkonto.anmeldeAdresse(z, Uri.parse('https://other.example/konto/')),
          isNull);
      expect(
          Elternkonto.anmeldeAdresse(z, Uri.parse('http://example.org/heftpilot/konto/')),
          isNull);
      expect(
          Elternkonto.anmeldeAdresse(
              const ServerZugang('https://example.org/', 'u', 'p'), konto),
          isNull);
    });
  });

  group('access of the account', () {
    const echt = ServerZugang(
        'https://www.heftpilot.de/2026-27-5c/', 'u', 'p');
    const andererHost = ServerZugang('https://other.example/x/5c/', 'u', 'p');

    test('a real class opens its own account', () {
      expect(Elternkonto.kontoZugang(echt, [Demo.zugang, andererHost]), echt);
    });

    test('demo active: the first real class of the same server', () {
      expect(
          Elternkonto.kontoZugang(Demo.zugang, [andererHost, Demo.zugang, echt]),
          echt);
    });

    test('demo active without a real class: the demo, and none stays none',
        () {
      expect(Elternkonto.kontoZugang(Demo.zugang, [Demo.zugang, andererHost]),
          Demo.zugang);
      expect(Elternkonto.kontoZugang(null, [echt]), isNull);
    });
  });

  group('files to hand on', () {
    test('the two files of the account are shareable, others are not', () {
      bool t(String u) => Elternkonto.istTeilbar(Uri.parse(u));
      expect(t('https://example.org/konto/bearbeiten/fotos.pdf?klasse=5c&fotos=1,2'), isTrue);
      expect(t('https://example.org/konto/scans/ab12/datei'), isTrue);
      expect(t('https://example.org/heftpilot/konto/scans/7/datei'), isTrue);
      expect(t('https://example.org/konto/scans/'), isFalse);
      expect(t('https://example.org/konto/anleitung.pdf'), isFalse);
      expect(t('https://example.org/konto/bearbeiten/'), isFalse);
    });

    test('they go to the app, not to the system browser', () {
      expect(ziel('https://example.org/konto/scans/ab12/datei'), KontoZiel.teilen);
      expect(ziel('https://example.org/konto/bearbeiten/fotos.pdf?klasse=5c'),
          KontoZiel.teilen);
      // another server: still outside
      expect(ziel('https://other.example/konto/scans/ab12/datei'), KontoZiel.aussen);
      // another file named "datei" stays a download for the system
      expect(ziel('https://example.org/konto/herunterladen'), KontoZiel.aussen);
    });

    test('the file name comes from the header, cleaned', () {
      String n(String? k, [String? typ]) => Elternkonto.dateiName(k, typ);
      expect(n('attachment; filename="Seite 1.jpg"'), 'Seite 1.jpg');
      expect(n("attachment; filename*=UTF-8''Gr%C3%B6%C3%9Fe.pdf"), 'Größe.pdf');
      expect(n('attachment; filename="../../x.pdf"'), 'x.pdf');
      expect(n(null, 'application/pdf'), 'heftseite.pdf');
      expect(n('', 'image/png'), 'heftseite.png');
      expect(n('inline', 'image/jpeg'), 'heftseite.jpg');
    });
  });

  group('where a link opens', () {
    test('pages of the own site stay in the app', () {
      expect(ziel('https://example.org/konto/'), KontoZiel.app);
      expect(ziel('https://example.org/konto/hochladen?klasse=5c'), KontoZiel.app);
      expect(ziel('https://example.org/konto/vorschau/e/12/'), KontoZiel.app);
      expect(ziel('https://example.org/datenschutz.html'), KontoZiel.app);
    });

    test('the connect link of the account is taken by the app itself', () {
      const code = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
      expect(
          ziel('heftpilot://verbinden?server=https://www.heftpilot.de&code=$code'),
          KontoZiel.verbinden);
      // a broken link or another address goes nowhere
      expect(ziel('heftpilot://verbinden?server=http://x.de&code=$code'),
          KontoZiel.nichts);
      expect(ziel('heftpilot://anderes'), KontoZiel.nichts);
    });

    test('other sites, other ports and plain http go out', () {
      expect(ziel('https://www.youtube.com/watch?v=abc'), KontoZiel.aussen);
      expect(ziel('https://commons.wikimedia.org/wiki/File:x.jpg'), KontoZiel.aussen);
      expect(ziel('https://claude.ai/'), KontoZiel.aussen);
      expect(ziel('https://example.org.evil.test/konto/'), KontoZiel.aussen);
      expect(ziel('https://other.example.org/konto/'), KontoZiel.aussen);
      expect(ziel('https://example.org:8443/konto/'), KontoZiel.aussen);
      expect(ziel('http://example.org/konto/'), KontoZiel.aussen);
    });

    test('mail goes to the mail app', () {
      expect(ziel('mailto:hilfe@example.org'), KontoZiel.aussen);
    });

    test('downloads of the own site go out (the web view saves nothing)', () {
      expect(ziel('https://example.org/konto/daten/herunterladen'), KontoZiel.aussen);
      expect(ziel('https://example.org/konto/datei/17'), KontoZiel.aussen);
      expect(ziel('https://example.org/konto/entwurf/3.md'), KontoZiel.aussen);
      expect(ziel('https://example.org/konto/scan/9/original.PDF'), KontoZiel.aussen);
      expect(ziel('https://example.org/konto/export.zip'), KontoZiel.aussen);
      // a page whose name only starts like one is no download
      expect(ziel('https://example.org/konto/dateien'), KontoZiel.app);
    });

    test('other schemes open nowhere', () {
      expect(ziel('intent://scan/#Intent;scheme=zxing;end'), KontoZiel.nichts);
      expect(ziel('javascript:alert(1)'), KontoZiel.nichts);
      expect(ziel('file:///etc/hosts'), KontoZiel.nichts);
      expect(ziel('about:blank'), KontoZiel.nichts);
    });

    test('frames inside a page load what they need', () {
      expect(ziel('https://www.youtube-nocookie.com/embed/abc', hauptseite: false),
          KontoZiel.app);
      expect(ziel('about:blank', hauptseite: false), KontoZiel.app);
      expect(ziel('intent://x', hauptseite: false), KontoZiel.nichts);
    });
  });

  test('the user agent ends with the mark of the app', () {
    expect(Elternkonto.kennung('Mozilla/5.0 (Linux; Android 14) Chrome/130', '26.11.0'),
        'Mozilla/5.0 (Linux; Android 14) Chrome/130 HeftpilotApp/26.11.0');
    expect(Elternkonto.kennung(null, '26.11.0'), 'HeftpilotApp/26.11.0');
  });

  test('file types for the picker from accept', () {
    expect(Elternkonto.dateiTypen(['image/*', '.pdf']), ['image/*', 'application/pdf']);
    expect(Elternkonto.dateiTypen(['image/*,application/pdf']),
        ['image/*', 'application/pdf']);
    expect(Elternkonto.dateiTypen(['.JPG', '.jpeg', '.png']), ['image/jpeg', 'image/png']);
    expect(Elternkonto.dateiTypen([]), ['*/*']);
    expect(Elternkonto.dateiTypen(['', '.unbekannt']), ['*/*']);
    expect(Elternkonto.fotoMoeglich(['image/*', 'application/pdf']), isTrue);
    expect(Elternkonto.fotoMoeglich(['*/*']), isTrue);
    expect(Elternkonto.fotoMoeglich(['application/pdf']), isFalse);
  });

  group('entry in the parents\' area', () {
    late Directory tmp;
    setUp(() {
      tmp = Directory.systemTemp.createTempSync('heftpilot_konto');
      elternStatistikLader = () async => throw Exception('not here');
    });
    tearDown(() async {
      elternStatistikLader = StatistikDaten.laden;
      elternkontoInApp = true;
      Inhalte.zugangFuerTests = null;
      await testEnde(tmp);
    });

    Future<void> start(WidgetTester t) async {
      await t.runAsync(() => testUmgebung(tmp));
      Inhalte.zugangFuerTests = () => null;
      await t.pumpWidget(const MaterialApp(home: ElternPage()));
      await t.pump();
    }

    Future<void> pin(WidgetTester t, String ziffern) async {
      await t.enterText(find.byType(TextField), ziffern);
      await t.pump();
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await t.pump();
    }

    testWidgets('only after the PIN', (t) async {
      elternkontoInApp = true;
      await start(t);
      expect(find.text('Heftseiten pflegen'), findsNothing);
      await pin(t, '1234');
      expect(find.text('Heftseiten pflegen'), findsNothing); // entered once
      await pin(t, '1234');
      expect(find.text('Heftseiten pflegen'), findsOneWidget);
      expect(find.text('Elternkonto im Browser'), findsNothing);
      // the first entry, above the progress
      expect(t.getTopLeft(find.text('Heftseiten pflegen')).dy,
          lessThan(t.getTopLeft(find.text('Fortschritt')).dy));
    });

    testWidgets('not in the browser preview: there the browser opens it', (t) async {
      elternkontoInApp = false;
      await start(t);
      await pin(t, '1234');
      await pin(t, '1234');
      expect(find.text('Heftseiten pflegen'), findsNothing);
      expect(find.text('Elternkonto im Browser'), findsOneWidget);
    });
  });
}
