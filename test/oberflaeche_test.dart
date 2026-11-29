import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/daten/inhalt.dart';
import 'package:heftpilot/daten/schluessel.dart';
import 'package:heftpilot/widgets/antwort_chips.dart';
import 'package:heftpilot/widgets/einstellungen_seite.dart';
import 'package:heftpilot/widgets/karteikarte.dart';
import 'package:heftpilot/widgets/karteikarten_seite.dart';
import 'package:heftpilot/widgets/karten_uebersicht.dart';
import 'package:heftpilot/widgets/listen_kachel.dart';
import 'package:heftpilot/widgets/listen_seite.dart';
import 'package:heftpilot/widgets/schreiben_seite.dart';
import 'package:heftpilot/widgets/start_seite.dart';

Liste liste(int nr, String titel, {String? datum}) =>
    Liste(nr: nr, schluessel: 'k$nr', titel: titel, datum: datum);

Karte karte(String frage, List<String> antworten, {String? schluessel}) => Karte(
    frage: frage,
    antworten: antworten,
    dokument: 'englisch/s1',
    schluessel: schluessel ?? vokabelSchluessel(frage, antworten.join()),
    richtung: Richtung.hin);

void main() {
  group('Startseite (K7)', () {
    final listen = [
      liste(1, 'alt', datum: '2026-09-15'),
      liste(2, 'eigene'),
      liste(3, 'neu', datum: '2026-10-02'),
      liste(4, 'mittel', datum: '2026-09-30'),
    ];

    test('neueste Inhalte oben, ohne Datum unten', () {
      expect(startReihenfolge(listen, {}).map((l) => l.titel),
          ['neu', 'mittel', 'alt', 'eigene']);
    });

    test('Favoriten ganz oben', () {
      expect(startReihenfolge(listen, {'k2', 'k1'}).map((l) => l.titel),
          ['alt', 'eigene', 'neu', 'mittel']);
    });
  });

  group('Schreibrunde fortsetzen', () {
    final a = karte('dog', ['Hund']);
    final b = karte('cat', ['Katze']);
    final c = karte('cow', ['Kuh']);
    String stand(List<int> offen, {List<int> falsch = const []}) =>
        SchreibStand([a, b, c], offen, falsch, [0]).alsText();

    test('gleiche Karten, gleiche Reihenfolge, gleiche Zähler', () {
      final s = SchreibStand.lesen(stand([2, 1, 1], falsch: [1]), [c, b, a])!;
      expect(s.karten, [a, b, c]);
      expect([for (final i in s.offen) s.karten[i]], [c, b, b]);
      expect([for (final i in s.falsch) s.karten[i]], [b]);
      expect([for (final i in s.bewertet) s.karten[i]], [a]); // K18
    });

    test('nur eine erledigte Karte fehlt: weiter, die Runde wird kürzer', () {
      final s = SchreibStand.lesen(stand([1, 2]), [b, c])!;
      expect(s.karten, [b, c]);
      expect([for (final i in s.offen) s.karten[i]], [b, c]);
      expect(s.bewertet, isEmpty);
    });

    test('offene Karte fehlt, nichts offen, unlesbar: neu anfangen', () {
      expect(SchreibStand.lesen(stand([1, 2]), [a, b]), isNull);
      expect(SchreibStand.lesen(stand([]), [a, b, c]), isNull);
      expect(SchreibStand.lesen('{kaputt', [a, b, c]), isNull);
      expect(SchreibStand.lesen(null, [a, b, c]), isNull);
    });
  });

  test('„Auch möglich“: Antworten anderer Karten mit gleicher Frage', () {
    Karte vok(String frage, String antwort) => Karte(
        frage: frage,
        antworten: [antwort],
        dokument: 'englisch/s1',
        schluessel: vokabelSchluessel(frage, antwort),
        richtung: Richtung.hin);
    final she = vok('sie', 'she');
    final they = vok('sie (Mehrzahl)', 'they');
    final we = vok('wir', 'we');
    expect(auchMoeglich(she, [she, they, we]), ['they']);
  });

  test('Vorlese-Tempo und Online-Stimmen', () {
    expect(tempoName(0.2), 'sehr langsam');
    expect(tempoName(0.4), 'langsam');
    expect(tempoName(0.5), 'normal');
    expect(tempoName(0.6), 'schnell');
    expect(onlineStimme({'name': 'de-de-x-deb-network'}), isTrue);
    expect(onlineStimme({'name': 'Anna', 'network_required': '1'}), isTrue);
    expect(onlineStimme({'name': 'Anna'}), isFalse);
  });

  test('Kartentext passt sich der Länge an; Zeilenumbruch zählt wie 30', () {
    expect(kartenSchrift('dog'), (26, true));
    expect(kartenSchrift('a' * 41), (20, false));
    expect(kartenSchrift('kurz\nkurz'), (26, true));
    expect(kartenSchrift('a\nb\nc'), (20, false));
    expect(kartenSchrift('a' * 141), (16, false));
  });

  test('Fachfarbe aus dem Titel', () {
    expect(fachFarbe('Deutsch → Englisch'), const Color(0xFF2563EB));
    expect(fachFarbe('Deutsch: Grammatik'), const Color(0xFFF97316));
    expect(fachFarbe('Geographie: Karten'), const Color(0xFF16A34A));
    expect(fachFarbe('Französisch → Deutsch'), const Color(0xFF0EA5E9));
  });

  test('lange Antworten: über 60 Zeichen oder mit Zeilenumbruch', () {
    expect(langeAntwort('a' * 60), isFalse);
    expect(langeAntwort('a' * 61), isTrue);
    expect(langeAntwort('a\nb'), isTrue);
  });

  group('Kartenübersicht und Antwort-Chips (K16)', () {
    Future<void> zeigen(WidgetTester t, Karte k) => t.pumpWidget(
        MaterialApp(home: Scaffold(body: KartenUebersicht(k))));

    testWidgets('eine Antwort als Text, ohne Antwort keine Fläche', (t) async {
      await zeigen(t, karte('dog', ['Hund']));
      expect(find.text('Hund'), findsOneWidget);
      expect(find.byType(Chip), findsNothing);
      await zeigen(t, karte('leer', []));
      expect(find.byType(AntwortChips), findsNothing);
    });

    testWidgets('mehrere als Chips, Gleiches nur einmal', (t) async {
      await zeigen(t, karte('dog', ['Hund', 'der Hund', 'Hund']));
      expect(find.byType(Chip), findsNWidgets(2));
      expect(find.text('Hund'), findsOneWidget);
    });

    testWidgets('gleiche Antworten zählen als eine', (t) async {
      await zeigen(t, karte('dog', ['Hund', 'Hund']));
      expect(find.byType(Chip), findsNothing);
      expect(find.text('Hund'), findsOneWidget);
    });
  });
}
