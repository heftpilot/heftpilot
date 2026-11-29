import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/utilities/rechnen.dart';

void main() {
  final r = Random(42);

  int rechne(Aufgabe a) => switch (a.zeichen) {
        '+' => a.a + a.b,
        '−' => a.a - a.b,
        '·' => a.a * a.b,
        _ => a.a ~/ a.b,
      };

  test('every generated task is correct, whole-numbered and not negative', () {
    for (final b in Bereich.values) {
      for (var i = 0; i < 500; i++) {
        final a = Rechnen.aufgabe(b, zufall: r);
        if (!a.merkbar && a.rest == null) {
          // own display (sizes, time spans, estimates, …): checked below
          // via pruefe(loesung) and in the grade-4 test
        } else if (a.anzeige?.contains('+ ?') ?? false) {
          // 640 + ? = 1000: the answer is the missing addend
          expect(a.a + a.ergebnis, isIn([100, 1000, 10000]), reason: a.frage);
        } else if (a.rest != null) {
          expect(a.ergebnis * a.b + a.rest!, a.a, reason: a.frage);
          expect(a.rest! < a.b && a.rest! > 0, isTrue, reason: a.frage);
        } else {
          expect(a.ergebnis, rechne(a), reason: '${b.name}: ${a.frage}');
        }
        expect(a.pruefe(a.loesung.replaceAll(' ', '')), isTrue,
            reason: 'eigene Lösung wird akzeptiert: ${a.frage}');
        expect(a.ergebnis, greaterThanOrEqualTo(0), reason: a.frage);
        if (a.zeichen == ':' && a.merkbar) {
          expect(a.a % a.b, 0, reason: 'Division geht auf: ${a.frage}');
        }
      }
    }
  });

  test('ranges fit grade 5', () {
    for (var i = 0; i < 500; i++) {
      final e = Rechnen.aufgabe(Bereich.einmaleins, zufall: r);
      expect(e.a <= 10 && e.b <= 10, isTrue, reason: e.frage);
      final p = Rechnen.aufgabe(Bereich.plusMinus100, zufall: r);
      expect(p.a <= 100 && p.ergebnis <= 100, isTrue, reason: p.frage);
      final t = Rechnen.aufgabe(Bereich.plusMinus1000, zufall: r);
      expect(t.ergebnis <= 1000, isTrue, reason: t.frage);
    }
  });

  test('a times-table row keeps its factor', () {
    for (var i = 0; i < 200; i++) {
      final a = Rechnen.aufgabe(Bereich.einmaleins, reihe: 7, zufall: r);
      expect(a.a == 7 || a.b == 7, isTrue, reason: a.frage);
      final g = Rechnen.aufgabe(Bereich.geteilt, reihe: 7, zufall: r);
      expect(g.b, 7, reason: g.frage);
    }
  });

  test('a round has 15 different tasks and brings back tricky ones', () {
    Rechnen.schwierige = ['7·8', '6·9'];
    final runde = Rechnen.runde(Bereich.einmaleins, zufall: r);
    expect(runde.length, Rechnen.rundenLaenge);
    expect(runde.toSet().length, runde.length);
    expect(runde.map((a) => a.id), containsAll(['7·8', '6·9']));
  });

  test('ids round-trip', () {
    expect(Aufgabe.ausId('56:7')?.ergebnis, 8);
    expect(Aufgabe.ausId('340+270')?.ergebnis, 610);
  });

  test('grade-4 topics', () {
    for (var i = 0; i < 300; i++) {
      final m = Rechnen.aufgabe(Bereich.million, zufall: r);
      expect(m.ergebnis <= 1000000 && m.ergebnis >= 0, isTrue, reason: m.frage);
      final g = Rechnen.aufgabe(Bereich.groessen, zufall: r);
      expect(g.einheit, isNotNull);
      expect(g.frage.contains('?'), isTrue);
    }
    expect(zahlText(340000), '340 000');
    expect(zahlText(4200), '4200');
    expect(zahlText(1000000), '1 000 000');
  });

  test('remainder answers', () {
    const a = Aufgabe(47, ':', 6, 7, rest: 5, anzeige: '47 : 6 = ?');
    expect(a.pruefe('7R5'), isTrue);
    expect(a.pruefe('7'), isFalse);
    expect(a.pruefe('7R4'), isFalse);
    expect(a.vollstaendig, '47 : 6 = 7 R 5');
    const b = Aufgabe(56, ':', 7, 8);
    expect(b.pruefe('8'), isTrue);
    expect(b.pruefe('8R0'), isFalse);
  });

  test('LehrplanPLUS 3/4 additions', () {
    // comma notation
    const euro = Aufgabe(350, ':', 100, 350,
        komma: 2, anzeige: '350 ct = ? €', einheit: '€');
    expect(euro.pruefe('3,50'), isTrue);
    expect(euro.pruefe('3,5'), isTrue);
    expect(euro.pruefe('35'), isFalse);
    expect(euro.loesung, '3,50');
    for (var i = 0; i < 300; i++) {
      final u = Rechnen.aufgabe(Bereich.ueberschlag, zufall: r);
      expect(u.ergebnis % 100, 0, reason: u.frage);
      final z = Rechnen.aufgabe(Bereich.zeitspannen, zufall: r);
      expect(z.ergebnis % 5 == 0 && z.ergebnis >= 15 && z.ergebnis <= 180,
          isTrue, reason: z.frage);
      final s = Rechnen.aufgabe(Bereich.schriftlich, zufall: r);
      expect(s.ergebnis >= 0 && s.ergebnis <= 1000000, isTrue, reason: s.frage);
      if (s.zeichen == ':') {
        expect(s.ergebnis * s.b + (s.rest ?? 0), s.a, reason: s.frage);
        expect(s.b <= 10, isTrue, reason: 'Divisor bis 10: ${s.frage}');
      }
      final g = Rechnen.aufgabe(Bereich.groessen, zufall: r);
      expect(g.frage.contains(' t '), isFalse, reason: 'keine Tonnen: ${g.frage}');
    }
  });

  test('tasks survive saving (resume a round)', () {
    for (final b in Bereich.values) {
      for (var i = 0; i < 50; i++) {
        final a = Rechnen.aufgabe(b, zufall: r);
        final zurueck = Aufgabe.fromJson(a.toJson());
        expect(zurueck, a, reason: a.frage);
        expect(zurueck.loesung, a.loesung);
        expect(zurueck.pruefe(a.loesung.replaceAll(' ', '')), isTrue);
      }
    }
  });
}
