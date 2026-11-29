import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/daten/inhalt.dart';
import 'package:heftpilot/utilities/belohnungen.dart';
import 'package:heftpilot/utilities/nutzung.dart';
import 'package:heftpilot/utilities/reise.dart';
import 'package:heftpilot/utilities/runden.dart';
import 'package:heftpilot/widgets/belohnungs_ziele.dart';

import 'hilfen.dart';

void main() {
  final heute = DateTime(2026, 10, 23, 15); // a Friday
  BelohnungsStand stand(Belohnung b,
          {int stempel = 0,
          Map<String, int> lernen = const {},
          Map<String, int> runden = const {},
          Map<String, int> sicher = const {}}) =>
      belohnungsStand(
          b,
          BelohnungsDaten(
              heute: heute,
              stempel: stempel,
              lernenProTag: lernen,
              rundenProTag: runden,
              tagesziel: 2,
              sicherSeit: sicher));

  group('progress', () {
    test('stamps', () {
      final s = stand(const Belohnung(4, 'Eis'), stempel: 1);
      expect((s.erreicht, s.anteil, s.noch), (false, 0.25, 'noch 3 Stempel'));
      expect(stand(const Belohnung(4, 'Eis'), stempel: 4).erreicht, isTrue);
    });

    test('learning time: this week on its way', () {
      const b = Belohnung.regel(BelohnungsArt.lernzeit, 30, 'Kino',
          wochen: 1, seit: '2026-10-19');
      final s = stand(b, lernen: {'2026-10-20': 600});
      expect((s.erreicht, s.noch), (false, 'noch 20 Minuten diese Woche'));
      expect(s.anteil, closeTo(1 / 3, 0.01));
      expect(stand(b, lernen: {'2026-10-20': 1800}).erreicht, isTrue);
    });

    test('learning time: weeks in a row; a weak week starts again', () {
      const b = Belohnung.regel(BelohnungsArt.lernzeit, 30, 'Zoo',
          wochen: 3, seit: '2026-10-05');
      // week of 5.10. done, 12.10. not, 19.10. on its way
      var s = stand(b, lernen: {'2026-10-06': 1800, '2026-10-13': 600});
      expect(s.noch, 'Woche 1 von 3: noch 30 Minuten diese Woche');
      // 12.10. done as well: week 3 this week
      s = stand(b, lernen: {
        '2026-10-06': 1800,
        '2026-10-13': 1800,
        '2026-10-20': 900,
      });
      expect(s.noch, 'Woche 3 von 3: noch 15 Minuten diese Woche');
      s = stand(b, lernen: {
        '2026-10-06': 1800,
        '2026-10-13': 1800,
        '2026-10-20': 1800,
      });
      expect(s.erreicht, isTrue);
    });

    test('learning time before the reward was set up does not count', () {
      const b = Belohnung.regel(BelohnungsArt.lernzeit, 30, 'Kino',
          wochen: 2, seit: '2026-10-19');
      final s = stand(b, lernen: {'2026-10-13': 3600, '2026-10-20': 1800});
      expect((s.erreicht, s.noch),
          (false, 'diese Woche geschafft – noch 1 Woche'));
    });

    test('cards newly sicher since it was set up', () {
      const b = Belohnung.regel(BelohnungsArt.karten, 20, 'Buch',
          seit: '2026-10-20');
      final s = stand(b, sicher: {'2026-10-20': 8});
      expect((s.erreicht, s.anteil, s.noch),
          (false, 0.4, 'noch 12 Karten sicher machen'));
      expect(stand(b, sicher: {'2026-10-20': 20}).erreicht, isTrue);
    });

    test('series of days with the daily goal; today may still come', () {
      const b =
          Belohnung.regel(BelohnungsArt.serie, 3, 'Pizza', seit: '2026-10-19');
      var s = stand(b, runden: {'2026-10-21': 2, '2026-10-22': 3});
      expect((s.erreicht, s.noch),
          (false, 'noch 1 Tag hintereinander das Tagesziel'));
      // a day with one round only is no goal reached: the series starts again
      s = stand(b, runden: {'2026-10-21': 2, '2026-10-22': 1, '2026-10-23': 2});
      expect(s.noch, 'noch 2 Tage hintereinander das Tagesziel');
      expect(
          stand(b, runden: {'2026-10-21': 2, '2026-10-22': 2, '2026-10-23': 2})
              .erreicht,
          isTrue);
    });

    test('reached stays reached when the series breaks off later', () {
      const b =
          Belohnung.regel(BelohnungsArt.serie, 2, 'Pizza', seit: '2026-10-12');
      final s = stand(b, runden: {'2026-10-13': 2, '2026-10-14': 2});
      expect(s.erreicht, isTrue);
    });
  });

  group('on the device', () {
    late Directory tmp;
    setUp(() async {
      tmp = await Directory.systemTemp.createTemp('heftpilot_belohnungen');
      await testUmgebung(tmp);
      await Runden.laden();
      Nutzung.jetzt = () => heute;
    });
    tearDown(() async {
      Nutzung.jetzt = DateTime.now;
      await testEnde(tmp);
    });

    test('rules are kept with their kind, numbers and day', () async {
      await Reise.belohnungenSetzen(const [
        Belohnung.regel(BelohnungsArt.lernzeit, 30, 'Kino',
            wochen: 2, seit: '2026-10-19'),
        Belohnung(3, 'Eis'),
      ]);
      await Reise.laden();
      expect([for (final b in Reise.belohnungen) (b.art, b.wert, b.wochen, b.seit)],
          [('stempel', 3, 1, null), ('lernzeit', 30, 2, '2026-10-19')]);
    });

    test('a reached reward is told once; the first time the ones reached '
        'before count as told', () async {
      await Reise.belohnungenSetzen(const [Belohnung(1, 'Eis')]);
      Reise.stempel = [Stempel('a', 'A', 'Rom', '🇮🇹', heute)];
      expect(await Belohnungen.neuErreicht(), isEmpty); // the first time
      await Reise.belohnungenSetzen(const [
        Belohnung(1, 'Eis'),
        Belohnung.regel(BelohnungsArt.karten, 1, 'Buch', seit: '2026-10-23'),
      ]);
      await Ablage.sicherErreicht(
          const Karte(frage: 'a', klasse: 'k', dokument: 'd', schluessel: 's'),
          '2026-10-23');
      expect([for (final b in await Belohnungen.neuErreicht()) b.text], ['Buch']);
      expect(await Belohnungen.neuErreicht(), isEmpty); // told once
    });

    testWidgets('the child sees its goals with what is left', (t) async {
      await t.runAsync(() async {
        await Reise.belohnungenSetzen(const [
          Belohnung.regel(BelohnungsArt.serie, 5, 'Pizza', seit: '2026-10-23'),
        ]);
      });
      await t.pumpWidget(const MaterialApp(home: Scaffold(body: BelohnungsZiele())));
      for (var i = 0; i < 10; i++) {
        await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
        await t.pump();
      }
      expect(find.text('Meine Ziele'), findsOneWidget);
      expect(find.text('🎁 Pizza'), findsOneWidget);
      expect(find.text('noch 5 Tage hintereinander das Tagesziel'),
          findsOneWidget);
    });
  });
}
