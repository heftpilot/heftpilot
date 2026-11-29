import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/daten/inhalt.dart';
import 'package:heftpilot/daten/listenstand.dart';
import 'package:heftpilot/daten/schluessel.dart';
import 'package:heftpilot/utilities/reise.dart';
import 'package:heftpilot/utilities/wortkasten.dart';

import 'hilfen.dart';

Liste liste(String titel) =>
    Liste(nr: 1, schluessel: '5c|$titel', titel: titel, klasse: '5c');

List<Karte> karten(String dok, int n, {Richtung? richtung}) => [
      for (var i = 0; i < n; i++)
        Karte(
            frage: '$dok $i',
            antworten: const ['a'],
            klasse: '5c',
            dokument: dok,
            schluessel: 'k$i',
            richtung: richtung),
    ];

/// Makes cards sicher (box 3): right twice.
Future<void> sicher(Iterable<Karte> k) async {
  for (final karte in k) {
    await Wortkasten.antwort(karte, true);
    await Wortkasten.antwort(karte, true);
  }
}

void main() {
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('heftpilot_stand');
    await testUmgebung(tmp);
  });

  tearDown(() => testEnde(tmp));

  group('Sachfach-Liste', () {
    final k = [...karten('geo/a', 10)];
    Listenstand stand() => Listenstand(liste('Geographie: Karten'), k, const [
          Teil(von: 0, bis: 4),
          Teil(von: 5, bis: 9),
        ]);

    test('ein geschaffter Teil bringt einen Stern, nicht den Stempel der Liste',
        () async {
      await sicher(k.take(5));
      final a = await stand().auswerten();
      expect(a.neueStempel, isEmpty);
      expect(a.neuerStern, isTrue);
      expect(Reise.hatStern(stand().teilSchluessel(stand().teile.first)), isTrue);
      expect(Reise.hatStern(stand().teilSchluessel(stand().teile.last)), isFalse);
      // a second time: the star is not new
      expect((await stand().auswerten()).neuerStern, isFalse);
    });

    test('Stempel der Liste bei 90 % aller Karten', () async {
      await sicher(k.take(9));
      final a = await stand().auswerten();
      expect(a.neueStempel.single.schluessel, '5c|Geographie: Karten');
      expect(a.neueStempel.single.kapitel, 'Geographie: Karten');
      expect(stand().geschafft, isTrue);
      expect(stand().stempelOffen, isFalse);
    });

    test('weniger als 3 Karten: nie ein Stempel', () async {
      final zwei = karten('geo/b', 2);
      await sicher(zwei);
      final s = Listenstand(liste('Geographie: kurz'), zwei, const []);
      expect((await s.auswerten()).neueStempel, isEmpty);
      expect(s.stempelOffen, isFalse);
    });
  });

  group('Vokabelliste mit Heftseiten', () {
    List<Karte> seitenKarten(Richtung r) => [
          ...karten('englisch/s1', 4, richtung: r),
          ...karten('englisch/s2', 4, richtung: r),
        ];
    const teile = [
      Teil(von: 0, bis: 3, dokument: 'englisch/s1', titel: 'Heft S. 1'),
      Teil(von: 4, bis: 7, dokument: 'englisch/s2', titel: 'Heft S. 2'),
    ];

    test('jede Seite ein eigener Stempel, mehrere auf einmal', () async {
      final k = seitenKarten(Richtung.hin);
      final s = Listenstand(liste('Englisch → Deutsch'), k, teile);
      expect(s.seitenStempel, isTrue);
      expect(s.naechsteSeite!.name, 'Heft S. 2'); // the most recent one
      await sicher(k);
      final a = await s.auswerten();
      expect(a.neueStempel.map((x) => x.kapitel),
          ['Englisch → Deutsch · Heft S. 1', 'Englisch → Deutsch · Heft S. 2']);
      expect(a.neuerStern, isFalse);
      expect(s.seitenMitStempel, 2);
      expect(s.geschafft, isTrue);
    });

    test('ein Stempel je Seite für beide Richtungen', () async {
      final hin = seitenKarten(Richtung.hin);
      final zurueck = seitenKarten(Richtung.zurueck);
      await sicher(hin.take(4));
      final a = await Listenstand(liste('Englisch → Deutsch'), hin, teile)
          .auswerten();
      expect(a.neueStempel.single.schluessel, '5c|seite:englisch/s1');

      await sicher(zurueck.take(4));
      final s = Listenstand(liste('Deutsch → Englisch'), zurueck, teile);
      expect((await s.auswerten()).neueStempel, isEmpty);
      expect(s.seiteGeschafft(s.teile.first), isTrue);
    });

    test('Bezug für das Ergebnis: Seite beim Teil, sonst ganze Liste', () {
      final k = seitenKarten(Richtung.hin);
      final s = Listenstand(liste('Englisch → Deutsch'), k, teile);
      expect(s.bezug(s.teile.last).$2.length, 4);
      expect(s.bezug(null).$2.length, 8);
      expect(s.rundenSchluessel(s.teile.last), '5c|Englisch → Deutsch#englisch/s2');
    });

    test('Vokabelliste ohne Seiten-Dokumente: Stempel für die ganze Liste',
        () async {
      final k = karten('eigen:Vokabeln → Deutsch', 3);
      final s = Listenstand(liste('Vokabeln → Deutsch'), k, const []);
      expect(s.seitenStempel, isFalse);
      await sicher(k);
      expect((await s.auswerten()).neueStempel, hasLength(1));
    });
  });
}
