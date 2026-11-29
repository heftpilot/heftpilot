import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/daten/zaehler.dart';
import 'package:heftpilot/utilities/nutzung.dart';
import 'package:heftpilot/utilities/runden.dart';

/// Learning time from before the use was split by kind (only the minutes of
/// the day were kept then).
const ohneAufteilung = 'frueher';

/// Kinds as the parents read them.
const artNamen = {
  Nutzung.karteikarten: 'Karteikarten',
  Nutzung.schreiben: 'Schreiben',
  Nutzung.pruefen: 'Auswahl und Lücke',
  Nutzung.rechnen: 'Rechnen',
  Nutzung.video: 'Videos',
  ohneAufteilung: 'Übungen (ohne Aufteilung)',
  Nutzung.spiel: 'Spiel',
};

/// Learning kinds in the order shown, the old undivided time last.
const lernReihe = [...Nutzung.lernArten, ohneAufteilung];

const fensterNamen = {
  'morgens': 'Morgens (bis 12 Uhr)',
  'mittags': 'Mittags (12–14 Uhr)',
  'nachmittags': 'Nachmittags (14–18 Uhr)',
  'abends': 'Abends (ab 18 Uhr)',
};

/// Minutes for the display, a short use shows at least 1.
int minuten(int sekunden) => sekunden <= 0 ? 0 : (sekunden + 59) ~/ 60;

/// One day: seconds per kind and per time of day (learning and playing
/// apart), its sessions, videos and rounds.
class TagNutzung {
  final String tag;
  final Map<String, int> jeArt;
  final Map<String, int> lernenJeFenster;
  final Map<String, int> spielJeFenster;
  final SitzungsTag? sitzungen;
  final VideoTag? videos;
  final int runden;

  const TagNutzung(this.tag,
      {this.jeArt = const {},
      this.lernenJeFenster = const {},
      this.spielJeFenster = const {},
      this.sitzungen,
      this.videos,
      this.runden = 0});

  int get lernen => [for (final a in lernReihe) jeArt[a] ?? 0].fold(0, _plus);
  int get spiel => jeArt[Nutzung.spiel] ?? 0;

  /// The app in front; never less than learning and playing together.
  int get gesamt {
    final app = jeArt[Nutzung.app] ?? 0;
    return app > lernen + spiel ? app : lernen + spiel;
  }

  bool get leer => gesamt == 0 && (sitzungen?.anzahl ?? 0) == 0;
}

int _plus(int a, int b) => a + b;

/// One week from Monday: its days (all seven, also empty ones), or – older
/// than the keeping time – only the minutes per kind.
class WocheNutzung {
  final DateTime montag;
  final List<TagNutzung> tage;

  /// Only the sum per kind is left (older than 12 weeks).
  final bool nurSumme;
  final Map<String, int> _summe;

  WocheNutzung(this.montag, this.tage)
      : nurSumme = false,
        _summe = const {};
  WocheNutzung.summe(this.montag, Map<String, int> jeArt)
      : nurSumme = true,
        tage = const [],
        _summe = jeArt;

  Map<String, int> get jeArt {
    if (nurSumme) return _summe;
    final s = <String, int>{};
    for (final t in tage) {
      for (final e in t.jeArt.entries) {
        s[e.key] = (s[e.key] ?? 0) + e.value;
      }
    }
    return s;
  }

  int get lernen => [for (final a in lernReihe) jeArt[a] ?? 0].fold(0, _plus);
  int get spiel => jeArt[Nutzung.spiel] ?? 0;
  int get gesamt {
    final app = jeArt[Nutzung.app] ?? 0;
    return app > lernen + spiel ? app : lernen + spiel;
  }

  /// Share of learning in the time the app was in front, 0..100.
  int get lernAnteil => gesamt == 0 ? 0 : (100 * lernen / gesamt).round();

  Map<String, int> _summeFenster(Map<String, int> Function(TagNutzung) f) {
    final s = <String, int>{};
    for (final t in tage) {
      for (final e in f(t).entries) {
        s[e.key] = (s[e.key] ?? 0) + e.value;
      }
    }
    return s;
  }

  Map<String, int> get lernenJeFenster =>
      _summeFenster((t) => t.lernenJeFenster);
  Map<String, int> get spielJeFenster => _summeFenster((t) => t.spielJeFenster);

  int get sitzungen =>
      [for (final t in tage) t.sitzungen?.anzahl ?? 0].fold(0, _plus);
  int get sitzungSekunden =>
      [for (final t in tage) t.sitzungen?.sekunden ?? 0].fold(0, _plus);
  int get laengsteSitzung => [for (final t in tage) t.sitzungen?.laengste ?? 0]
      .fold(0, (a, b) => b > a ? b : a);

  int get videosGeoeffnet =>
      [for (final t in tage) t.videos?.geoeffnet ?? 0].fold(0, _plus);
  int get videosAngesehen =>
      [for (final t in tage) t.videos?.angesehen ?? 0].fold(0, _plus);
  int get videoSekunden =>
      [for (final t in tage) t.videos?.sekunden ?? 0].fold(0, _plus);

