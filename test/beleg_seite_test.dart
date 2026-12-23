import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/daten/inhalt.dart';
import 'package:heftpilot/widgets/pruefen_page.dart';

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
  testWidgets('Prüfen: der Beleg erscheint erst nach dem Antworten',
      (t) async {
    t.view.physicalSize = const Size(800, 2000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(
        home: PruefenPage(
            art: PruefArt.auswahl, karten: [_mehrfach], alle: [_mehrfach])));
    await t.pumpAndSettle();
    expect(find.textContaining('So steht es im Text'), findsNothing);
    await t.tap(find.text('Mund'));
    await t.tap(find.text('Magen'));
    await t.pump();
    expect(find.textContaining('So steht es im Text'), findsNothing);
    await t.tap(find.text('Prüfen'));
    await t.pump();
    expect(find.text('So steht es im Text:'), findsOneWidget);
    expect(find.text('Die Lunge nicht.'), findsOneWidget);
  });
}
