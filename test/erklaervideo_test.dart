import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/daten/inhalt.dart';
import 'package:heftpilot/daten/listendatei.dart';
import 'package:heftpilot/utilities/medien.dart';
import 'package:heftpilot/utilities/wortkasten.dart';
import 'package:heftpilot/widgets/listen_seite.dart';
import 'package:heftpilot/widgets/medien_anzeige.dart';

import 'hilfen.dart';

const _youtube = {'art': 'youtube', 'id': 'V5k3aKdhpYk', 'quelle': 'YouTube'};
const _eigenes = {'art': 'video', 'server': 'geo/flug.mp4'};

Karte _karte(int nr, {List<Map<String, String>> vorne = const []}) => Karte(
      nr: nr,
      frage: 'Frage $nr',
      antworten: ['A$nr'],
      medien: vorne.isEmpty ? null : jsonEncode({'vorne': vorne}),
      klasse: 'k',
      dokument: 'geo/x',
      schluessel: 'geo/x-$nr',
    );

Erklaervideo _v(Map<String, String> m, [String frage = 'Frage 1']) =>
    Erklaervideo(Medium.fromJson(m), frage);

void main() {
  late Directory tmp;
  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('heftpilot_erklaervideo');
    await testUmgebung(tmp);
  });
  tearDown(() async {
    Medien.youtubeErlaubt = false;
    await testEnde(tmp);
  });

  group('a round', () {
    final karten = [
      for (var i = 1; i <= 8; i++)
        _karte(i, vorne: i == 5 ? [_youtube] : const [])
    ];

    test('a new card with a video comes first', () {
      for (var s = 0; s < 20; s++) {
        final runde =
            Wortkasten.videoZuerst([...karten]..shuffle(Random(s)));
        expect(runde.first.nr, 5);
        expect(runde.toSet(), karten.toSet());
      }
    });

    test('once practised it is mixed like the others', () async {
      await Wortkasten.antwort(karten[4], false);
      final stellen = {
        for (var s = 0; s < 20; s++)
          Wortkasten.videoZuerst([...karten]..shuffle(Random(s)))
              .indexWhere((k) => k.nr == 5)
      };
      expect(stellen.length, greaterThan(1));
    });

    test('several new video cards in the order of the list', () {
      final mehr = [
        _karte(3, vorne: [_eigenes]),
        _karte(1),
        _karte(2, vorne: [_youtube]),
      ];
      expect([for (final k in Wortkasten.videoZuerst(mehr)) k.nr], [2, 3, 1]);
    });

    test('no video: the round stays as it was', () {
      final ohne = [_karte(3), _karte(1), _karte(2)];
      expect(Wortkasten.videoZuerst(ohne), ohne);
    });
  });

  group('the field on the list page', () {
    test('the videos of the cards, in order, each once', () {
      final v = ErklaervideoFeld.ausKarten([
        _karte(1, vorne: [_youtube]),
        _karte(2),
        _karte(3, vorne: [_eigenes, _youtube]),
      ]);
      expect([for (final m in v) m.medium.art], ['youtube', 'video']);
      expect([for (final m in v) m.frage], ['Frage 1', 'Frage 3']);
    });

    testWidgets('allowed: "Erklärvideo ansehen"', (t) async {
      Medien.youtubeErlaubt = true;
      await t.pumpWidget(MaterialApp(
          home: Scaffold(
              body: ErklaervideoFeld([_v(_youtube)]))));
      expect(find.text('Erklärvideo ansehen'), findsOneWidget);
    });

    testWidgets('two videos without a title: "Erklärvideo" and the question',
        (t) async {
      Medien.youtubeErlaubt = true;
      await t.pumpWidget(MaterialApp(
          home: Scaffold(
              body: ErklaervideoFeld(
                  [_v(_youtube, 'Frage A'), _v(_eigenes, 'Frage B')]))));
      expect(find.text('Erklärvideos (2)'), findsOneWidget);
      expect(find.text('Erklärvideo'), findsNWidgets(2));
      expect(find.text('Frage A'), findsOneWidget);
      expect(find.text('Frage B'), findsOneWidget);
    });

    testWidgets('three videos: named in the order of the cards', (t) async {
      Medien.youtubeErlaubt = true;
      Map<String, String> yt(String id, String quelle) =>
          {'art': 'youtube', 'id': id, 'quelle': quelle};
      final karten = [
        _karte(1, vorne: [yt('V5k3aKdhpYk', 'YouTube, Kanal A, Brüche kürzen')]),
        _karte(2),
        _karte(3, vorne: [yt('aaaaaaaaaaa', 'YouTube, Kanal B, Runden, einfach erklärt')]),
        _karte(4, vorne: [yt('bbbbbbbbbbb', 'YouTube, Kanal C, Zahlenstrahl')]),
      ];
      karten[2] = Karte(
          nr: 3,
          frage: 'Wie rundet man? (Ergänzung)',
          antworten: const ['A3'],
          medien: karten[2].medien,
          klasse: 'k',
          dokument: 'geo/x',
          schluessel: 'geo/x-3');
      await t.pumpWidget(MaterialApp(
          home: Scaffold(
              body: SingleChildScrollView(
                  child: ErklaervideoFeld(ErklaervideoFeld.ausKarten(karten))))));
      expect(find.text('Erklärvideos (3)'), findsOneWidget);
      final namen = ['Brüche kürzen', 'Runden, einfach erklärt', 'Zahlenstrahl'];
      for (final n in namen) {
        expect(find.text(n), findsOneWidget);
      }
      final y = [for (final n in namen) t.getTopLeft(find.text(n)).dy];
      expect(y[0], lessThan(y[1]));
      expect(y[1], lessThan(y[2]));
      // the question under the name, without the mark "(Ergänzung)"
      expect(find.text('Wie rundet man?'), findsOneWidget);
      expect(find.textContaining('Ergänzung'), findsNothing);
      expect(find.text('Frage 1'), findsOneWidget);
    });

    test('title: the part of the source after the second comma', () {
      Medium q(String s) => Medium.fromJson({'art': 'youtube', 'quelle': s});
      expect(q('YouTube, Kanal, Titel').videoTitel, 'Titel');
      expect(q('YouTube, Kanal, Titel, mit Komma').videoTitel, 'Titel, mit Komma');
      expect(q('YouTube, Kanal').videoTitel, isNull);
      expect(q('YouTube').videoTitel, isNull);
      expect(q('YouTube, Kanal, ').videoTitel, isNull);
      expect(q('').videoTitel, isNull);
    });

    testWidgets('YouTube not allowed: the hint for the parents', (t) async {
      await t.pumpWidget(MaterialApp(
          home: Scaffold(
              body: ErklaervideoFeld([_v(_youtube)]))));
      expect(find.text('Erklärvideo ansehen'), findsNothing);
      expect(find.textContaining('im Eltern-Bereich freischalten'),
          findsOneWidget);
    });

    testWidgets('the list page shows it above the exercises', (t) async {
      Medien.youtubeErlaubt = true;
      await t.runAsync(() => Ablage.uebernehmen([
            listeLesen(
                jsonEncode({
                  'title': 'Geographie: Luftbilder',
                  'words': [
                    {'word': 'a?', 'definition': 'A'},
                    {
                      'word': 'b?',
                      'definition': 'B',
                      'medien': {
                        'vorne': [_youtube]
                      },
                    },
                  ],
                }),
                klasse: 'k'),
          ]));
      final liste = (await t.runAsync(Ablage.listen))!.single;
      await t.pumpWidget(MaterialApp(home: ListenSeite(liste: liste)));
      for (var i = 0; i < 20; i++) {
        await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
        await t.pump();
      }
      final video = t.getTopLeft(find.text('Erklärvideo ansehen'));
      final karteikarten = t.getTopLeft(find.text('Karteikarten'));
      expect(video.dy, lessThan(karteikarten.dy));
    });
  });
}
