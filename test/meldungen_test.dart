import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/daten/inhalt.dart';
import 'package:heftpilot/daten/listendatei.dart';
import 'package:heftpilot/utilities/demo.dart';
import 'package:heftpilot/utilities/inhalte.dart';
import 'package:heftpilot/utilities/meldungen.dart';
import 'package:heftpilot/widgets/melde_knopf.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'hilfen.dart';

const _klasse = '2026-27-demo';

Future<List<Karte>> _liste({String? paket}) async {
  await Ablage.uebernehmen([
    listeLesen(
        jsonEncode({
          'title': 'Geographie: Luftbilder',
          'words': [
            {
              'word': 'Was ist ein Luftbild?',
              'definition': 'Ein Foto von oben',
              'dokument': 'geographie/s1',
              'schluessel': 'luftbild',
            },
            {
              'word': 'Was ist ein Senkrechtbild?',
              'definition': 'Ein Foto von direkt oben',
              'dokument': 'geographie/s1',
              'schluessel': 'senkrecht',
            },
          ],
        }),
        klasse: _klasse)
  ], paket: paket);
  final l = [...await Ablage.listen(), ...await Ablage.probeListen()].single;
  return Ablage.karten(l.nr);
}

void main() {
  late Directory tmp;
  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('heftpilot_meldungen');
    await testUmgebung(tmp);
    Meldungen.an = true;
  });
  tearDown(() => testEnde(tmp));

  group('Meldungen', () {
    test('eine Meldung speichert Grund, Karte und Paketversion – sonst nichts',
        () async {
      SharedPreferences.setMockInitialValues({'paket_geographie': 'abc123'});
      final k = (await _liste(paket: 'geographie')).first;
      final ort = (await Meldungen.ort(k))!;
      expect(ort.klasse, _klasse);
      expect(ort.paketVersion, 'abc123');

      Meldungen.jetzt = () => DateTime(2026, 12, 10);
      expect(await Meldungen.melden(k, ort, MeldeGrund.rechtschreibung), isTrue);

      final alle = await Meldungen.alle();
      expect(alle, hasLength(1));
      final m = alle.single;
      expect(m.grund, MeldeGrund.rechtschreibung);
      expect(m.frage, 'Was ist ein Luftbild?');
      expect(m.karte, 'luftbild');
      expect(m.paketVersion, 'abc123');
      expect(m.datum, '2026-12-10');
      expect(
          m.kennung,
          matches(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-'
              r'[89ab][0-9a-f]{3}-[0-9a-f]{12}$')));
      expect(await Meldungen.anzahl(), 1);
    });

    test('je Karte und Paketversion nur einmal; neue Version darf wieder',
        () async {
      SharedPreferences.setMockInitialValues({'paket_geographie': 'v1'});
      final k = (await _liste(paket: 'geographie')).first;
      var ort = (await Meldungen.ort(k))!;
      expect(await Meldungen.melden(k, ort, MeldeGrund.fehlt), isTrue);
      expect(await Meldungen.schonGemeldet(k, ort), isTrue);
      expect(await Meldungen.melden(k, ort, MeldeGrund.heftAnders), isFalse);
      expect(await Meldungen.anzahl(), 1);

      SharedPreferences.setMockInitialValues({'paket_geographie': 'v2'});
      ort = (await Meldungen.ort(k))!;
      expect(await Meldungen.melden(k, ort, MeldeGrund.heftAnders), isTrue);
      expect(await Meldungen.anzahl(), 2);
    });

    test('löschen: einzeln und alle; Lernstand bleibt unberührt', () async {
      final karten = await _liste(paket: 'geographie');
      for (final k in karten) {
        await Meldungen.melden(
            k, (await Meldungen.ort(k))!, MeldeGrund.passtNicht);
      }
      final lernstandVorher = await Ablage.lernstaende();
      final erste = (await Meldungen.alle()).first;
      await Meldungen.loeschen(erste.kennung);
      expect(await Meldungen.anzahl(), 1);
      await Meldungen.alleLoeschen();
      expect(await Meldungen.anzahl(), 0);
      expect(await Ablage.lernstaende(), lernstandVorher);
    });

    test('Entwürfe der Moderatoren und Karten ohne Datenbank: nicht meldbar',
        () async {
      final probe = (await _liste(paket: '${Liste.probePraefix}entwurf')).first;
      expect(await Meldungen.ort(probe), isNull);
      expect(await Meldungen.ort(const Karte(frage: 'lose')), isNull);
    });

    test('Bericht: Frage, Grund, Kennung – keine Namen', () async {
      final k = (await _liste(paket: 'geographie')).first;
      await Meldungen.melden(
          k, (await Meldungen.ort(k))!, MeldeGrund.heftAnders);
      final text = Meldungen.bericht(await Meldungen.alle());
      expect(text, contains('Was ist ein Luftbild?'));
      expect(text, contains('Steht in meinem Heft anders'));
      expect(text, contains(_klasse));
      expect(text, startsWith('Heftpilot – gemeldete Fehler in Karten'));
    });

    test('Exportdatei: Format des Servers, ohne Frage und Namen', () async {
      SharedPreferences.setMockInitialValues({'paket_geographie': 'abc123'});
      final karten = await _liste(paket: 'geographie');
      for (final k in karten) {
        await Meldungen.melden(
            k, (await Meldungen.ort(k))!, MeldeGrund.heftAnders);
      }
      final dateien = Meldungen.exportDateien(await Meldungen.alle());
      expect(dateien, hasLength(1));
      final j = jsonDecode(dateien.single) as Map<String, dynamic>;
      expect(j['format'], 'heftpilot-meldungen');
      expect(j['version'], 1);
      expect(j['klasse'], _klasse);
      final ms = j['meldungen'] as List;
      expect(ms, hasLength(2));
      final m = ms.cast<Map<String, dynamic>>().firstWhere(
          (x) => x['schluessel'] == 'luftbild');
      expect(m['dokument'], 'geographie/s1');
      expect(m['richtung'], isNull);
      expect(m['paket'], 'abc123');
      expect(m['grund'], 'heft_anders');
      expect(m.keys, isNot(contains('frage')));
      expect(dateien.single, isNot(contains('Was ist ein Luftbild')));
    });

    test('Exportdatei: höchstens 200 Meldungen je Datei', () {
      final viele = [
        for (var i = 0; i < 450; i++)
          Meldung(
              kennung: 'k$i',
              klasse: 'a',
              dokument: 'd',
              karte: 's$i',
              liste: 'l',
              titel: 't',
              frage: 'f',
              grund: MeldeGrund.fehlt,
              datum: '2026-12-10')
      ];
      final d = Meldungen.exportDateien(viele);
      expect(d, hasLength(3));
      expect((jsonDecode(d.last)['meldungen'] as List), hasLength(50));
    });

    test('Exportdatei: Demo-Klasse wird ausgelassen', () {
      const demo = Meldung(
          kennung: 'k',
          klasse: Demo.klasse,
          dokument: 'd',
          karte: 's',
          liste: 'l',
          titel: 't',
          frage: 'f',
          grund: MeldeGrund.fehlt,
          datum: '2026-12-10');
      expect(Meldungen.exportDateien([demo]), isEmpty);
    });

    test('Rückmeldung: bestätigt und „kein Fehler“, jede nur einmal', () async {
      final karten = await _liste(paket: 'geographie');
      final ids = <String>[];
      for (final k in karten) {
        await Meldungen.melden(
            k, (await Meldungen.ort(k))!, MeldeGrund.passtNicht);
      }
      for (final m in await Meldungen.alle()) {
        ids.add(m.kennung);
      }
      final json = jsonEncode({
        'format': 'heftpilot-meldungen-stand',
        'version': 1,
        'bestaetigt': [ids[0], 'fremde-kennung'],
        'kein_fehler': [ids[1]],
      });
      final r = await Meldungen.neueRueckmeldungen(_klasse, json);
      expect(r, hasLength(2));
      expect(r.first.richtig, isTrue);
      expect(r.first.text, contains('Du hattest recht'));
      expect(r.last.text, contains('Diesmal stimmte es doch'));

      await Meldungen.alsGezeigt(r);
      expect(await Meldungen.neueRueckmeldungen(_klasse, json), isEmpty);
      // other class: not ours
      expect(await Meldungen.neueRueckmeldungen('andere', json), isEmpty);
    });

    test('Rückmeldung: kaputte oder fehlende Datei heißt „nichts Neues“',
        () async {
      final k = (await _liste(paket: 'g')).first;
      await Meldungen.melden(k, (await Meldungen.ort(k))!, MeldeGrund.fehlt);
      expect(await Meldungen.neueRueckmeldungen(_klasse, null), isEmpty);
      expect(await Meldungen.neueRueckmeldungen(_klasse, '{kaputt'), isEmpty);
      expect(await Meldungen.neueRueckmeldungen(_klasse, '[1]'), isEmpty);
      expect(
          await Meldungen.neueRueckmeldungen(
              _klasse, jsonEncode({'format': 'anderes'})),
          isEmpty);
    });

    test('Adresse zum Einreichen: Klasse im Link, nie die Meldungen', () {
      final u = Meldungen.einreichAdresse(const ServerZugang(
          'https://www.heftpilot.de/gap-2026-27-5x/', 'b', 'p'))!;
      expect(u.toString(),
          'https://www.heftpilot.de/konto/meldungen/neu?klasse=gap-2026-27-5x');
      expect(
          Meldungen.einreichAdresse(const ServerZugang(
              'http://www.heftpilot.de/x/', 'b', 'p')),
          isNull);
      expect(
          Meldungen.einreichAdresse(const ServerZugang(
              'https://www.heftpilot.de/${Demo.klasse}/', 'b', 'p')),
          isNull);
      expect(Meldungen.einreichAdresse(null), isNull);
    });

    test('Schalter: Standard an, merkt sich die Wahl', () async {
      SharedPreferences.setMockInitialValues({});
      Meldungen.an = false;
      await Meldungen.laden();
      expect(Meldungen.an, isTrue);
      await Meldungen.setzen(false);
      Meldungen.an = true;
      await Meldungen.laden();
      expect(Meldungen.an, isFalse);
    });

    test('Datenbank der Version 4 wird aufgerüstet, nichts geht verloren',
        () async {
      await Ablage.schliessen();
      final datei = p.join(tmp.path, 'v4.sqlite');
      final v4 = await databaseFactoryFfi.openDatabase(datei,
          options: OpenDatabaseOptions(
              version: 4,
              onCreate: (db, _) => Ablage.aufruestenFuerTests(db, 0, 4)));
      await v4.insert('favorit', {'schluessel': 'bleibt'});
      await v4.close();
      Ablage.pfadFuerTests = datei;
      expect(await Meldungen.anzahl(), 0);
      expect((await (await Ablage.db).query('favorit')).single['schluessel'],
          'bleibt');
    });
  });

  group('Knopf', () {
    Future<void> zeigen(WidgetTester t, Karte k) async {
      await t.pumpWidget(MaterialApp(
          home: Scaffold(body: MeldeKnopf(key: ValueKey(k), karte: k))));
      for (var i = 0; i < 5; i++) {
        await t.runAsync(() => Future<void>.delayed(
            const Duration(milliseconds: 100)));
        await t.pump();
      }
    }

    testWidgets('melden mit festem Grund, danach „Gemeldet“', (t) async {
      late Karte k;
      await t.runAsync(() async => k = (await _liste(paket: 'g')).first);
      await zeigen(t, k);
      expect(find.text('Hier stimmt was nicht'), findsOneWidget);

      await t.tap(find.text('Hier stimmt was nicht'));
      await t.pumpAndSettle();
      for (final g in MeldeGrund.values) {
        expect(find.text(g.text), findsOneWidget);
      }
      await t.tap(find.text('Etwas fehlt'));
      // database calls finish in real time, their follow-ups need a pump
      for (var i = 0; i < 8; i++) {
        await t.runAsync(() => Future<void>.delayed(
            const Duration(milliseconds: 100)));
        await t.pump(const Duration(milliseconds: 100));
      }

      expect(find.textContaining('Danke, gut aufgepasst!'), findsOneWidget);
      expect(find.text('Gemeldet'), findsOneWidget);
      late int n;
      await t.runAsync(() async => n = await Meldungen.anzahl());
      expect(n, 1);
    });

    testWidgets('ausgeschaltet: kein Knopf', (t) async {
      late Karte k;
      await t.runAsync(() async => k = (await _liste(paket: 'g')).first);
      Meldungen.an = false;
      await zeigen(t, k);
      expect(find.text('Hier stimmt was nicht'), findsNothing);
    });
  });
}
