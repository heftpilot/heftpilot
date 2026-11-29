import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/utilities/inhalte.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'hilfen.dart';

/// "Neue Einträge kommen nicht an": a package that gets a new list on the
/// server must be offered again.
void main() {
  late Directory tmp;
  ServerZugang? aktuell;
  final vorlage = jsonDecode(
          utf8.decode(File('test/fixtures/definition_format.json').readAsBytesSync()))
      as Map<String, dynamic>;

  /// A package with one list per title.
  (List<int>, Paket) paket(List<String> titel, String version) {
    final archiv = Archive();
    for (var i = 0; i < titel.length; i++) {
      final bytes = utf8.encode(jsonEncode({...vorlage, 'title': titel[i]}));
      archiv.addFile(ArchiveFile('${i + 1}.json', bytes.length, bytes));
    }
    final zip = ZipEncoder().encodeBytes(archiv);
    final p = Paket.fromJson({
      'id': 'englisch',
      'titel': 'Englisch',
      'version': version,
      'datei': 'pakete/englisch.zip',
      'sha256': sha256.convert(zip).toString(),
      'inhalt': titel,
    }, format: 2);
    return (zip, p);
  }

  Future<void> laden(List<String> titel, String version) async {
    final (zip, p) = paket(titel, version);
    Inhalte.client = MockClient((r) async => http.Response.bytes(zip, 200));
    await Inhalte.laden(p);
  }

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('heftpilot_neu');
    await testUmgebung(tmp);
    aktuell = const ServerZugang('https://example.org/heftpilot/5c/', 'u', 'p');
    Inhalte.zugangFuerTests = () => aktuell;
  });
  tearDown(() async {
    Inhalte.zugangFuerTests = null;
    await testEnde(tmp);
  });

  test('the server brings a new list: the package is new again', () async {
    await laden(['Liste A'], 'v1');
    // now the server has A and B
    final (_, neu) = paket(['Liste A', 'Liste B'], 'v2');
    expect(await Inhalte.istNeu(neu), isTrue);
    // and the page "Inhalte vom Server" shows the old version, so it offers
    // the update
    expect(await Inhalte.installierteVersion(neu), 'v1');
    // loaded: quiet again
    await laden(['Liste A', 'Liste B'], 'v2');
    expect(await Inhalte.istNeu(neu), isFalse);
    expect(await Inhalte.installierteVersion(neu), 'v2');
  });

  test('all lists of the package deleted on purpose: not pushed again',
      () async {
    await laden(['Liste A', 'Liste B'], 'v1');
    await Ablage.paketEntfernen('englisch');
    final (_, p) = paket(['Liste A', 'Liste B'], 'v2');
    expect(await Inhalte.istNeu(p), isFalse);
    expect(await Inhalte.installierteVersion(p), isNull);
  });

  test('one list deleted on purpose: the package is not pushed again either',
      () async {
    await laden(['Liste A', 'Liste B'], 'v1');
    final l = (await Ablage.listen()).firstWhere((l) => l.titel == 'Liste B');
    await Ablage.listeLoeschen(l.nr);
    final (_, p) = paket(['Liste A', 'Liste B'], 'v2');
    expect(await Inhalte.istNeu(p), isFalse);
  });

  test('a list renamed on the server: the package is new', () async {
    await laden(['Liste A', 'Liste B'], 'v1');
    final (_, p) = paket(['Liste A', 'Liste B neu'], 'v2');
    expect(await Inhalte.istNeu(p), isTrue);
  });

  test('loaded by an older version (no titles remembered): one list is enough',
      () async {
    await laden(['Liste A'], 'v1');
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('inhalt_titel_englisch');
    final (_, neu) = paket(['Liste A', 'Liste B'], 'v2');
    expect(await Inhalte.istNeu(neu), isTrue);
    expect(await Inhalte.installierteVersion(neu), 'v1');
    // no list at all: deleted
    await Ablage.paketEntfernen('englisch');
    expect(await Inhalte.istNeu(neu), isFalse);
  });

  test('forgetting a package forgets the titles too', () async {
    await laden(['Liste A'], 'v1');
    await Inhalte.paketVergessen('englisch');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('paket_englisch'), isNull);
    expect(prefs.getStringList('inhalt_titel_englisch'), isNull);
    final (_, p) = paket(['Liste A'], 'v1');
    expect(await Inhalte.istNeu(p), isTrue); // never loaded
  });
}
