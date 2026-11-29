import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/utilities/inhalte.dart';
import 'package:heftpilot/utilities/reise.dart';
import 'package:heftpilot/utilities/statistik_laden.dart';
import 'package:heftpilot/widgets/eltern_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'hilfen.dart';

void main() {
  late Directory tmp;
  late DateTime t;
  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('heftpilot_pinhash');
    t = DateTime(2026, 10, 23, 9);
    ElternPin.jetzt = () => t;
  });
  tearDown(() async {
    ElternPin.jetzt = DateTime.now;
    await testEnde(tmp);
  });

  test('only a salted hash is kept, never the PIN', () async {
    await testUmgebung(tmp);
    await ElternPin.setzen('2468');
    final prefs = await SharedPreferences.getInstance();
    final werte = [for (final k in prefs.getKeys()) '${prefs.get(k)}'];
    expect(werte.any((w) => w.contains('2468')), isFalse);
    expect(prefs.getString('elternPinHash'), contains(':'));
    expect((await ElternPin.pruefen('2468')).richtig, isTrue);
    expect((await ElternPin.pruefen('2469')).richtig, isFalse);
    // the same PIN again: another salt, another hash
    final erster = prefs.getString('elternPinHash');
    await ElternPin.setzen('2468');
    expect(prefs.getString('elternPinHash'), isNot(erster));
  });

  test('a plain PIN of an earlier version becomes a hash at the start',
      () async {
    await testUmgebung(tmp, einstellungen: {'elternPin': '135790'});
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('elternPin'), isNull);
    expect((ElternPin.gesetzt, ElternPin.laenge), (true, 6));
    expect((await ElternPin.pruefen('135790')).richtig, isTrue);
  });

  test('an empty plain PIN (removed before) means no PIN', () async {
    await testUmgebung(tmp, einstellungen: {'elternPin': ''});
    expect(ElternPin.gesetzt, isFalse);
  });

  test('five wrong tries, then waiting longer and longer', () async {
    await testUmgebung(tmp);
    await ElternPin.setzen('1234');
    for (var i = 0; i < 4; i++) {
      final v = await ElternPin.pruefen('0000');
      expect((v.richtig, v.warten), (false, null));
    }
    var v = await ElternPin.pruefen('0000'); // the fifth
    expect(v.warten, const Duration(seconds: 30));
    // locked: even the right PIN is not checked
    t = t.add(const Duration(seconds: 10));
    v = await ElternPin.pruefen('1234');
    expect((v.richtig, v.warten), (false, const Duration(seconds: 20)));
    t = t.add(const Duration(seconds: 21));
    v = await ElternPin.pruefen('0000'); // the sixth: longer
    expect(v.warten, const Duration(minutes: 1));
    // a restart does not help: the lock is kept
    await Reise.laden();
    expect(await ElternPin.gesperrt(), const Duration(minutes: 1));
    t = t.add(const Duration(minutes: 2));
    expect((await ElternPin.pruefen('1234')).richtig, isTrue);
    // right resets the count
    expect((await ElternPin.pruefen('0000')).warten, isNull);
  });

  test('the wait never grows beyond an hour', () async {
    await testUmgebung(tmp);
    await ElternPin.setzen('1234');
    Duration? letzte;
    for (var i = 0; i < 20; i++) {
      t = t.add(const Duration(hours: 2));
      letzte = (await ElternPin.pruefen('0000')).warten;
    }
    expect(letzte, const Duration(minutes: 60));
  });

  test('texts for the wait', () {
    expect(ElternPin.wartezeitText(const Duration(seconds: 30)),
        'in 30 Sekunden');
    expect(ElternPin.wartezeitText(const Duration(seconds: 61)),
        'in 2 Minuten');
    expect(
        ElternPin.wartezeitText(const Duration(minutes: 1)), 'in 1 Minute');
  });

  group('parents\' area', () {
    setUp(() => elternStatistikLader = () async => throw Exception('not here'));
    tearDown(() {
      elternStatistikLader = StatistikDaten.laden;
      Inhalte.zugangFuerTests = null;
    });

    Future<void> start(WidgetTester t) async {
      await t.runAsync(() async {
        await testUmgebung(tmp, einstellungen: {'elternPin': '1234'});
        await Ablage.zeitAddieren('2026-10-22', 600);
      });
      Inhalte.zugangFuerTests = () => null;
      await t.pumpWidget(const MaterialApp(home: ElternPage()));
      await t.pump();
    }

    Future<void> tippen(WidgetTester t, String ziffern) async {
      await t.enterText(find.byType(TextField), ziffern);
      await t.pump();
      for (var i = 0; i < 5; i++) {
        await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 30)));
        await t.pump();
      }
    }

    testWidgets('locked after five wrong tries, with the wait', (tt) async {
      await start(tt);
      for (var i = 0; i < 4; i++) {
        await tippen(tt, '0000');
        expect(find.text('Falsche PIN'), findsOneWidget);
      }
      await tippen(tt, '0000');
      expect(find.text('Zu oft falsch – nochmal in 30 Sekunden'),
          findsOneWidget);
      await tippen(tt, '1234'); // locked
      expect(find.text('Was wurde geübt'), findsNothing);
    });

    testWidgets('"PIN vergessen?": a new PIN only with deleting the '
        'statistics', (tt) async {
      await start(tt);
      await tt.tap(find.text('PIN vergessen?'));
      await tt.pumpAndSettle();
      await tt.tap(find.text('Statistik löschen und neue PIN'));
      for (var i = 0; i < 10; i++) {
        await tt.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 30)));
        await tt.pump();
      }
      expect(find.text('Eltern-PIN festlegen (4 Ziffern)'), findsOneWidget);
      expect(ElternPin.gesetzt, isFalse);
      expect(await tt.runAsync(Ablage.uebungstage), isEmpty);
    });
  });
}
