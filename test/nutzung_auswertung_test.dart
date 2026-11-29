import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/daten/zaehler.dart';
import 'package:heftpilot/utilities/nutzung.dart';
import 'package:heftpilot/utilities/nutzung_auswertung.dart';

void main() {
  final heute = DateTime(2026, 10, 23, 15); // a Friday

  List<WocheNutzung> wochen({
    List<NutzungsZeile> zeilen = const [],
    List<TagesZeit> uebungstage = const [],
    List<SitzungsTag> sitzungen = const [],
    List<VideoTag> videos = const [],
    Map<(String, String), int> verdichtet = const {},
  }) =>
      wochenNutzung(
          heute: heute,
          zeilen: zeilen,
          uebungstage: uebungstage,
          sitzungen: sitzungen,
          videos: videos,
          verdichtet: verdichtet,
          rundenProTag: const {'2026-10-21': 3});

  test('the current week always, with its seven days from Monday', () {
    final w = wochen();
    expect(w, hasLength(1));
    expect(w.single.montag, DateTime(2026, 10, 19));
    expect([for (final t in w.single.tage) t.tag].first, '2026-10-19');
    expect(w.single.tage, hasLength(7));
    expect(w.single.runden, 3);
  });

  test('per kind, learning apart from playing, share of learning', () {
    final w = wochen(zeilen: const [
      NutzungsZeile('2026-10-21', Nutzung.karteikarten, 'nachmittags', 600),
      NutzungsZeile('2026-10-21', Nutzung.rechnen, 'abends', 300),
      NutzungsZeile('2026-10-22', Nutzung.spiel, 'nachmittags', 300),
      NutzungsZeile('2026-10-21', Nutzung.app, 'nachmittags', 1200),
      NutzungsZeile('2026-10-22', Nutzung.app, 'nachmittags', 600),
    ], uebungstage: const [
      TagesZeit('2026-10-21', 900, 20), // the same learning: nothing extra
    ]).single;
    expect((w.lernen, w.spiel, w.gesamt), (900, 300, 1800));
    expect(w.lernAnteil, 50);
    expect(w.lernenJeFenster, {'nachmittags': 600, 'abends': 300});
    expect(w.spielJeFenster, {'nachmittags': 300});
    expect(w.jeArt[ohneAufteilung], isNull);
    final mittwoch = w.tage[2];
    expect((mittwoch.tag, mittwoch.lernen, mittwoch.runden),
        ('2026-10-21', 900, 3));
  });

  test('learning minutes from before the split show as "ohne Aufteilung"',
      () {
    final w = wochen(uebungstage: const [TagesZeit('2026-10-12', 1500, 30)]);
    expect(w, hasLength(2));
    expect(w[1].montag, DateTime(2026, 10, 12));
    expect(w[1].jeArt[ohneAufteilung], 1500);
    expect(w[1].lernen, 1500);
  });

  test('sessions and videos are summed for the week', () {
    final w = wochen(sitzungen: const [
      SitzungsTag('2026-10-20', 2, 1500, 1200),
      SitzungsTag('2026-10-22', 1, 600, 600),
    ], videos: const [
      VideoTag('2026-10-20', 3, 2, 420),
    ]).single;
    expect((w.sitzungen, w.sitzungSekunden, w.laengsteSitzung),
        (3, 2100, 1200));
    expect((w.videosGeoeffnet, w.videosAngesehen, w.videoSekunden),
        (3, 2, 420));
  });

  test('empty earlier weeks are left out; older ones only as sums', () {
    final w = wochen(
      zeilen: const [
        NutzungsZeile('2026-09-30', Nutzung.schreiben, 'morgens', 60),
      ],
      verdichtet: const {
        ('2026-W27', Nutzung.karteikarten): 900,
        ('2026-W27', Nutzung.spiel): 120,
        ('2026-W30', Nutzung.rechnen): 300,
      },
    );
    expect([for (final x in w) (x.montag, x.nurSumme)], [
      (DateTime(2026, 10, 19), false),
      (DateTime(2026, 9, 28), false),
      (DateTime(2026, 7, 20), true),
      (DateTime(2026, 6, 29), true),
    ]);
    expect((w[3].lernen, w[3].spiel), (900, 120));
    expect(w[3].tage, isEmpty);
  });

  test('minutes for the display', () {
    expect(minuten(0), 0);
    expect(minuten(1), 1);
    expect(minuten(60), 1);
    expect(minuten(61), 2);
  });
}
