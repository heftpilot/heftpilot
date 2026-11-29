import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/daten/inhalt.dart';
import 'package:heftpilot/widgets/karteikarte.dart';

void main() {
  testWidgets('Antippen dreht die Karte zur Antwort und zurück', (t) async {
    final gedreht = <bool>[];
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: Karteikarte(
            karte: const Karte(frage: 'kid', antworten: ['Kind']),
            auchMoeglich: '',
            onGedreht: gedreht.add,
            onZiehen: (_) {},
            onGeworfen: (_) {},
            rechtsErlaubt: false,
          ),
        ),
      ),
    ));
    expect(find.text('kid'), findsOneWidget);
    await t.tap(find.text('kid'));
    await t.pumpAndSettle();
    expect(gedreht, [true]);
    expect(find.text('Kind'), findsOneWidget);
    expect(find.text('kid'), findsNothing);
    await t.tap(find.text('Kind'));
    await t.pumpAndSettle();
    expect(gedreht, [true, false]);
    expect(find.text('kid'), findsOneWidget);
  });
}
