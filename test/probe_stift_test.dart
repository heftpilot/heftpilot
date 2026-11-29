import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/daten/inhalt.dart';
import 'package:heftpilot/utilities/probe.dart';
import 'package:heftpilot/widgets/probe_stift.dart';

const _probe = Liste(nr: 1, schluessel: 'a', titel: 'A', paket: 'probe-x.y');
const _echt = Liste(nr: 2, schluessel: 'b', titel: 'B', paket: 'y');
const _karte = Karte(frage: 'Was?', antworten: ['Das']);

class _Seite extends StatefulWidget {
  final Liste liste;
  const _Seite(this.liste);
  @override
  State<_Seite> createState() => _SeiteState();
}

class _SeiteState extends State<_Seite> with ProbeAbbau<_Seite> {
  @override
  Liste? get probeListe => widget.liste;
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(
          title: Text('Seite ${widget.liste.nr}'),
          actions: [ProbeStift(liste: widget.liste, karte: _karte)]));
}

Widget _app(Liste l) => MaterialApp(
    home: Builder(
        builder: (c) => Scaffold(
            body: TextButton(
                onPressed: () => Navigator.of(c)
                    .push(MaterialPageRoute(builder: (_) => _Seite(l))),
                child: const Text('los')))));

void main() {
  testWidgets('pencil only in a draft', (t) async {
    await t.pumpWidget(_app(_echt));
    await t.tap(find.text('los'));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('probe-stift')), findsNothing);
  });

  testWidgets('pencil shows in a draft', (t) async {
    await t.pumpWidget(_app(_probe));
    await t.tap(find.text('los'));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('probe-stift')), findsOneWidget);
  });

  testWidgets('a changed card removes the page of the draft', (t) async {
    await t.pumpWidget(_app(_probe));
    await t.tap(find.text('los'));
    await t.pumpAndSettle();
    expect(find.text('Seite 1'), findsOneWidget);
    Probe.geaendert.value++;
    await t.pumpAndSettle();
    expect(find.text('Seite 1'), findsNothing);
    expect(find.text('los'), findsOneWidget);
  });

  testWidgets('a page of a real list stays', (t) async {
    await t.pumpWidget(_app(_echt));
    await t.tap(find.text('los'));
    await t.pumpAndSettle();
    Probe.geaendert.value++;
    await t.pumpAndSettle();
    expect(find.text('Seite 2'), findsOneWidget);
  });
}
