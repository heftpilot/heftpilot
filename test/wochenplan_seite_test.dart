import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/daten/inhalt.dart';
import 'package:heftpilot/utilities/wochenplan.dart';
import 'package:heftpilot/widgets/wochenplan_seite.dart';

void main() {
  const a = Liste(nr: 1, schluessel: 'a', titel: 'Unit 1', thema: 't1');
  const b = Liste(nr: 2, schluessel: 'b', titel: 'Unit 2', thema: 't1');

  testWidgets('the plan page shows the lists ticked, the next one marked, and opens one',
      (t) async {
    Liste? geoeffnet;
    final angeheftet = <String>{};
    await t.pumpWidget(MaterialApp(
      home: WochenplanSeite(
        eintraege: const [PlanEintrag(a, 'p-1', true), PlanEintrag(b, 'p-1', false)],
        alt: false,
        bis: '2026-11-29',
        oeffnen: (l) => geoeffnet = l,
        fortschritt: const {2: PlanFortschritt(12, 5, 3)},
        favoriten: const {},
        favoritUmschalten: (l) async {
          angeheftet.contains(l.schluessel)
              ? angeheftet.remove(l.schluessel)
              : angeheftet.add(l.schluessel);
          return {...angeheftet};
        },
      ),
    ));
    expect(find.text('Wochenplan: 1 von 2 geübt'), findsOneWidget);
    expect(find.text('Unit 1'), findsOneWidget);
    expect(find.textContaining('Als Nächstes'), findsOneWidget);
    expect(find.textContaining('Bis 29.11.'), findsOneWidget);
    // three symbols: done, begun, still open
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
    expect(find.byIcon(Icons.timelapse), findsOneWidget);
    expect(find.byIcon(Icons.radio_button_unchecked), findsNothing);
    expect(find.textContaining('Begonnen: 5 von 12 Karten geübt, 3 sicher'),
        findsOneWidget);
    // the star pins a list
    expect(find.byIcon(Icons.star_border), findsNWidgets(2));
    await t.tap(find.byIcon(Icons.star_border).first);
    await t.pump();
    expect(angeheftet, {'a'});
    expect(find.byIcon(Icons.star), findsOneWidget);
    await t.tap(find.text('Unit 2'));
    expect(geoeffnet, b);
  });

  testWidgets('after a list the page works the plan out again and marks the pick of Los geht', (t) async {
    await t.pumpWidget(MaterialApp(
      home: WochenplanSeite(
        eintraege: const [PlanEintrag(a, 'p-1', false), PlanEintrag(b, 'p-1', false)],
        alt: false,
        bis: '2026-11-29',
        // "Los geht's" takes the second list, not the first
        naechster: const PlanEintrag(b, 'p-1', false),
        oeffnen: (l) {},
        neuLaden: () async => const PlanAnsicht(
            [PlanEintrag(a, 'p-1', true), PlanEintrag(b, 'p-1', false)],
            {2: PlanFortschritt(10, 10, 4)},
            PlanEintrag(b, 'p-1', false)),
      ),
    ));
    expect(find.text('Wochenplan: 0 von 2 geübt'), findsOneWidget);
    // only the second line says "Als Nächstes"
    expect(find.textContaining('Als Nächstes'), findsOneWidget);
    await t.tap(find.text('Unit 1'));
    await t.pumpAndSettle();
    expect(find.text('Wochenplan: 1 von 2 geübt'), findsOneWidget);
    expect(find.textContaining('Begonnen: 10 von 10'), findsOneWidget);
  });
}
