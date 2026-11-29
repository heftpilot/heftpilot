import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/daten/paket_zip.dart';
import 'package:heftpilot/utilities/inhalte.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'hilfen.dart';

final _seite = Uri.parse('https://example.org/konto/app-vorschau/?basis=x');
const _basis = '/konto/vorschau/e/12/';

List<int> _zip({bool mitMedium = true}) {
  final liste = File('test/fixtures/definition_format.json').readAsBytesSync();
  final a = Archive()..addFile(ArchiveFile('1.json', liste.length, liste));
  if (mitMedium) a.addFile(ArchiveFile('medien/mathe/bild.webp', 3, [1, 2, 3]));
  return ZipEncoder().encodeBytes(a);
}

Map<String, Object?> _katalog(List<int> zip, {String? eintrag}) => {
      'format': 1,
      'pakete': [
        {
          'id': 'mathe',
          'titel': 'Mathematik',
          'version': 'v1',
          'datei': 'pakete/mathe.zip',
          'sha256': sha256.convert(zip).toString(),
          'inhalt': ['x'],
        }
      ],
      if (eintrag != null) 'vorschau': {'eintrag': eintrag},
    };

http.Response _json(Object j, int status) => http.Response.bytes(
    utf8.encode(jsonEncode(j)), status,
    headers: {'content-type': 'application/json'});

void main() {
  late Directory tmp;
  late http.Client vorher;
  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('heftpilot_vorschau_laden');
    await testUmgebung(tmp);
    vorher = Inhalte.client;
  });
  tearDown(() async {
    Inhalte.client = vorher;
    await testEnde(tmp);
  });

  test('catalogue and package from the base, no user and password, lists in '
      'the database, no media written', () async {
    final zip = _zip();
    final adressen = <String>[];
    Inhalte.client = MockClient((r) async {
      adressen.add(r.url.toString());
      expect(r.headers.containsKey('Authorization'), isFalse);
      return r.url.path.endsWith('katalog.json')
          ? _json(_katalog(zip, eintrag: 'mathe/2026-10-06-runden'), 200)
          : http.Response.bytes(zip, 200);
    });
    final v = await Inhalte.vorschauLaden(_basis, seite: _seite);
    expect(adressen, [
      'https://example.org/konto/vorschau/e/12/katalog.json',
      'https://example.org/konto/vorschau/e/12/pakete/mathe.zip',
    ]);
    expect(v.anzahl, 1);
    expect(v.eintrag, 'mathe/2026-10-06-runden'); // from the catalogue
    final l = (await Ablage.listen()).single;
    expect(l.paket, 'mathe');
    expect(l.klasse, Inhalte.vorschauKlasse);
    expect(Directory('${tmp.path}/heftpilot_medien').existsSync(), isFalse);
  });

  test('the entry of the address goes before the one of the catalogue',
      () async {
    final zip = _zip();
    Inhalte.client = MockClient((r) async => r.url.path.endsWith('.json')
        ? _json(_katalog(zip, eintrag: 'a'), 200)
        : http.Response.bytes(zip, 200));
    final v = await Inhalte.vorschauLaden(_basis, eintrag: 'b', seite: _seite);
    expect(v.eintrag, 'b');
  });

  test('umlauts of the catalogue are read as UTF-8 even without a charset',
      () async {
    final zip = _zip();
    final k = _katalog(zip);
    (k['pakete'] as List).first['titel'] = 'Gemüse';
    Inhalte.client = MockClient((r) async => r.url.path.endsWith('.json')
        ? http.Response.bytes(utf8.encode(jsonEncode(k)), 200)
        : http.Response.bytes(zip, 200));
    final v = await Inhalte.vorschauLaden(_basis, seite: _seite);
    expect(v.katalog.pakete.single.titel, contains('Gemüse'));
  });

  test('errors of the server come with their text', () async {
    Future<VorschauFehler> fehler(http.Response antwort) async {
      Inhalte.client = MockClient((r) async => antwort);
      try {
        await Inhalte.vorschauLaden(_basis, seite: _seite);
      } on VorschauFehler catch (f) {
        return f;
      }
      fail('no error');
    }

    final a = await fehler(_json({'text': 'Bitte bei Heftpilot anmelden.'}, 401));
    expect(a.anmelden, isTrue);
    expect(a.text, 'Bitte bei Heftpilot anmelden.');

    final b = await fehler(_json({'text': 'Gibt es nicht.'}, 404));
    expect((b.status, b.anmelden, b.text), (404, false, 'Gibt es nicht.'));

    final c = await fehler(_json({
      'text': 'Der Entwurf hat noch Fehler – erst beheben.',
      'fehler': ['Zeile 3: Antwort fehlt', 'Zeile 7: unbekanntes Feld'],
    }, 409));
    expect(c.status, 409);
    expect(c.fehler, hasLength(2));
    expect(c.text, contains('Fehler – erst'));

    // no JSON: a plain text of its own
    final d = await fehler(http.Response('<html>', 500));
    expect(d.text, 'Fehler vom Server (500).');
  });

  test('a damaged package is refused', () async {
    final zip = _zip();
    Inhalte.client = MockClient((r) async => r.url.path.endsWith('.json')
        ? _json(_katalog(zip), 200)
        : http.Response.bytes([...zip, 0], 200));
    expect(() => Inhalte.vorschauLaden(_basis, seite: _seite),
        throwsA(isA<InhalteFehler>()));
  });

  test('PaketZip.ausBytes refuses what is no ZIP', () async {
    expect(() => PaketZip.ausBytes([1, 2, 3, 4]), throwsA(isA<Exception>()));
    expect(await PaketZip.ausBytes(_zip(), paket: 'mathe'), 1);
  });
}