  int get runden => [for (final t in tage) t.runden].fold(0, _plus);

  bool get leer => nurSumme ? gesamt == 0 : tage.every((t) => t.leer);
}

/// The week of [montag] from [alle], or one with seven empty days.
WocheNutzung wocheMit(List<WocheNutzung> alle, DateTime montag) {
  for (final w in alle) {
    if (w.montag == montag && !w.nurSumme) return w;
  }
  return WocheNutzung(montag, [
    for (var i = 0; i < 7; i++)
      TagNutzung(tagText(DateTime(montag.year, montag.month, montag.day + i)))
  ]);
}

DateTime _montag(DateTime t) =>
    DateTime(t.year, t.month, t.day - (t.weekday - 1));

/// Weeks from the one of [heute] back, newest first: weeks with details
/// (the current one always, earlier ones only with something in them),
/// then the summed-up older ones.
List<WocheNutzung> wochenNutzung({
  required DateTime heute,
  required List<NutzungsZeile> zeilen,
  required List<TagesZeit> uebungstage,
  required List<SitzungsTag> sitzungen,
  required List<VideoTag> videos,
  required Map<(String, String), int> verdichtet,
  Map<String, int> rundenProTag = const {},
}) {
  final tage = <String, Map<String, int>>{};
  final lernF = <String, Map<String, int>>{};
  final spielF = <String, Map<String, int>>{};
  for (final z in zeilen) {
    final art = tage.putIfAbsent(z.tag, () => {});
    art[z.art] = (art[z.art] ?? 0) + z.sekunden;
    final f = Nutzung.lernArten.contains(z.art)
        ? lernF.putIfAbsent(z.tag, () => {})
        : z.art == Nutzung.spiel
            ? spielF.putIfAbsent(z.tag, () => {})
            : null;
    if (f != null) f[z.fenster] = (f[z.fenster] ?? 0) + z.sekunden;
  }
  // learning minutes from before the split: what the day has more than its
  // split learning time
  for (final u in uebungstage) {
    final art = tage.putIfAbsent(u.tag, () => {});
    final geteilt = [for (final a in Nutzung.lernArten) art[a] ?? 0]
        .fold(0, _plus);
    if (u.sekunden > geteilt) art[ohneAufteilung] = u.sekunden - geteilt;
  }
  final sitz = {for (final s in sitzungen) s.tag: s};
  final vid = {for (final v in videos) v.tag: v};
  final alleTage = {...tage.keys, ...sitz.keys, ...vid.keys};

  TagNutzung tag(String t) => TagNutzung(t,
      jeArt: tage[t] ?? const {},
      lernenJeFenster: lernF[t] ?? const {},
      spielJeFenster: spielF[t] ?? const {},
      sitzungen: sitz[t],
      videos: vid[t],
      runden: rundenProTag[t] ?? 0);

  final diese = _montag(heute);
  final montage = {
    diese,
    for (final t in alleTage) _montag(DateTime.parse(t)),
  }.toList()
    ..sort((a, b) => b.compareTo(a));
  final ergebnis = <WocheNutzung>[];
  for (final m in montage) {
    if (m.isAfter(diese)) continue; // days in the future (clock turned back)
    final woche = WocheNutzung(m, [
      for (var i = 0; i < 7; i++) tag(tagText(DateTime(m.year, m.month, m.day + i)))
    ]);
    if (m == diese || !woche.leer) ergebnis.add(woche);
  }
  // summed-up weeks, newest first, after the detailed ones
  final summen = <String, Map<String, int>>{};
  for (final e in verdichtet.entries) {
    final (woche, art) = e.key;
    summen.putIfAbsent(woche, () => {})[art] = e.value;
  }
  final schon = {for (final w in ergebnis) Nutzung.woche(w.montag)};
  final aelter = summen.keys.where((w) => !schon.contains(w)).toList()
    ..sort((a, b) => b.compareTo(a));
  for (final w in aelter) {
    ergebnis.add(WocheNutzung.summe(_montagVonWoche(w), summen[w]!));
  }
  return ergebnis;
}

/// Monday of an ISO week "2026-W43".
DateTime _montagVonWoche(String woche) {
  final jahr = int.parse(woche.substring(0, 4));
  final nr = int.parse(woche.substring(6));
  // the 4th of January is always in week 1
  final vierter = DateTime(jahr, 1, 4);
  final ersterMontag = DateTime(jahr, 1, 4 - (vierter.weekday - 1));
  return DateTime(ersterMontag.year, ersterMontag.month,
      ersterMontag.day + 7 * (nr - 1));
}

/// Read from the device for the parents' page.
Future<List<WocheNutzung>> wochenNutzungLaden(
        {DateTime? jetzt, Map<String, int> rundenProTag = const {}}) async =>
    wochenNutzung(
      heute: jetzt ?? DateTime.now(),
      zeilen: await Ablage.nutzung(),
      uebungstage: await Ablage.uebungstage(),
      sitzungen: await Ablage.sitzungen(),
      videos: await Ablage.videoTage(),
      verdichtet: await Ablage.nutzungWochen(),
      rundenProTag: rundenProTag,
    );
