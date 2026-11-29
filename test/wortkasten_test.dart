import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/daten/inhalt.dart';
import 'package:heftpilot/daten/schluessel.dart';
import 'package:heftpilot/utilities/lernhilfe.dart';
import 'package:heftpilot/utilities/wortkasten.dart';

import 'hilfen.dart';

Karte karte(String frage, {int nr = 0}) => Karte(
    nr: nr,
    frage: frage,
    dokument: 'englisch/s1',
    schluessel: vokabelSchluessel(frage, 'x'),
    richtung: Richtung.hin);

void main() {
  final woerter = [for (var i = 0; i < 104; i++) karte('w$i', nr: i)];
  final heute = DateTime(2026, 10, 4);
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('heftpilot_wk');
    await testUmgebung(tmp);
    Lernhilfe.aktiv = true;
  });

  tearDown(() => testEnde(tmp));

  test('a long list is practised in rounds of 12: wrong ones come back, '
      'the rest of the places go to new cards', () async {
    final erste = Wortkasten.runde(woerter, zufall: Random(1), jetzt: heute);
    expect(erste.length, 12);
    expect(erste.toSet().length, 12);
    // all 12 answered: 6 right, 6 wrong
    for (var i = 0; i < 12; i++) {
      await Wortkasten.antwort(erste[i], i < 6, jetzt: heute);
    }
    // same day: the 6 wrong ones (box 1) are due again, plus 6 new
    final zweite = Wortkasten.runde(woerter, zufall: Random(2), jetzt: heute);
    expect(zweite.length, 12);
    final falsche = erste.sublist(6).toSet();
    expect(zweite.where(falsche.contains).length, 6);
    expect(zweite.where((w) => Wortkasten.fach(w) == 0).length, 6);
  });

  test('round 1 of a long list: twelve new cards', () async {
    final liste = woerter.take(30).toList();
    final erste = Wortkasten.runde(liste, zufall: Random(3), jetzt: heute);
    expect(erste.length, 12);
    expect(erste.every((w) => Wortkasten.fach(w) == 0), isTrue);
  });

  test('round 2 after two mistakes: the two wrong ones and ten new ones, '
      'none of the ten that were right', () async {
    final liste = woerter.take(30).toList();
    final erste = Wortkasten.runde(liste, zufall: Random(4), jetzt: heute);
    for (var i = 0; i < 12; i++) {
      await Wortkasten.antwort(erste[i], i >= 2, jetzt: heute);
    }
    final falsche = erste.take(2).toSet();
    final richtige = erste.skip(2).toSet();
    final zweite = Wortkasten.runde(liste, zufall: Random(5), jetzt: heute);
    expect(zweite.length, 12);
    expect(zweite.where(falsche.contains).length, 2);
    expect(zweite.where(richtige.contains), isEmpty);
    expect(zweite.where((w) => Wortkasten.fach(w) == 0).length, 10);
  });

  test('everything seen once and nothing due: the cards not seen the '
      'longest come first', () async {
    final liste = woerter.take(30).toList();
    for (var i = 0; i < 30; i++) {
      // all today, card i answered at minute i
      await Wortkasten.antwort(liste[i], true,
          jetzt: DateTime(2026, 10, 4, 8, i));
    }
    final runde = Wortkasten.runde(liste,
        zufall: Random(6), jetzt: DateTime(2026, 10, 4, 12));
    expect(runde.length, 12);
    expect(runde.toSet(), liste.take(12).toSet());
  });

  test('known cards that are not due: those right today only fill up last',
      () async {
    final liste = woerter.take(14).toList();
    final gestern = DateTime(2026, 10, 3, 9);
    for (var i = 0; i < 12; i++) {
      // box 3 yesterday: not due before in three days, not right today
      await Wortkasten.antwort(liste[i], true, jetzt: gestern);
      await Wortkasten.antwort(liste[i], true, jetzt: gestern);
    }
    for (var i = 12; i < 14; i++) {
      await Wortkasten.antwort(liste[i], true, jetzt: heute); // box 2, today
    }
    final runde = Wortkasten.runde(liste, zufall: Random(7), jetzt: heute);
    expect(runde.length, 12);
    expect(runde.toSet(), liste.take(12).toSet());
    expect(Wortkasten.heuteRichtig(liste[13], heute), isTrue);
    expect(Wortkasten.heuteRichtig(liste[0], heute), isFalse);
  });

  test('a list of at most 12 cards: always all of them', () async {
    final liste = woerter.take(12).toList();
    for (final w in liste.take(5)) {
      await Wortkasten.antwort(w, true, jetzt: heute);
    }
    final runde = Wortkasten.runde(liste, zufall: Random(8), jetzt: heute);
    expect(runde.toSet(), liste.toSet());
  });

  test('boxes: right up, wrong one down with the learning aid, to 1 without',
      () async {
    final w = woerter.first;
    for (var i = 0; i < 3; i++) {
      await Wortkasten.antwort(w, true, jetzt: heute);
    }
    expect(Wortkasten.fach(w), 4); // new → 2 → 3 → 4
    expect(Wortkasten.sicher(w), isTrue);
    await Wortkasten.antwort(w, false, jetzt: heute);
    expect(Wortkasten.fach(w), 3);
    Lernhilfe.aktiv = false;
    await Wortkasten.antwort(w, false, jetzt: heute);
    expect(Wortkasten.fach(w), 1);
  });

  test('flashcards count up to "gekonnt", never "sicher", and never lower',
      () async {
    final w = woerter.first;
    for (var i = 0; i < 3; i++) {
      await Wortkasten.antwort(w, true,
          jetzt: heute, bisFach: Wortkasten.bisFachKarteikarten);
    }
    expect(Wortkasten.fach(w), 2);
    expect(Wortkasten.sicher(w), isFalse);
    await Wortkasten.antwort(w, true, jetzt: heute); // written
    await Wortkasten.antwort(w, true,
        jetzt: heute, bisFach: Wortkasten.bisFachKarteikarten);
    expect(Wortkasten.fach(w), 3); // a flashcard keeps the box
  });

  test('way to the stamp: cards still to make sicher', () async {
    final zehn = woerter.sublist(0, 10);
    expect(Wortkasten.stempelFehlt(zehn, 0.9), 9);
    for (final w in zehn.take(4)) {
      await Wortkasten.antwort(w, true, jetzt: heute); // box 2
    }
    expect(Wortkasten.bisMorgen(zehn), 4);
    for (final w in zehn.take(4)) {
      await Wortkasten.antwort(w, true, jetzt: heute); // box 3: sicher
    }
    expect(Wortkasten.stempelFehlt(zehn, 0.9), 5);
    expect(Wortkasten.stempelFortschritt(zehn, 0.9), closeTo(4 / 9, 1e-9));
  });

  test('higher boxes wait longer', () async {
    final w = woerter.first;
    await Wortkasten.antwort(w, true, jetzt: heute); // new → box 2: 1 day
    expect(Wortkasten.faellig(w, jetzt: heute), isFalse);
    expect(
        Wortkasten.faellig(w, jetzt: heute.add(const Duration(days: 1))),
        isTrue);
  });

  test('progress survives re-import (keyed by stable key, not number)',
      () async {
    await Wortkasten.antwort(karte('dog', nr: 7), true);
    expect(Wortkasten.fach(karte('dog', nr: 99)), 2);
    await Wortkasten.laden(); // read back from the database
    expect(Wortkasten.fach(karte('dog', nr: 99)), 2);
  });

  test('flashcards "Noch üben": at most one box down, also without the aid',
      () async {
    final w = woerter.first;
    for (var i = 0; i < 3; i++) {
      await Wortkasten.antwort(w, true, jetzt: heute);
    }
    Lernhilfe.aktiv = false;
    await Wortkasten.antwort(w, false, jetzt: heute, sanft: true);
    expect(Wortkasten.fach(w), 3);
    await Wortkasten.antwort(woerter[1], false, jetzt: heute, sanft: true);
    expect(Wortkasten.fach(woerter[1]), 1); // new card: practised once
  });

  test('short lists: all words', () {
    final kurz = woerter.sublist(0, 12);
    expect(Wortkasten.runde(kurz).length, 12);
  });
}
