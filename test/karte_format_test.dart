import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/utilities/probe.dart';
import 'package:heftpilot/widgets/karte_aendern_seite.dart';

final _e = ProbeEintrag('e', 'T', 'p', '1', Uri.parse('http://x'), 'k');

Future<void> _fuellen(WidgetTester t, String frage, String antwort,
    {String falsch = '', bool mehrfach = false}) async {
  t.view.physicalSize = const Size(800, 3000);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(home: KarteAendernSeite(eintrag: _e)));
  if (mehrfach) await t.tap(find.byKey(const ValueKey('mehrfach-schalter')));
  await t.pump();
  final felder = find.byType(TextField);
  await t.enterText(felder.at(0), frage);
  await t.enterText(felder.at(1), antwort);
  await t.enterText(felder.at(2), falsch);
  await t.tap(find.text('Speichern'));
  await t.pump();
}

void main() {
  testWidgets('a line of the answer that looks like a key is refused',
      (t) async {
    await _fuellen(t, 'Was?', 'ok\nX: falsch');
    expect(find.textContaining('nicht mit ein oder zwei'), findsOneWidget);
  });

  testWidgets('a question with a line break is refused', (t) async {
    await _fuellen(t, 'Was?\nNoch?', 'ja');
    expect(find.text('Die Frage darf nur eine Zeile haben.'), findsOneWidget);
  });

  testWidgets('a bar in a wrong answer is refused', (t) async {
    await _fuellen(t, 'Was?', 'a\nb', falsch: 'x|y', mehrfach: true);
    expect(find.textContaining('„|“'), findsOneWidget);
  });

  testWidgets('a wrong answer that is also right is refused', (t) async {
    await _fuellen(t, 'Was?', 'a\nb', falsch: 'A', mehrfach: true);
    expect(find.textContaining('zugleich eine richtige'), findsOneWidget);
  });

  testWidgets('a field that is too long is refused', (t) async {
    await _fuellen(t, 'Was?', 'a' * 501);
    expect(find.textContaining('zu lang'), findsOneWidget);
  });
}
