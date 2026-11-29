import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/daten/schluessel.dart';

/// Same examples as for the key of the server format (heftpilot_format):
/// umlauts composed and decomposed, double spaces, capitals, punctuation.
void main() {
  test('Umlaute zusammengesetzt und zerlegt ergeben denselben Schlüssel', () {
    const zusammen = 'M\u00e4dchen'; // ä as one character
    const zerlegt = 'Ma\u0308dchen'; // a + combining diaeresis
    expect(zusammen == zerlegt, isFalse);
    expect(schluesselText(zusammen), schluesselText(zerlegt));
    expect(schluesselText(zerlegt), 'mädchen');
  });

  test('Leerraum: am Rand weg, innen je ein Leerzeichen', () {
    expect(schluesselText('  the   big\tdog \n'), 'the big dog');
  });

  test('Kleinschreibung', () {
    expect(schluesselText('Welcome'), 'welcome');
    expect(schluesselText('ÄRGER'), 'ärger');
  });

  test('Satzzeichen bleiben', () {
    expect(schluesselText('Hello!'), 'hello!');
    expect(schluesselText("What's your name?"), "what's your name?");
    expect(schluesselText('Hello!') == schluesselText('Hello'), isFalse);
  });

  test('Vokabelschlüssel fremd=deutsch; sie = she und sie = they bleiben zwei',
      () {
    expect(vokabelSchluessel(' She ', 'SIE'), 'she=sie');
    expect(vokabelSchluessel('she', 'sie (Einzahl)'), 'she=sie (einzahl)');
    expect(vokabelSchluessel('she', 'sie') == vokabelSchluessel('they', 'sie'),
        isFalse);
  });

  test('Schlüssel ohne id: SHA-256 der normalisierten Frage', () {
    final s = frageSchluessel('Was ist eine Karte?');
    expect(s, matches(RegExp(r'^[0-9a-f]{64}$')));
    expect(frageSchluessel('  was ist  eine KARTE? '), s);
    expect(frageSchluessel('Was ist eine Karte'), isNot(s));
  });

  test('feste Prüfwerte vom Server (heftpilot_format)', () {
    expect(frageSchluessel('Was ist eine Karte?'),
        'e3b94c32531b4f1b542281b8383b7936bc9db73528e8d2c669249e9eccc02592');
    expect(frageSchluessel('Wo geht die Sonne auf?'),
        '908b397c402dfdd9fdd29fbdca620ff0d03a0e589fa1ecc8f4dbdca2df27fbf1');
  });

  test('Richtung wie im Paket', () {
    expect(Richtung.ausText('hin'), Richtung.hin);
    expect(Richtung.ausText('zurueck'), Richtung.zurueck);
    expect(Richtung.ausText('zurück'), isNull);
    expect(Richtung.ausText(null), isNull);
  });
}
