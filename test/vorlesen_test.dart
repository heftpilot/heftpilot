import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/utilities/vorlesen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('languages come from the list title', () {
    Vorlesen.sprachenAusTitel('Englisch → Deutsch');
    expect([Vorlesen.vorne, Vorlesen.hinten], ['en-GB', 'de-DE']);

    Vorlesen.sprachenAusTitel('Deutsch → Englisch');
    expect([Vorlesen.vorne, Vorlesen.hinten], ['de-DE', 'en-GB']);

    Vorlesen.sprachenAusTitel('Englisch: schwierige Wörter (Deutsch → Englisch)');
    expect([Vorlesen.vorne, Vorlesen.hinten], ['de-DE', 'en-GB']);

    Vorlesen.sprachenAusTitel('Geographie: Aus Luftbildern entstehen Karten');
    expect([Vorlesen.vorne, Vorlesen.hinten], ['de-DE', 'de-DE']);

    Vorlesen.sprachenAusTitel('Englisch: Schule');
    expect([Vorlesen.vorne, Vorlesen.hinten], ['en-GB', 'en-GB']);
  });

  test('automatic reading can be set per language', () async {
    SharedPreferences.setMockInitialValues({'auto_en': true, 'auto_de': false});
    await Vorlesen.tempoLaden();
    Vorlesen.sprachenAusTitel('Englisch → Deutsch');
    expect(Vorlesen.autoFuer(Seite.vorne), isTrue); // English question
    expect(Vorlesen.autoFuer(Seite.hinten), isFalse); // German answer
    Vorlesen.sprachenAusTitel('Deutsch → Englisch');
    expect(Vorlesen.autoFuer(Seite.vorne), isFalse);
    expect(Vorlesen.autoFuer(Seite.hinten), isTrue);
  });

  test('master switch off: nothing is read automatically', () async {
    SharedPreferences.setMockInitialValues(
        {'auto_en': true, 'auto_de': true, 'autoAn': false});
    await Vorlesen.tempoLaden();
    Vorlesen.sprachenAusTitel('Englisch → Deutsch');
    expect(Vorlesen.autoFuer(Seite.vorne), isFalse);
    expect(Vorlesen.autoFuer(Seite.hinten), isFalse);
  });

  test('only the back of a flashcard', () async {
    SharedPreferences.setMockInitialValues(
        {'auto_en': true, 'auto_de': true, 'auto_vorne': false});
    await Vorlesen.tempoLaden();
    Vorlesen.sprachenAusTitel('Englisch → Deutsch');
    expect(Vorlesen.autoFuer(Seite.vorne), isFalse);
    expect(Vorlesen.autoFuer(Seite.hinten), isTrue);
  });

  test('languages for the switches come from the list titles', () {
    expect(Vorlesen.sprachenIn(['Englisch → Deutsch', 'Geographie: Luftbilder']),
        ['en', 'de']);
    expect(
        Vorlesen.sprachenIn(['Französisch → Deutsch', 'Englisch: schwierige Wörter (Deutsch → Englisch)']),
        ['en', 'fr', 'de']);
    expect(Vorlesen.sprachenIn([]), ['de']);
  });
}
