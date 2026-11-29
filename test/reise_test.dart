import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/utilities/reise.dart';

void main() {
  const kapitel = Kapitel('5c|vokabeln:hin:englisch/s1', 'Englisch → Deutsch');

  setUp(() {
    Reise.stempel = [];
    Reise.belohnungen = [];
  });

  test('a stamp needs 90 %, enough words and a new chapter', () {
    expect(Reise.verdient(kapitel, 9, 10), isTrue);
    expect(Reise.verdient(kapitel, 8, 10), isFalse);
    expect(Reise.verdient(kapitel, 2, 2), isFalse); // too few
    expect(Reise.verdient(null, 10, 10), isFalse); // repeat round
    Reise.stempel = [
      Stempel(kapitel.schluessel, 'alter Name', 'London', '🇬🇧', DateTime(2026))
    ];
    // the key counts, not the name
    expect(Reise.verdient(kapitel, 10, 10), isFalse);
    expect(Reise.verdient(Kapitel('anders', kapitel.name), 10, 10), isTrue);
    expect(Reise.naechstesZiel().stadt, 'Dublin');
  });

  test('rewards: the next one for stamps', () {
    Reise.belohnungen = [
      const Belohnung(1, 'Eis'),
      const Belohnung.regel('lernzeit', 30, 'Kino'),
      const Belohnung(3, 'Zoo'),
    ];
    Reise.stempel = [Stempel('a', 'A', 'London', '🇬🇧', DateTime(2026))];
    expect(Reise.naechsteBelohnung()?.text, 'Zoo');
  });
}
