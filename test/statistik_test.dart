import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/daten/gliederung.dart';
import 'package:heftpilot/daten/inhalt.dart';
import 'package:heftpilot/daten/listendatei.dart';
import 'package:heftpilot/daten/zaehler.dart';
import 'package:heftpilot/utilities/lernhilfe.dart';
import 'package:heftpilot/utilities/runden.dart';
import 'package:heftpilot/utilities/statistik.dart';
import 'package:heftpilot/utilities/statistik_laden.dart';
import 'package:heftpilot/utilities/wortkasten.dart';

import 'hilfen.dart';

KarteStand k(int fach,
    {bool faellig = false, int anzahl = 0, int falsch = 0, String? letzter, String dok = 'd'}) {
  final karte = Karte(
      frage: 'f$fach$anzahl$falsch',
      klasse: 'k',
      dokument: dok,
      schluessel: '$fach-$anzahl-$falsch-$letzter');
  return KarteStand(karte, fach, faellig,
      KartenZaehler(anzahl, falsch, null, letzter));
}

ListeStand liste(int nr, String fach, List<KarteStand> karten,
        {String? thema, List<String> dok = const [], String? datum}) =>
    ListeStand(
        Liste(
            nr: nr,
            schluessel: 'l$nr',
            titel: 'Liste $nr',
            thema: thema,
            dokumente: dok,
            datum: datum),
        fach,
        karten);

