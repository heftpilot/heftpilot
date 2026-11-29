import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart';
import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/utilities/runden.dart';
import 'package:heftpilot/vorschau/vorschau.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// How the child uses the app, for the parents: time per kind of use and
/// time of day, sessions, videos. Everything stays on the device; nothing
/// goes to the server, and the browser preview writes nothing.
/// Decisions: plan-eltern-statistik (23.10.2026).
class Nutzung {
  static const karteikarten = 'karteikarten';
  static const schreiben = 'schreiben';
  static const pruefen = 'pruefen';
  static const rechnen = 'rechnen';
  static const video = 'video';
  static const spiel = 'spiel';

  /// The app in front, whatever the child does.
  static const app = 'app';

  /// Learning, as opposed to playing and the app as a whole.
  static const lernArten = [karteikarten, schreiben, pruefen, rechnen, video];

  /// Times of day, without the minute: morning to 12, midday 12–14,
  /// afternoon 14–18, evening from 18.
  static const fenster = ['morgens', 'mittags', 'nachmittags', 'abends'];

  /// Details stay this long, then only minutes per week and kind.
  static const aufbewahrungWochen = 12;

  /// An app left lying counts at most this long after the last input.
  static const ohneEingabe = Duration(minutes: 15);

  /// Whether anything is counted: not in the browser preview.
  static bool get aktiv => !kIsWeb && Vorschau.aktuell == null;

  /// Replaceable in tests.
  static DateTime Function() jetzt = DateTime.now;

  static String fensterVon(DateTime t) => t.hour < 12
      ? 'morgens'
      : t.hour < 14
          ? 'mittags'
          : t.hour < 18
              ? 'nachmittags'
              : 'abends';

  /// Splits the time from [von] to [bis] at midnight and at the borders of
  /// the times of day: (day, time of day, seconds).
  static List<(String, String, int)> aufteilen(DateTime von, DateTime bis) {
    final teile = <(String, String, int)>[];
    var a = von;
    while (a.isBefore(bis)) {
      final grenzen = [
        DateTime(a.year, a.month, a.day, 12),
        DateTime(a.year, a.month, a.day, 14),
        DateTime(a.year, a.month, a.day, 18),
        DateTime(a.year, a.month, a.day + 1),
      ];
      final naechste = grenzen.firstWhere((g) => g.isAfter(a));
      final e = naechste.isBefore(bis) ? naechste : bis;
      final s = e.difference(a).inSeconds;
      if (s > 0) teile.add((tagText(a), fensterVon(a), s));
      a = e;
    }
    // equal (day, time of day) together
    final summe = <(String, String), int>{};
    for (final (t, f, s) in teile) {
      summe[(t, f)] = (summe[(t, f)] ?? 0) + s;
    }
    return [for (final e in summe.entries) (e.key.$1, e.key.$2, e.value)];
  }

  /// ISO week of [t], e.g. 2026-W43 (the week the Thursday is in).
  static String woche(DateTime t) {
    // in UTC: a day across the change to summer time is 23 hours long
    final tag = DateTime.utc(t.year, t.month, t.day);
    final donnerstag = tag.add(Duration(days: 4 - tag.weekday));
    final erster = DateTime.utc(donnerstag.year, 1, 1);
    final nr = donnerstag.difference(erster).inDays ~/ 7 + 1;
    return '${donnerstag.year}-W${nr.toString().padLeft(2, '0')}';
  }

  /// Once a day at the start: details older than [aufbewahrungWochen] go
  /// into minutes per week and kind.
  static Future<void> verdichten() async {
    if (!aktiv) return;
    final heute = tagText(jetzt());
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getString('nutzung_verdichtet') == heute) return;
    final grenze = jetzt().subtract(const Duration(days: 7 * aufbewahrungWochen));
    await Ablage.nutzungVerdichten(tagText(grenze));
    await prefs.setString('nutzung_verdichtet', heute);
  }
}

/// The last input of the child (a touch, typing, a video playing): clocks
/// stop counting [Nutzung.ohneEingabe] after it.
class Eingabe {
  static final _uhren = <Nutzungsuhr>{};

  static void jetzt() {
    final t = Nutzung.jetzt();
    for (final u in [..._uhren]) {
      u._eingabe(t);
    }
  }
}

/// Time of one kind of use, cut into the times of day it falls in. Runs
/// while the app is in front (another app, screen off: it stands still) and
/// stops counting [Nutzung.ohneEingabe] after the last input. What it
/// counted is written when the app goes to the background and at [ende];
/// learning also goes into the minutes of the day the child sees.
class Nutzungsuhr with WidgetsBindingObserver {
  final String art;

  /// Started and stopped by hand (a video counts while it plays): the
  /// player starts it again after the background, not the app.
  final bool _vonHand;

  /// Start of the part being counted, null while standing still.
  DateTime? _seit;
  DateTime? _letzteEingabe;
  bool _gestartet = false;
  bool _beendet = false;

  /// Parts counted but not yet written.
  final _offen = <(DateTime, DateTime)>[];
  int _gezaehlt = 0;

  /// [laeuft]: starts at once (a page); false: [start] and [stop] by hand
  /// (an own video counts while it plays).
  Nutzungsuhr(this.art, {bool laeuft = true}) : _vonHand = !laeuft {
    if (!Nutzung.aktiv) return;
    WidgetsBinding.instance.addObserver(this);
    Eingabe._uhren.add(this);
    if (laeuft) start();
  }

