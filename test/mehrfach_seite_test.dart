import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/daten/inhalt.dart';
import 'package:heftpilot/widgets/pruefen_page.dart';
import 'package:heftpilot/widgets/ergebnis_seite.dart';

const _frage = Karte(
  nr: 1,
  frage: 'Welche Organe gehören zum Verdauungssystem?',
  richtig: ['Mund', 'Magen', 'Dünndarm'],
  antworten: ['Mund', 'Magen', 'Dünndarm'],
  falsch: ['Lunge', 'Herz'],
  klasse: 'k',
  dokument: 'bio/x',
  schluessel: 'v',
);

void main() {
  Future<void> zeigen(WidgetTester t) async {
    t.view.physicalSize = const Size(800, 2000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(
        home: PruefenPage(
            art: PruefArt.auswahl, karten: [_frage], alle: [_frage])));
    await t.pumpAndSettle();
  }

  Future<void> ankreuzen(WidgetTester t, List<String> optionen) async {
    for (final o in optionen) {
      await t.tap(find.text(o));
      await t.pump();
    }
  }

  testWidgets('all right ones and no wrong one: right', (t) async {
    await zeigen(t);
    expect(find.text('Kreuze alle richtigen an.'), findsOneWidget);
    // nothing ticked: no check yet
    expect(
        t.widget<FilledButton>(find.widgetWithText(FilledButton, 'Prüfen'))
            .onPressed,
        isNull);
    await ankreuzen(t, ['Mund', 'Magen', 'Dünndarm']);
    await t.tap(find.text('Prüfen'));
    await t.pump();
    expect(find.text('Richtig! 😊👏'), findsOneWidget);
    expect(find.text('Fertig'), findsOneWidget);
  });

  testWidgets('one missing and one too much: told what', (t) async {
    await zeigen(t);
    await ankreuzen(t, ['Mund', 'Magen', 'Lunge']);
    await t.tap(find.text('Prüfen'));
    await t.pump();
    expect(find.text('Noch nicht ganz.'), findsOneWidget);
    expect(find.text('Das fehlt: Dünndarm'), findsOneWidget);
    expect(find.text('Das war zu viel: Lunge'), findsOneWidget);
    // after checking the boxes are locked
    await t.tap(find.text('Herz'));
    await t.pump();
    expect(find.text('Das war zu viel: Lunge'), findsOneWidget);
  });

  testWidgets('a wrong answer ends in the result page', (t) async {
    await zeigen(t);
    await ankreuzen(t, ['Mund']);
    await t.tap(find.text('Prüfen'));
    await t.pump();
    await t.tap(find.text('Fertig'));
    await t.pumpAndSettle();
    expect(find.byType(ErgebnisSeite), findsOneWidget);
  });
}
