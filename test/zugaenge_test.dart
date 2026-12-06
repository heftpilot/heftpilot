import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/utilities/inhalte.dart';
import 'package:heftpilot/utilities/zugaenge.dart';

class _Speicher implements ZugaengeSpeicher {
  final Map<String, String> daten = {};
  @override
  Future<String?> lesen(String s) async => daten[s];
  @override
  Future<void> schreiben(String s, String w) async => daten[s] = w;
  @override
  Future<void> loeschen(String s) async => daten.remove(s);
}

ServerZugang _z(String klasse, {String benutzer = 'u', String pw = 'p'}) =>
    ServerZugang('https://www.heftpilot.de/$klasse/', benutzer, pw);

void main() {
  late _Speicher speicher;
  setUp(() {
    speicher = _Speicher();
    Zugaenge.speicher = speicher;
    Zugaenge.zuruecksetzen();
  });

  test('without any key there is no access', () async {
    expect(await Zugaenge.laden(), isEmpty);
    expect(await Zugaenge.aktiv(), isNull);
  });

  test('migration: the old single access becomes the one, active entry',
      () async {
    speicher.daten['server_adresse'] = 'https://www.heftpilot.de/5c/';
    speicher.daten['server_benutzer'] = 'mutter';
    speicher.daten['server_passwort'] = 'geheim';
    final liste = await Zugaenge.laden();
    expect(liste, hasLength(1));
    final a = await Zugaenge.aktiv();
    expect(a!.zugang.klasse, '5c');
    expect(a.zugang.benutzer, 'mutter');
    expect(a.zugang.passwort, 'geheim');
    // the old keys stay readable
    expect(speicher.daten['server_adresse'], 'https://www.heftpilot.de/5c/');
    expect(speicher.daten['server_passwort'], 'geheim');
    // and the list is written, so the next start does not migrate again
    expect(speicher.daten['server_zugaenge'], isNotNull);
    expect(speicher.daten['server_aktiv'], a.kennung);
  });

  test('a restart reads the list back', () async {
    await Zugaenge.hinzufuegen(_z('5c'), name: 'Klasse 5c');
    await Zugaenge.hinzufuegen(_z('9c'));
    Zugaenge.zuruecksetzen();
    final liste = await Zugaenge.laden();
    expect(liste.map((e) => e.zugang.klasse), ['5c', '9c']);
    expect((await Zugaenge.aktiv())!.zugang.klasse, '5c');
    expect(liste.first.name, 'Klasse 5c');
  });

  test('adding does not change the active class unless asked', () async {
    await Zugaenge.hinzufuegen(_z('5c'));
    await Zugaenge.hinzufuegen(_z('9c'));
    expect((await Zugaenge.aktiv())!.zugang.klasse, '5c');
    await Zugaenge.hinzufuegen(_z('3b'), aktivSetzen: true);
    expect((await Zugaenge.aktiv())!.zugang.klasse, '3b');
    // the old keys follow the active one
    expect(speicher.daten['server_adresse'], 'https://www.heftpilot.de/3b/');
  });

  test('the same class twice renews the access, name and state stay',
      () async {
    await Zugaenge.hinzufuegen(_z('5c', pw: 'alt'), name: 'Klasse 5c');
    await Zugaenge.aendern(
        KlassenEintrag.kennungVon(_z('5c')),
        (e) => e.kopie(
            eigenerName: 'Kind A',
            abgewaehlt: ['mathe'],
            gesperrtSeit: DateTime(2026, 12, 1)));
    final r = await Zugaenge.hinzufuegen(_z('5c', pw: 'neu'));
    expect(r.erneuert, isTrue);
    final liste = await Zugaenge.laden();
    expect(liste, hasLength(1));
    expect(liste.single.zugang.passwort, 'neu');
    expect(liste.single.name, 'Klasse 5c');
    expect(liste.single.eigenerName, 'Kind A');
    expect(liste.single.abgewaehlt, ['mathe']);
    expect(liste.single.gesperrtSeit, isNull, reason: 'new access works');
  });

  test('removing the active class makes the next one active', () async {
    await Zugaenge.hinzufuegen(_z('5c'));
    await Zugaenge.hinzufuegen(_z('9c'));
    await Zugaenge.entfernen(KlassenEintrag.kennungVon(_z('5c')));
    expect((await Zugaenge.aktiv())!.zugang.klasse, '9c');
    expect(speicher.daten['server_adresse'], 'https://www.heftpilot.de/9c/');
  });

  test('removing the last class leaves no access and no key', () async {
    await Zugaenge.hinzufuegen(_z('5c'));
    await Zugaenge.entfernen(KlassenEintrag.kennungVon(_z('5c')));
    expect(await Zugaenge.aktiv(), isNull);
    expect(speicher.daten, isEmpty);
    Zugaenge.zuruecksetzen();
    expect(await Zugaenge.laden(), isEmpty);
  });

  test('removing a parked class keeps the active one', () async {
    await Zugaenge.hinzufuegen(_z('5c'));
    await Zugaenge.hinzufuegen(_z('9c'));
    await Zugaenge.entfernen(KlassenEintrag.kennungVon(_z('9c')));
    expect((await Zugaenge.aktiv())!.zugang.klasse, '5c');
  });

  test('at most eight classes', () async {
    for (var i = 0; i < Zugaenge.hoechstens; i++) {
      await Zugaenge.hinzufuegen(_z('k$i'));
    }
    expect(() => Zugaenge.hinzufuegen(_z('zuviel')),
        throwsA(isA<InhalteFehler>()));
    // but renewing one of them still works
    await Zugaenge.hinzufuegen(_z('k0', pw: 'neu'));
  });

  test('same class folder on another host is another entry', () async {
    await Zugaenge.hinzufuegen(_z('5c'));
    await Zugaenge.hinzufuegen(
        const ServerZugang('https://schule.example/5c/', 'u', 'p'));
    expect(await Zugaenge.laden(), hasLength(2));
  });

  test('aktivenErsetzen: other class replaces the active entry only',
      () async {
    await Zugaenge.hinzufuegen(_z('5c'));
    await Zugaenge.hinzufuegen(_z('9c'));
    await Zugaenge.aktivenErsetzen(_z('3b'));
    final klassen = (await Zugaenge.laden()).map((e) => e.zugang.klasse);
    expect(klassen, unorderedEquals(['9c', '3b']));
    expect((await Zugaenge.aktiv())!.zugang.klasse, '3b');
    await Zugaenge.aktivenErsetzen(null);
    expect((await Zugaenge.aktiv())!.zugang.klasse, '9c');
  });

  test('a damaged list does not crash (no entries)',
      () async {
    speicher.daten['server_zugaenge'] = '{kaputt';
    expect(await Zugaenge.laden(), isEmpty);
  });

  test('display name: own name before server name before folder', () {
    final e = KlassenEintrag(zugang: _z('5c'), hinzugefuegt: DateTime(2026));
    expect(e.anzeige, '5c');
    expect(e.kopie(name: 'Klasse 5c').anzeige, 'Klasse 5c');
    expect(e.kopie(name: 'Klasse 5c', eigenerName: 'Kind A').anzeige,
        'Kind A');
  });
}
