import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/utilities/lernhilfe.dart';

void main() {
  group('kandidaten', () {
    test('splits meanings and optional parts', () {
      expect(kandidaten('unheimlich, gruselig, beängstigend'),
          containsAll(['unheimlich', 'gruselig', 'beängstigend']));
      expect(kandidaten("I'm (I am)"), containsAll(["i'm", 'i am']));
      expect(kandidaten('da ist / da sind, es gibt'),
          containsAll(['da ist', 'da sind', 'es gibt']));
    });
  });

  group('pruefen mit Lernhilfe', () {
    setUp(() => Lernhilfe.aktiv = true);

    test('one meaning is enough', () {
      final p = pruefen('gruselig', ['unheimlich, gruselig, beängstigend']);
      expect(p.richtig, isTrue);
      expect(p.exakt, isTrue);
    });

    test('small slips count, but are flagged', () {
      final p = pruefen('Schokolde', ['Schokolade']);
      expect(p.richtig, isTrue);
      expect(p.exakt, isFalse);
      expect(p.naechste, 'Schokolade'); // shown with its capital letter
    });

    test('short words stay strict: one letter makes another word', () {
      expect(pruefen('rod', ['rot']).richtig, isFalse);
      for (final (eingabe, antwort) in [
        ('Hand', 'Hund'), ('Maus', 'Haus'), ('nein', 'neun'),
        ('Fisch', 'Tisch'), ('acht', 'echt'), ('Leute', 'Laute'),
      ]) {
        expect(pruefen(eingabe, [antwort]).richtig, isFalse,
            reason: '$eingabe für $antwort');
      }
    });

    test('longer words allow one slip, very long ones two', () {
      expect(pruefen('Sachen', ['Sache']).richtig, isFalse); // 5 letters: exact
      expect(pruefen('Aktivitat', ['Aktivität']).richtig, isTrue);
      expect(pruefen('Spigel', ['Spiegel']).richtig, isTrue);
      expect(pruefen('Spl', ['Spiegel']).richtig, isFalse);
    });

    test('smart apostrophe and punctuation are ignored', () {
      expect(pruefen('What’s your name', ["What's your name?"]).richtig,
          isTrue);
    });

    test('clearly wrong stays wrong', () {
      expect(pruefen('Hund', ['Katze']).richtig, isFalse);
    });
  });

  group('pruefen ohne Lernhilfe', () {
    setUp(() => Lernhilfe.aktiv = false);

    test('only the full answer counts', () {
      expect(pruefen('gruselig', ['unheimlich, gruselig']).richtig, isFalse);
      expect(pruefen('Schokolde', ['Schokolade']).richtig, isFalse);
      expect(pruefen('schokolade', ['Schokolade']).richtig, isTrue);
    });
  });

  test('vergleichen marks the missing letter', () {
    final z = vergleichen('color', 'colour');
    expect(z.map((e) => e.soll ?? '').join(), 'colour');
    expect(z.where((e) => !e.gleich).length, 1);
    expect(z.firstWhere((e) => !e.gleich).ist, isNull);
  });

  test('questions with the same meaning (sie: she / they)', () {
    expect(gleicheFrage('sie', 'sie'), isTrue);
    expect(gleicheFrage('sie', 'ihnen, sie'), isTrue);
    expect(gleicheFrage('sie (Einzahl)', 'sie (Mehrzahl)'), isTrue);
    expect(gleicheFrage('du (Mehrzahl)', 'sie (Mehrzahl)'), isFalse,
        reason: 'Hinweise in Klammern zählen nicht als Bedeutung');
    expect(gleicheFrage('Hund', 'Katze'), isFalse);
  });
}
