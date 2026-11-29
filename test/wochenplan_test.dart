import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/daten/gliederung.dart';
import 'package:heftpilot/daten/inhalt.dart';
import 'package:heftpilot/utilities/wochenplan.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const a = Liste(nr: 1, schluessel: 'a', titel: 'a', thema: 't1');
  const b = Liste(nr: 2, schluessel: 'b', titel: 'b', dokumente: ['g/x']);
  const c = Liste(nr: 3, schluessel: 'c', titel: 'c', thema: 't2');
  const alle = [a, b, c];

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Wochenplan.laden();
  });

  test('a plan keeps the order of the moderator, not that of the tiles', () {
    const plan = Hervorhebung('p-1', 'Woche', '2099-01-01', ['t2', 't1'], []);
    expect(plan.plan, isTrue);
    expect(plan.geordnet(alle).map((l) => l.nr), [3, 1]);
    const anlass = Hervorhebung('h-1', 'Test', '2099-01-01', ['t1'], []);
    expect(anlass.plan, isFalse);
  });

  test('the next line is the first one not practised yet', () {
    const plan =
        Hervorhebung('p-1', 'Woche', '2099-01-01', ['t2'], ['g/x']);
    var e = Wochenplan.eintraege([plan], alle);
    expect(e.map((x) => x.liste.nr), [3, 2]);
    expect(Wochenplan.naechster(e)!.liste.nr, 3);
    expect(Wochenplan.zeile(e), 'Wochenplan: 0 von 2 geübt');
    final w = Wochenplan.wocheDes(plan, DateTime.now());
    Wochenplan.geuebt.add('$w|c');
    e = Wochenplan.eintraege([plan], alle);
    expect(Wochenplan.naechster(e)!.liste.nr, 2);
    expect(Wochenplan.zeile(e), 'Wochenplan: 1 von 2 geübt');
    Wochenplan.geuebt.add('$w|b');
    e = Wochenplan.eintraege([plan], alle);
    expect(Wochenplan.naechster(e), isNull);
    expect(Wochenplan.zeile(e), 'Wochenplan geschafft ✅');
  });

  test('the own plan of the parents comes first; a list in both comes once, as theirs',
      () async {
    const plan = Hervorhebung('p-1', 'Woche', '2099-01-01', ['t2'], []);
    await Wochenplan.eigenSetzen(['a', 'c']); // c is in both plans: once
    final e = Wochenplan.eintraege([plan], alle);
    expect(e.map((x) => (x.liste.nr, x.planId)),
        [(1, Wochenplan.eigenId), (3, Wochenplan.eigenId)]);
    expect(e.every((x) => x.vonEltern), isTrue);
    // what the class plan holds besides stays behind the lines of the parents
    const mehr = Hervorhebung('p-1', 'Woche', '2099-01-01', ['t2'], ['g/x']);
    final f = Wochenplan.eintraege([mehr], alle);
    expect(f.map((x) => (x.liste.nr, x.vonEltern)),
        [(1, true), (3, true), (2, false)]);
    await Wochenplan.laden(); // kept
    expect(Wochenplan.eigen, ['a', 'c']);
    expect(Wochenplan.eintraege(const [], alle).length, 2);
  });

  test('a plan past its end leads for a week more, then it is gone', () {
    const plan = Hervorhebung('p-1', 'Woche', '2026-11-22', ['t1'], []);
    expect(plan.aktivAm(DateTime(2026, 11, 22)), isTrue);
    expect(plan.nachfristAm(DateTime(2026, 11, 22)), isFalse); // still running
    expect(plan.nachfristAm(DateTime(2026, 11, 23)), isTrue);
    expect(plan.nachfristAm(DateTime(2026, 11, 29)), isTrue);
    expect(plan.nachfristAm(DateTime(2026, 11, 30)), isFalse);
    const anlass = Hervorhebung('h-1', 'Test', '2026-11-22', ['t1'], []);
    expect(anlass.nachfristAm(DateTime(2026, 11, 23)), isFalse); // only plans
    final e = Wochenplan.eintraege([plan], alle);
    expect(Wochenplan.zeile(e, alt: true), 'Plan der letzten Woche: 0 von 1 geübt');
  });

  group('choice by weight and need', () {
    // English (4 lessons) and geography (1 lesson), two lists each
    const e1 = Liste(nr: 1, schluessel: 'e1', titel: 'e1', paket: 'englisch');
    const e2 = Liste(nr: 2, schluessel: 'e2', titel: 'e2', paket: 'englisch');
    const g1 = Liste(nr: 3, schluessel: 'g1', titel: 'g1', paket: 'geo');
    const g2 = Liste(nr: 4, schluessel: 'g2', titel: 'g2', paket: 'geo');
    List<PlanEintrag> plan(Set<int> geuebt) => [
          for (final l in [g1, e1, e2, g2])
            PlanEintrag(l, 'p-1', geuebt.contains(l.nr))
        ];

    setUp(() => Wochenplan.gewichte = {
          'p-1': {'englisch': 4, 'geo': 1}
        });

    test('the subject with more lessons comes first, not the first in the plan',
        () {
      expect(Wochenplan.waehlen(plan({}))!.liste.nr, 1);
    });

    test('subjects alternate by their share, geography is not left out', () {
      // two English lists done: English has 100 % of the week, geography 0
      expect(Wochenplan.waehlen(plan({1, 2}))!.liste.nr, 3);
    });

    test('a list with more to do goes first within a subject', () {
      final w = Wochenplan.waehlen(plan({}), bedarf: {1: 0.1, 2: 0.9});
      expect(w!.liste.nr, 2);
    });

    test('a near test doubles the weight of its subject', () {
      Wochenplan.gewichte = {
        'p-1': {'englisch': 1, 'geo': 1}
      };
      expect(Wochenplan.waehlen(plan({}), testPakete: {'geo'})!.liste.nr, 3);
      expect(Wochenplan.waehlen(plan({}))!.liste.nr, 3); // tie: plan order
    });

    test('without weights every subject counts the same, the plan decides', () {
      Wochenplan.gewichte = {};
      expect(Wochenplan.waehlen(plan({}))!.liste.nr, 3);
      expect(Wochenplan.waehlen(plan({1, 2, 3, 4})), isNull);
    });
  });

  test('no plan, no line', () {
    expect(Wochenplan.eintraege(const [], alle), isEmpty);
    expect(Wochenplan.zeile(const []), '');
  });

  test('setting the own plan tells the home page, and the line shows it', () async {
    final vorher = Wochenplan.geaendert.value;
    await Wochenplan.eigenSetzen(['b', 'a']);
    expect(Wochenplan.geaendert.value, vorher + 1);
    final e = Wochenplan.eintraege(const [], alle);
    expect(e.map((x) => x.liste.nr), [2, 1]);
    expect(Wochenplan.zeile(e), 'Wochenplan: 0 von 2 geübt');
  });

  test('progress hangs on the week, not on the id: a plan deleted and created again keeps it',
      () {
    const alt = Hervorhebung('p-alt', 'Woche', '2026-11-27', ['t2'], ['g/x']);
    const neu = Hervorhebung('p-neu', 'Woche', '2026-11-27', ['t2'], ['g/x']);
    final jetzt = DateTime(2026, 11, 25);
    expect(Wochenplan.woche(DateTime(2026, 11, 27)), '2026-11-23'); // a Monday
    expect(Wochenplan.wocheDes(alt, jetzt), 'w2026-11-23');
    Wochenplan.geuebt.add('w2026-11-23|c');
    final vorher = Wochenplan.eintraege([alt], alle, jetzt: jetzt);
    final nachher = Wochenplan.eintraege([neu], alle, jetzt: jetzt);
    expect(vorher.where((x) => x.geuebt).map((x) => x.liste.nr), [3]);
    expect(nachher.where((x) => x.geuebt).map((x) => x.liste.nr), [3]);
    expect(Wochenplan.zeile(nachher), 'Wochenplan: 1 von 2 geübt');
  });

  test('a plan of the next week starts at nothing', () {
    const diese = Hervorhebung('p-1', 'Woche', '2026-11-27', ['t2'], []);
    const naechste = Hervorhebung('p-2', 'Woche', '2026-12-04', ['t2'], []);
    Wochenplan.geuebt.add('w2026-11-23|c');
    final jetzt = DateTime(2026, 11, 28);
    expect(Wochenplan.eintraege([diese], alle, jetzt: jetzt).single.geuebt,
        isTrue);
    expect(Wochenplan.eintraege([naechste], alle, jetzt: jetzt).single.geuebt,
        isFalse);
  });

  test('two plans of one week share what was practised', () {
    const p1 = Hervorhebung('p-1', 'A', '2026-11-27', ['t2'], []);
    const p2 = Hervorhebung('p-2', 'B', '2026-11-29', ['t2'], []);
    Wochenplan.geuebt.add('w2026-11-23|c');
    final e = Wochenplan.eintraege([p1, p2], alle, jetzt: DateTime(2026, 11, 25));
    expect(e.single.geuebt, isTrue); // c comes once and counts
  });

  test('old entries "<planId>|<key>" lapse when the plan is unknown', () async {
    SharedPreferences.setMockInitialValues({
      'plan_geuebt': ['p-weg|c', 'eigen|a'],
    });
    await Wochenplan.laden();
    expect(Wochenplan.geuebt.where((e) => e.startsWith('p-')), isEmpty);
    // the own plan moves to the week of today
    expect(Wochenplan.geuebt,
        {'${Wochenplan.wocheEigen(DateTime.now())}|a'});
  });
}