void main() {
  group('difficult cards', () {
    test('wrong 3+ times, no more right than wrong, not yet sure', () {
      expect(istSchwierig(const KartenZaehler(3, 3, null, null), 1), isTrue);
      expect(istSchwierig(const KartenZaehler(6, 3, null, null), 2), isTrue);
      // more right than wrong
      expect(istSchwierig(const KartenZaehler(7, 3, null, null), 2), isFalse);
      // only twice wrong
      expect(istSchwierig(const KartenZaehler(2, 2, null, null), 1), isFalse);
      // sure: drops out
      expect(istSchwierig(const KartenZaehler(6, 3, null, null), 3), isFalse);
      expect(istSchwierig(KartenZaehler.keiner, 0), isFalse);
    });

    test('the most difficult first, equal ones by the latest practice', () {
      final a = k(1, anzahl: 5, falsch: 4, letzter: '2026-10-01');
      final b = k(1, anzahl: 4, falsch: 3, letzter: '2026-10-09');
      final c = k(1, anzahl: 4, falsch: 3, letzter: '2026-10-05');
      final nicht = k(1, anzahl: 9, falsch: 2);
      final r = schwierigsteKarten([nicht, c, b, a], 3);
      expect(r, [a, b, c]);
      expect(schwierigsteKarten([nicht, c, b, a], 1), [a]);
    });
  });

  group('numbers of a group', () {
    test('sure, known, practised, never, due, difficult', () {
      final b = bilanzVon([
        k(5),
        k(3),
        k(2, faellig: true),
        k(1, faellig: true, anzahl: 3, falsch: 3),
        k(0),
        k(0),
      ]);
      expect((b.gesamt, b.sicher, b.gekonnt, b.geuebt, b.nie), (6, 2, 1, 1, 2));
      expect((b.faellig, b.schwierig), (2, 1));
      expect(b.anteilSicher, closeTo(1 / 3, 1e-9));
      expect(bilanzVon([]).anteilSicher, 0);
      expect((b + b).gesamt, 12);
    });
  });

  group('weeks', () {
    // Friday 16 Oct 2026; this week is Mon 12 to Sun 18
    final heute = DateTime(2026, 10, 16);

    test('days, minutes and rounds of this week and of the weeks before', () {
      final w = wochen(const [
        TagesZeit('2026-10-12', 600, 20),
        TagesZeit('2026-10-14', 61, 5),
        TagesZeit('2026-10-11', 300, 10), // Sunday before: last week
        TagesZeit('2026-09-15', 120, 3), // four weeks before
        TagesZeit('2026-09-01', 999, 99), // too long ago
      ], {
        '2026-10-14': 2,
        '2026-10-15': 1, // rounds only (no time): still a practice day
      }, heute);
      expect(w.length, 5);
      expect(w[0].montag, DateTime(2026, 10, 12));
      expect((w[0].tage, w[0].sekunden, w[0].minuten, w[0].runden), (3, 661, 12, 3));
      expect((w[1].tage, w[1].minuten, w[1].runden), (1, 5, 0));
      expect((w[2].tage, w[3].tage), (0, 0));
      expect((w[4].tage, w[4].minuten), (1, 2));
    });

    test('a week without anything is empty, not missing', () {
      final w = wochen(const [], {}, heute);
      expect(w.map((x) => x.tage), [0, 0, 0, 0, 0]);
    });

    test('Monday and Sunday belong to their own week', () {
      expect(wochen(const [], {}, DateTime(2026, 10, 12)).first.montag,
          DateTime(2026, 10, 12));
      expect(wochen(const [], {}, DateTime(2026, 10, 18)).first.montag,
          DateTime(2026, 10, 12));
    });
  });

  group('occasion', () {
    final heute = DateTime(2026, 10, 16);
    final a = liste(1, 'Geo', [k(5), k(1), k(0)], thema: 't1');
    final b = liste(2, 'Geo', [k(3, dok: 'g/x'), k(0, dok: 'g/y')],
        dok: ['g/x', 'g/y']);
    final c = liste(3, 'Geo', [k(0)], thema: 't9');

    test('cards of the topics, and of single entries only those', () {
      const h = Hervorhebung('h', 'Schulaufgabe', '2026-10-19', ['t1'], ['g/x']);
      final s = anlassStand(h, [a, b, c], heute);
      expect(s.listen.map((l) => l.liste.nr), [1, 2]);
      expect(s.karten.length, 4); // 3 of the topic + 1 entry
      expect(s.tageBis, 3);
      expect(s.bilanz.sicher, 2);
      expect(s.unsicher.length, 2);
      expect(s.meisteUnsichere!.liste.nr, 1);
    });

    test('days left: today and past', () {
      const h = Hervorhebung('h', 'A', '2026-10-16', ['t1'], []);
      expect(anlassStand(h, [a], heute).tageBis, 0);
      const alt = Hervorhebung('h', 'A', '2026-10-10', ['t1'], []);
      expect(anlassStand(alt, [a], heute).tageBis, -6);
    });
  });

  group('suggestions: today', () {
    final heute = DateTime(2026, 10, 16);
    const h = Hervorhebung('h', 'Schulaufgabe Geographie', '2026-10-19', ['t1'], []);

    test('in this order, at most one per kind and three lines', () {
      final a = liste(1, 'Geographie', [k(5), k(1, faellig: true), k(0)], thema: 't1');
      final b = liste(2, 'Englisch', [
        k(2, faellig: true),
        k(2, faellig: true, anzahl: 4, falsch: 4),
        k(1, faellig: true, anzahl: 5, falsch: 3),
      ]);
      final c = liste(3, 'Englisch', [k(0), k(0)], datum: '2026-10-10');
      final v = vorschlaegeVon(
          anlaesse: [anlassStand(h, [a, b, c], heute)], listen: [a, b, c]);
      expect(v.length, 3);
      expect(v[0].art, VorschlagArt.anlass);
      expect(v[0].text, 'Schulaufgabe Geographie in 3 Tagen – 33 % sicher');
      expect(v[0].liste!.liste.nr, 1);
      expect(v[0].karten.length, 2);
      expect(v[1].art, VorschlagArt.faellig);
      expect(v[1].text, '3 fällige Karten in Liste 2');
      expect(v[2].art, VorschlagArt.schwierig);
      expect(v[2].text, '2 schwierige Karten in Englisch');
      expect(v[2].karten.first.zaehler.falsch, 4);
    });

    test('difficult cards are counted per package, not per subject title', () {
      Liste mit(int nr, String paket) => Liste(
          nr: nr, schluessel: 'l$nr', titel: 'L$nr', paket: paket);
      ListeStand l(int nr, String paket, int falsch) => ListeStand(
          mit(nr, paket), 'Englisch', [
        for (var i = 0; i < falsch; i++) k(1, anzahl: 4 + i, falsch: 3 + i % 2, letzter: 'x$nr$i')
      ]);
      // two packages with the same title: 2 + 2 difficult cards. Counted per
      // subject title they would be 4 "in Englisch", per package 2 each.
      final a = l(1, 'englisch', 2), b = l(2, 'englisch2', 2);
      final v = vorschlaegeVon(anlaesse: const [], listen: [a, b]);
      final s = v.firstWhere((x) => x.art == VorschlagArt.schwierig);
      expect(s.text, '2 schwierige Karten in Englisch');
      expect(s.karten.length, 2);
    });

    test('the fourth kind comes when there is room: new, not yet practised', () {
      final alt = liste(1, 'Englisch', [k(0), k(0)], datum: '2026-10-01');
      final neuer = liste(2, 'Englisch', [k(0)], datum: '2026-10-12');
      final markiert = liste(3, 'Englisch', [k(0)], datum: '2026-09-01');
      final geuebt = liste(4, 'Englisch', [k(0), k(2)]);
      var v = vorschlaegeVon(anlaesse: const [], listen: [alt, neuer, geuebt]);
      expect(v.single.text, 'Neu: Liste 2'); // latest date
      v = vorschlaegeVon(
          anlaesse: const [], listen: [alt, neuer, markiert], neu: {'l3'});
      expect(v.single.text, 'Neu: Liste 3'); // marked "Neu" first
    });

    test('an occasion further away than 14 days, or all sure, gives no line',
        () {
      const fern = Hervorhebung('h', 'Fern', '2026-11-20', ['t1'], []);
      final a = liste(1, 'G', [k(1), k(5)], thema: 't1');
      expect(
          vorschlaegeVon(
                  anlaesse: [anlassStand(fern, [a], heute)], listen: [a])
              .where((x) => x.art == VorschlagArt.anlass),
          isEmpty);
      final sicher = liste(2, 'G', [k(5), k(4)], thema: 't1');
      expect(
          vorschlaegeVon(
              anlaesse: [anlassStand(h, [sicher], heute)],
              listen: [sicher]),
          isEmpty);
    });

    test('words: today, tomorrow, in n days; one card in the singular', () {
      expect(tageBisText(0), 'heute');
      expect(tageBisText(1), 'morgen');
      expect(tageBisText(5), 'in 5 Tagen');
      final a = liste(1, 'G', [k(2, faellig: true)]);
      expect(vorschlaegeVon(anlaesse: const [], listen: [a]).single.text,
          '1 fällige Karte in Liste 1');
    });

    test('nothing to do: no suggestion', () {
      final a = liste(1, 'G', [k(5), k(4)]);
      expect(vorschlaegeVon(anlaesse: const [], listen: [a]), isEmpty);
    });
  });

  group('outline with numbers', () {
    test('every level adds up', () {
      const l1 = Liste(nr: 1, schluessel: 'a', titel: 'A', paket: 'e', heft: 1, thema: 't1');
      const l2 = Liste(nr: 2, schluessel: 'b', titel: 'B', paket: 'e', heft: 1, thema: 't2');
      final baum = gliederungBauen(
        listen: [l1, l2],
        fachTitel: {'e': 'Englisch'},
        hefte: const [Heft('e', 1, 'Heft', 'seite')],
        themen: const [
          Thema('e', 't1', 1, '1', 'X', '1 X'),
          Thema('e', 't2', 1, '2', 'Y', '2 Y'),
        ],
      );
      final f = auswerten(baum, {
        1: [k(5), k(0)],
        2: [k(1, anzahl: 3, falsch: 3), k(2)],
      }).single;
      expect(f.bilanz.gesamt, 4);
      expect(f.hefte.single.bilanz.sicher, 1);
      expect(f.hefte.single.themen.map((t) => t.bilanz.gesamt), [2, 2]);
      expect(f.hefte.single.themen[1].listen.single.fach, 'Englisch');
      expect(f.schwierigste(10).length, 1);
      expect(f.karten.length, 4);
    });
  });

  group('loaded from the device', () {
    late Directory tmp;
    setUp(() async {
      tmp = await Directory.systemTemp.createTemp('heftpilot_stat2');
      await testUmgebung(tmp);
      Lernhilfe.aktiv = true;
    });
    tearDown(() => testEnde(tmp));

    test('lists, outline, counts and occasions come together', () async {
      const gl = PaketGliederung('Geographie', [
        Heft('geo', 1, 'Heft', 'datum')
      ], [
        Thema('geo', 't1', 1, '1', 'Die Erde', '1 Die Erde'),
      ]);
      await Ablage.uebernehmen([
        listeLesen(
            '{"title":"Geographie: Erde","art":"eintrag","ort":{"heft":1,'
            '"thema":"t1","reihenfolge":1},"words":['
            '{"word":"a?","definition":"A","dokument":"g/e","schluessel":"a"},'
            '{"word":"b?","definition":"B","dokument":"g/e","schluessel":"b"},'
            '{"word":"c?","definition":"C","dokument":"g/e","schluessel":"c"}]}',
            klasse: 'k')
      ], paket: 'geo', gliederung: gl);
      await Ablage.hervorhebungenErsetzen(
          [const Hervorhebung('h', 'Schulaufgabe', '2026-10-19', ['t1'], [])]);

      final karten = await Ablage.karten((await Ablage.listen()).single.nr);
      for (var i = 0; i < 3; i++) {
        await Wortkasten.antwort(karten[0], false, jetzt: DateTime(2026, 10, 14));
      }
      await Wortkasten.antwort(karten[1], true, jetzt: DateTime(2026, 10, 14));
      await Ablage.zeitAddieren('2026-10-14', 300);
      await Runden.rundeZaehlen(jetzt: DateTime(2026, 10, 14));

      final d = await StatistikDaten.laden(jetzt: DateTime(2026, 10, 16));
      expect(d.faecher.single.knoten.titel, 'Geographie');
      expect(d.bilanz.gesamt, 3);
      expect((d.bilanz.nie, d.bilanz.geuebt, d.bilanz.gekonnt), (1, 1, 1));
      expect(d.bilanz.schwierig, 1);
      expect(d.faecher.single.schwierigste(10).single.zaehler.falsch, 3);
      expect(d.anlaesse.single.tageBis, 3);
      final w = d.wochenListe.first;
      expect((w.tage, w.minuten, w.runden), (1, 5, 1));
      final v = d.vorschlaege;
      expect(v.first.art, VorschlagArt.anlass);
      expect(v.first.text, startsWith('Schulaufgabe in 3 Tagen – 0 % sicher'));
      expect(v.map((x) => x.art), contains(VorschlagArt.schwierig));
    });
  });
}
