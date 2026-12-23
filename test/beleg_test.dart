import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/daten/inhalt.dart';
import 'package:heftpilot/daten/listendatei.dart';
import 'package:heftpilot/widgets/beleg_zeile.dart';
import 'package:heftpilot/widgets/melde_knopf.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'hilfen.dart';

const _klasse = '2026-27-demo';
const _satz = 'Tom goes by bus because his school is too far away.';

String _json({String? beleg = _satz}) => jsonEncode({
      'title': 'Reading',
      'words': [
        {
          'word': 'Warum fährt Tom mit dem Bus?',
          'definition': 'Seine Schule ist zu weit weg.',
          'dokument': 'englisch/2026-12-01',
          'schluessel': 'f1',
          if (beleg != null) 'beleg': beleg,
        },
        {
          'word': 'Ohne Beleg',
          'definition': 'Antwort',
          'dokument': 'englisch/2026-12-01',
          'schluessel': 'f2',
        },
      ],
    });

const _mehrfach = Karte(
  nr: 1,
  frage: 'Welche Organe gehören zum Verdauungssystem?',
  richtig: ['Mund', 'Magen'],
  antworten: ['Mund', 'Magen'],
  falsch: ['Lunge', 'Herz'],
  beleg: 'Der Mund und der Magen gehören dazu. | Die Lunge nicht.',
  klasse: 'k',
  dokument: 'bio/x',
  schluessel: 'v',
);

void main() {
  late Directory tmp;
  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('heftpilot_beleg');
    await testUmgebung(tmp);
  });
  tearDown(() => testEnde(tmp));

  group('Paket und Datenbank', () {
    test('beleg wird gelesen, ohne Feld bleibt er leer', () {
      final e = listeLesen(_json(), klasse: _klasse);
      expect(e.karten.first.beleg, _satz);
      expect(e.karten.first.belegSaetze, [_satz]);
      expect(e.karten.last.beleg, isNull);
      expect(e.karten.last.belegSaetze, isEmpty);
    });

    test('mehrere Sätze mit " | " werden einzeln geliefert', () {
      final e = listeLesen(_json(beleg: 'Eins. |  Zwei. | '), klasse: _klasse);
      expect(e.karten.first.belegSaetze, ['Eins.', 'Zwei.']);
    });

    test('der Beleg überlebt Speichern, Laden und die KI-Kopie', () async {
      await Ablage.uebernehmen([listeLesen(_json(), klasse: _klasse)],
          paket: 'g');
      final l = (await Ablage.listen()).single;
      final karten = await Ablage.karten(l.nr);
      expect(karten.first.beleg, _satz);
      expect(karten.last.beleg, isNull);
      const ki = Karte(
          frage: 'f',
          antworten: ['r'],
          beleg: 'Satz',
          kiFehler: KiFehler(falsch: 'x'));
      expect(ki.alsKiAktiv().beleg, 'Satz');
    });

    test('Datenbank der Version 6 wird aufgerüstet, Daten bleiben', () async {
      await Ablage.schliessen();
      final datei = p.join(tmp.path, 'v6.sqlite');
      final v6 = await databaseFactoryFfi.openDatabase(datei,
          options: OpenDatabaseOptions(
              version: 6,
              onCreate: (db, _) => Ablage.aufruestenFuerTests(db, 0, 6)));
      await v6.insert('favorit', {'schluessel': 'bleibt'});
      await v6.close();
      Ablage.pfadFuerTests = datei;
      await Ablage.uebernehmen([listeLesen(_json(), klasse: _klasse)],
          paket: 'g');
      final l = (await Ablage.listen()).single;
      expect((await Ablage.karten(l.nr)).first.beleg, _satz);
      expect((await (await Ablage.db).query('favorit')).single['schluessel'],
          'bleibt');
    });
  });

  group('Anzeige', () {
    testWidgets('Zeile mit Beleg: ein Satz', (t) async {
      await t.pumpWidget(const MaterialApp(
          home: Scaffold(
              body: BelegZeile(
                  karte: Karte(frage: 'f', beleg: _satz, antworten: ['a'])))));
      expect(find.text('So steht es im Text:'), findsOneWidget);
      expect(find.text(_satz), findsOneWidget);
    });

    testWidgets('zwei Sätze stehen untereinander', (t) async {
      await t.pumpWidget(const MaterialApp(
          home: Scaffold(body: BelegZeile(karte: _mehrfach))));
      final oben = t.getTopLeft(find.text('Der Mund und der Magen gehören dazu.'));
      final unten = t.getTopLeft(find.text('Die Lunge nicht.'));
      expect(unten.dy, greaterThan(oben.dy));
      expect(unten.dx, oben.dx);
    });

    testWidgets('ohne Beleg: nichts', (t) async {
      await t.pumpWidget(const MaterialApp(
          home: Scaffold(
              body: BelegZeile(karte: Karte(frage: 'f', antworten: ['a'])))));
      expect(find.textContaining('So steht es im Text'), findsNothing);
    });

    testWidgets('falsch gezeigte KI-Karte: erst die Auflösung zeigt den Beleg',
        (t) async {
      const ki = Karte(
          frage: 'f',
          kiAktiv: true,
          beleg: _satz,
          antworten: ['F'],
          kiFehler: KiFehler(falsch: 'F', richtig: 'R'));
      await t.pumpWidget(const MaterialApp(
          home: Scaffold(body: BelegZeile(karte: ki))));
      expect(find.textContaining('So steht es im Text'), findsNothing);
      await t.pumpWidget(const MaterialApp(
          home: Scaffold(body: KiAufloesung(karte: ki, erkannt: true))));
      expect(find.text('So steht es im Text:'), findsOneWidget);
      expect(find.text(_satz), findsOneWidget);
    });
  });
}
