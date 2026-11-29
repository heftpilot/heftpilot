import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/widgets/deko.dart';

void main() {
  testWidgets('round bar: one piece per card, green right, red wrong',
      (t) async {
    Widget bau(List<int> s) => MaterialApp(
        home: Scaffold(
            body: FlugBalken(wert: 0.5, text: 'Karte 3 von 4', stuecke: s)));
    await t.pumpWidget(bau([0, 0, 0, 0]));
    expect(find.text('Karte 3 von 4'), findsOneWidget);
    expect(find.byType(AnimatedContainer), findsNWidgets(4));

    await t.pumpWidget(bau([1, 2, 0, 0]));
    await t.pumpAndSettle();
    final farben = t
        .widgetList<AnimatedContainer>(find.byType(AnimatedContainer))
        .map((c) => (c.decoration as BoxDecoration).color)
        .toList();
    expect(farben[0], const Color(0xFF22C55E));
    expect(farben[1], const Color(0xFFEF4444));
    expect(farben[2], Colors.transparent);
  });
}
