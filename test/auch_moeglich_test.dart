import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/daten/inhalt.dart';
import 'package:heftpilot/daten/schluessel.dart';
import 'package:heftpilot/widgets/karteikarten_seite.dart';
import 'package:heftpilot/widgets/schreiben_seite.dart';

/// "Auch möglich" only for vocabulary: a comma in the question of a subject
/// card is punctuation, not a list of meanings.
void main() {
  Karte sach(String frage, String antwort) => Karte(
      frage: frage,
      antworten: [antwort],
      dokument: 'geo/s1',
      schluessel: frageSchluessel(frage));
  Karte vok(String frage, String antwort) => Karte(
      frage: frage,
      antworten: [antwort],
      dokument: 'englisch/s1',
      schluessel: vokabelSchluessel(frage, antwort),
      richtung: Richtung.hin);

  final vier = sach('Maßstab 1 : 50 000, auf der Karte 4 cm. Wie weit?', '2 km');
  final fuenf =
      sach('Maßstab 1 : 50 000, auf der Karte 5 cm. Wie weit?', '2,5 km');

  test('subject cards with a comma and the same start: no "Auch möglich"', () {
    expect(auchMoeglich(vier, [vier, fuenf]), isEmpty);
    expect(auchMoeglich(fuenf, [vier, fuenf]), isEmpty);
  });

  test('subject cards with literally the same question still share', () {
    final a = sach('Hauptstadt von Bayern?', 'München');
    final b = sach('Hauptstadt von Bayern?', 'Muenchen');
    expect(auchMoeglich(a, [a, b]), ['Muenchen']);
    // case, spaces and punctuation do not matter
    final c = sach('hauptstadt  von Bayern', 'Landeshauptstadt');
    expect(auchMoeglich(a, [a, c]), ['Landeshauptstadt']);
  });

  test('vocabulary: as before, "sie" is she and they', () {
    final she = vok('sie (Einzahl)', 'she');
    final they = vok('sie (Mehrzahl)', 'they');
    final them = vok('ihnen, sie', 'them');
    final we = vok('wir', 'we');
    expect(auchMoeglich(she, [she, they, them, we]), ['they', 'them']);
    expect(auchMoeglich(them, [she, they, them, we]), ['she', 'they']);
  });

  test('a vocabulary card and a subject card never share meanings', () {
    final v = vok('sie', 'she');
    final s = sach('ihnen, sie', 'x');
    expect(auchMoeglich(v, [v, s]), isEmpty);
    expect(auchMoeglich(s, [v, s]), isEmpty);
  });

  testWidgets('writing: "2,5 km" is wrong for the first scale card',
      (t) async {
    await t.pumpWidget(MaterialApp(
        home: SchreibenSeite(karten: [vier, fuenf])));
    await t.pump();
    // whichever card comes first, the answer of the other one is wrong
    final erste = find.textContaining('4 cm').evaluate().isNotEmpty ? vier : fuenf;
    final falsch = identical(erste, vier) ? '2,5 km' : '2 km';
    await t.enterText(find.byType(TextField).first, falsch);
    await t.pump();
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('Auch möglich'), findsNothing);
    expect(find.text('Richtig'), findsNothing);
    while (t.takeException() != null) {}
    await t.pumpWidget(const SizedBox());
    while (t.takeException() != null) {}
  });
}
