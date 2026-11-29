import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/daten/listendatei.dart';
import 'package:heftpilot/utilities/inhalte.dart';
import 'package:heftpilot/utilities/medien.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'hilfen.dart';

const _liste = {
  'title': 'Geographie: Luftbilder',
  'description': '',
  'words': [
    {
      'word': 'Schräg oder senkrecht?',
      'definition': 'Schräg',
      'medien': {
        'vorne': [
          {
            'art': 'bild',
            'datei': 'medien/geographie/bild.jpg',
            'quelle': 'Wikimedia Commons, CC0'
          },
          {'art': 'video', 'server': 'geo/flug.mp4', 'quelle': 'eigene'},
        ],
        'hinten': [
          {'art': 'youtube', 'id': 'V5k3aKdhpYk', 'quelle': 'YouTube'}
        ],
      },
    },
    {'word': 'ohne Medien', 'definition': 'x'},
  ],
};

void main() {
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('heftpilot_medien');
    await testUmgebung(tmp);
    Inhalte.zugangFuerTests = () => const ServerZugang(
        'https://example.org/heftpilot/2026-27-5c', 'u', 'p');
  });

  tearDown(() async {
    await testEnde(tmp);
    Inhalte.zugangFuerTests = null;
  });

  test('media of a card survive the import and are split by side', () async {
    await Ablage.uebernehmen([listeLesen(jsonEncode(_liste))]);
    final l = (await Ablage.listen()).single;
    final w = await Ablage.karten(l.nr);
    final vorne = w.first.medienVorne;
    expect(vorne.map((m) => m.art), ['bild', 'video']);
    expect(vorne.first.quelle, 'Wikimedia Commons, CC0');
    expect(w.first.medienHinten.single.id, 'V5k3aKdhpYk');
    expect(w.last.medien, isNull);
    expect(w.last.medienVorne, isEmpty);
  });

  test('media files of a package are kept, nothing outside medien/', () async {
    final entpackt = Directory('${tmp.path}/entpackt');
    await File('${entpackt.path}/medien/geographie/bild.jpg')
        .create(recursive: true);
    await Medien.ausZipUebernehmen(entpackt);
    final m = Medium.fromJson(
        (_liste['words'] as List).first['medien']['vorne'][0]);
    expect(await Medien.lokal(m), isNotNull);
    expect(Medien.dateiPfadOk('medien/../../x.db'), isFalse);
    expect(Medien.dateiPfadOk('/etc/passwd'), isFalse);
  });

  test('server media come from the class folder with the login', () async {
    final m = Medium.fromJson({'art': 'bild', 'server': 'geo/b.jpg'});
    final q = await Medien.serverQuelle(m);
    expect(q!.$1.toString(),
        'https://example.org/heftpilot/2026-27-5c/medien/geo/b.jpg');
    expect(q.$2['Authorization'], startsWith('Basic '));
    expect(
        await Medien.serverQuelle(
            Medium.fromJson({'art': 'bild', 'server': '../x.jpg'})),
        isNull);

    var abrufe = 0;
    Inhalte.client = MockClient((r) async {
      abrufe++;
      return http.Response.bytes([1, 2, 3], 200);
    });
    expect(await (await Medien.serverDatei(m))!.readAsBytes(), [1, 2, 3]);
    await Medien.serverDatei(m); // second time from the cache
    expect(abrufe, 1);
  });

  test('YouTube view stays on the player', () {
    expect(Medien.youtubeIdOk('V5k3aKdhpYk'), isTrue);
    expect(Medien.youtubeIdOk('x"><script>'), isFalse);
    bool ok(String u, {bool haupt = false}) =>
        Medien.youtubeErlaubtAdresse(u, hauptseite: haupt);
    expect(ok('${Medien.youtubeBasis}/', haupt: true), isTrue);
    expect(ok('https://www.youtube-nocookie.com/embed/V5k3aKdhpYk?rel=0'),
        isTrue);
    expect(ok('https://www.youtube.com/watch?v=V5k3aKdhpYk', haupt: true),
        isFalse);
    expect(ok('https://www.youtube.com/watch?v=abc'), isFalse);
    expect(ok('https://example.com/embed/x'), isFalse);
  });

  test('a tapped link of the player gets a hint, what the player loads by '
      'itself does not', () {
    bool hinweis(String u, {bool haupt = true}) =>
        Medien.youtubeLinkAngetippt(u, hauptseite: haupt);
    // the logo, "watch on YouTube", the channel, another video: whole page
    expect(hinweis('https://www.youtube.com/watch?v=V5k3aKdhpYk'), isTrue);
    expect(hinweis('https://www.youtube.com/@kanal'), isTrue);
    expect(hinweis('https://youtu.be/V5k3aKdhpYk'), isTrue);
    // Android: the app link that follows the web one
    expect(hinweis('intent://www.youtube.com/watch?v=x#Intent;end'), isTrue);
    expect(hinweis('vnd.youtube:V5k3aKdhpYk'), isTrue);
    // frames of the player (ads, its own pages): no hint
    expect(hinweis('https://googleads.g.doubleclick.net/pagead/x', haupt: false),
        isFalse);
    expect(hinweis('https://www.youtube.com/watch?v=x', haupt: false), isFalse);
    // what loads anyway is no blocked tap
    expect(hinweis('${Medien.youtubeBasis}/'), isFalse);
    expect(hinweis('about:blank'), isFalse);
    expect(hinweis('https://www.youtube-nocookie.com/embed/V5k3aKdhpYk',
        haupt: false), isFalse);
    // no scheme that leaves the app
    expect(hinweis('javascript:void(0)'), isFalse);
    expect(hinweis('data:text/html,x'), isFalse);
  });
}