  bool get laeuft => _seit != null;

  void start() {
    if (_beendet || !Nutzung.aktiv || _seit != null) return;
    final t = Nutzung.jetzt();
    _gestartet = true;
    _seit = t;
    _letzteEingabe = t;
  }

  void stop() => _abschnittEnde(Nutzung.jetzt());

  void _eingabe(DateTime t) {
    final seit = _seit;
    if (seit == null) return;
    final letzte = _letzteEingabe ?? seit;
    if (t.difference(letzte) > Nutzung.ohneEingabe) {
      // lying unused in between: count up to the cut, go on from now
      _abschnittEnde(letzte.add(Nutzung.ohneEingabe));
      _seit = t;
    }
    _letzteEingabe = t;
  }

  void _abschnittEnde(DateTime t) {
    final seit = _seit;
    if (seit == null) return;
    final letzte = _letzteEingabe ?? seit;
    final grenze = letzte.add(Nutzung.ohneEingabe);
    final e = t.isAfter(grenze) ? grenze : t;
    if (e.isAfter(seit)) {
      _offen.add((seit, e));
      _gezaehlt += e.difference(seit).inSeconds;
    }
    _seit = null;
  }

  /// Seconds counted so far.
  int get sekunden {
    final seit = _seit;
    if (seit == null) return _gezaehlt;
    final letzte = _letzteEingabe ?? seit;
    final t = Nutzung.jetzt();
    final grenze = letzte.add(Nutzung.ohneEingabe);
    final e = t.isAfter(grenze) ? grenze : t;
    return _gezaehlt + (e.isAfter(seit) ? e.difference(seit).inSeconds : 0);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_beendet || !_gestartet) return;
    if (state == AppLifecycleState.resumed) {
      if (!_vonHand) start();
    } else if (laeuft) {
      stop();
      _schreiben();
    }
  }

  Future<void> _schreiben() async {
    if (_offen.isEmpty) return;
    final teile = [
      for (final (von, bis) in _offen) ...Nutzung.aufteilen(von, bis)
    ];
    _offen.clear();
    await Ablage.nutzungAddieren(art, teile,
        lernen: Nutzung.lernArten.contains(art));
  }

  /// The use is over (page closed); more calls do nothing. The future
  /// completes when the time is written.
  Future<void> ende() async {
    if (_beendet || !Nutzung.aktiv) return;
    stop();
    _beendet = true;
    WidgetsBinding.instance.removeObserver(this);
    Eingabe._uhren.remove(this);
    await _schreiben();
  }
}

/// Sessions: the app in front; a break of less than [pause] belongs to the
/// same session. Counted on the day the session began.
class Sitzungen {
  static const pause = Duration(minutes: 2);

  DateTime? _vorne;
  DateTime? _weg;
  String? _tag;
  int _laenge = 0;

  Future<void> vorne(DateTime t) async {
    final weg = _weg;
    if (_tag == null || weg == null || t.difference(weg) >= pause) {
      _tag = tagText(t);
      _laenge = 0;
      await Ablage.sitzungNeu(_tag!);
    }
    _vorne = t;
  }

  Future<void> weg(DateTime t) async {
    final vorne = _vorne;
    if (vorne == null) return;
    _vorne = null;
    _weg = t;
    final s = t.difference(vorne).inSeconds;
    if (s <= 0) return;
    _laenge += s;
    await Ablage.sitzungZeit(_tag!, s, _laenge);
  }
}

/// The app as a whole: its time in front and its sessions.
class AppZeit with WidgetsBindingObserver {
  static AppZeit? _laufend;
  final _uhr = Nutzungsuhr(Nutzung.app);
  final _sitzungen = Sitzungen();

  AppZeit._() {
    WidgetsBinding.instance.addObserver(this);
    _sitzungen.vorne(Nutzung.jetzt());
  }

  /// At the start of the app (not in the preview).
  static void starten() {
    if (!Nutzung.aktiv || _laufend != null) return;
    _laufend = AppZeit._();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final t = Nutzung.jetzt();
    if (state == AppLifecycleState.resumed) {
      _sitzungen.vorne(t);
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _sitzungen.weg(t);
    }
  }

  /// For tests.
  static Future<void> beenden() async {
    final a = _laufend;
    _laufend = null;
    if (a == null) return;
    WidgetsBinding.instance.removeObserver(a);
    await a._uhr.ende();
  }
}

/// One video opened: counted as opened at once; at the end how long it ran
/// and whether it was watched (an own video from half its length, YouTube –
/// length unknown – after a minute open).
class VideoZaehler {
  final String _tag;
  VideoZaehler._(this._tag);

  static VideoZaehler? oeffnen() {
    if (!Nutzung.aktiv) return null;
    final z = VideoZaehler._(tagText(Nutzung.jetzt()));
    Ablage.videoGeoeffnet(z._tag);
    return z;
  }

  bool _fertig = false;

  Future<void> ende({required int sekunden, required bool angesehen}) async {
    if (_fertig) return;
    _fertig = true;
    await Ablage.videoEnde(_tag, sekunden: sekunden, angesehen: angesehen);
  }
}
