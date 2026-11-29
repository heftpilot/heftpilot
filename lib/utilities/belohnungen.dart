import 'dart:math';

import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/utilities/nutzung.dart';
import 'package:heftpilot/utilities/reise.dart';
import 'package:heftpilot/utilities/runden.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Rules of the parents' rewards (plan "Nutzungsstatistik für Eltern",
/// decision 3). A reward is reached once and stays reached, also when a
/// series breaks off later: it is worked out from what happened since the
/// reward was set up.
class BelohnungsArt {
  /// From N stamps (as before).
  static const stempel = 'stempel';

  /// N weeks in a row at least M minutes of learning.
  static const lernzeit = 'lernzeit';

  /// N cards newly "sicher" since the reward was set up.
  static const karten = 'karten';

  /// N days in a row with the daily goal of rounds.
  static const serie = 'serie';

  static const alle = [stempel, lernzeit, karten, serie];

  static const namen = {
    stempel: 'Stempel',
    lernzeit: 'Lernzeit je Woche',
    karten: 'Karten sicher',
    serie: 'Tagesziel-Serie',
  };
}

/// How far a reward is: [anteil] 0..1 for the bar, [noch] in words for the
/// child, and whether it is reached.
class BelohnungsStand {
  final Belohnung belohnung;
  final double anteil;
  final bool erreicht;
  final String noch;
  const BelohnungsStand(this.belohnung, this.anteil, this.erreicht, this.noch);

  /// Reached, but not yet handed over by the parents.
  bool get offen => erreicht && !belohnung.eingeloest;
}

String _anzahl(int n, String eins, String mehr) => n == 1 ? '1 $eins' : '$n $mehr';

/// What the progress is worked out from (read once from the device).
class BelohnungsDaten {
  final DateTime heute;
  final int stempel;

  /// Learning seconds per day (exercises, arithmetic, videos).
  final Map<String, int> lernenProTag;
  final Map<String, int> rundenProTag;
  final int tagesziel;

  /// Cards newly "sicher" since a day (only the days the rewards ask for).
  final Map<String, int> sicherSeit;

  const BelohnungsDaten({
    required this.heute,
    required this.stempel,
    this.lernenProTag = const {},
    this.rundenProTag = const {},
    this.tagesziel = Runden.standardTagesziel,
    this.sicherSeit = const {},
  });
}

DateTime _montag(DateTime t) => DateTime(t.year, t.month, t.day - (t.weekday - 1));

/// The progress of [b].
BelohnungsStand belohnungsStand(Belohnung b, BelohnungsDaten d) {
  final seit = DateTime.tryParse(b.seit ?? '') ?? d.heute;
  switch (b.art) {
    case BelohnungsArt.lernzeit:
      final ziel = max(1, b.wert) * 60; // seconds per week
      final wochen = max(1, b.wochen);
      final diese = _montag(d.heute);
      var lauf = 0, besterLauf = 0, jetzt = 0;
      for (var m = _montag(seit);
          !m.isAfter(diese);
          m = DateTime(m.year, m.month, m.day + 7)) {
        var s = 0;
        for (var i = 0; i < 7; i++) {
          s += d.lernenProTag[tagText(DateTime(m.year, m.month, m.day + i))] ?? 0;
        }
        if (m == diese) {
          jetzt = s;
          if (s >= ziel) lauf++;
        } else {
          lauf = s >= ziel ? lauf + 1 : 0;
        }
        besterLauf = max(besterLauf, lauf);
      }
      if (besterLauf >= wochen) return BelohnungsStand(b, 1, true, 'geschafft');
      // the run before this week, and this week on its way
      final vorher = jetzt >= ziel ? lauf - 1 : lauf;
      final anteil = (vorher + min(1.0, jetzt / ziel)) / wochen;
      final fehlt = minutenText(ziel - jetzt);
      return BelohnungsStand(
          b,
          anteil.clamp(0, 1),
          false,
          jetzt >= ziel
              ? 'diese Woche geschafft – noch '
                  '${_anzahl(wochen - lauf, 'Woche', 'Wochen')}'
              : wochen == 1
                  ? 'noch $fehlt diese Woche'
                  : 'Woche ${vorher + 1} von $wochen: noch $fehlt diese Woche');
    case BelohnungsArt.karten:
      final ziel = max(1, b.wert);
      final ist = d.sicherSeit[tagText(seit)] ?? 0;
      return ist >= ziel
          ? BelohnungsStand(b, 1, true, 'geschafft')
          : BelohnungsStand(b, ist / ziel, false,
              'noch ${_anzahl(ziel - ist, 'Karte', 'Karten')} sicher machen');
    case BelohnungsArt.serie:
      final ziel = max(1, b.wert);
      bool geschafft(DateTime t) =>
          (d.rundenProTag[tagText(t)] ?? 0) >= d.tagesziel;
      var lauf = 0, besterLauf = 0;
      final heute = DateTime(d.heute.year, d.heute.month, d.heute.day);
      for (var t = DateTime(seit.year, seit.month, seit.day);
          !t.isAfter(heute);
          t = DateTime(t.year, t.month, t.day + 1)) {
        if (geschafft(t)) {
          lauf++;
        } else if (t != heute) {
          lauf = 0; // today may still come
        }
        besterLauf = max(besterLauf, lauf);
      }
      return besterLauf >= ziel
          ? BelohnungsStand(b, 1, true, 'geschafft')
          : BelohnungsStand(b, lauf / ziel, false,
              'noch ${_anzahl(ziel - lauf, 'Tag', 'Tage')} hintereinander das '
              'Tagesziel');
    default:
      final ziel = max(1, b.wert);
      return d.stempel >= ziel
          ? BelohnungsStand(b, 1, true, 'geschafft')
          : BelohnungsStand(b, d.stempel / ziel, false,
              'noch ${_anzahl(ziel - d.stempel, 'Stempel', 'Stempel')}');
  }
}

/// "20 Minuten", "1 Minute".
String minutenText(int sekunden) {
  final m = max(1, (sekunden + 59) ~/ 60);
  return _anzahl(m, 'Minute', 'Minuten');
}

class Belohnungen {
  static const _gemeldetKey = 'belohnungen_gemeldet';

  /// The progress of all rewards, in their order.
  static Future<List<BelohnungsStand>> staende({DateTime? jetzt}) async {
    final heute = jetzt ?? Nutzung.jetzt();
    final lernen = {
      for (final t in await Ablage.uebungstage()) t.tag: t.sekunden
    };
    final sicher = <String, int>{};
    for (final b in Reise.belohnungen) {
      if (b.art != BelohnungsArt.karten) continue;
      final tag = tagText(DateTime.tryParse(b.seit ?? '') ?? heute);
      sicher[tag] ??= await Ablage.sicherSeit(tag);
    }
    final d = BelohnungsDaten(
      heute: heute,
      stempel: Reise.stempel.length,
      lernenProTag: lernen,
      rundenProTag: Runden.proTag,
      tagesziel: Runden.tagesziel,
      sicherSeit: sicher,
    );
    return [for (final b in Reise.belohnungen) belohnungsStand(b, d)];
  }

  static String _schluessel(Belohnung b) =>
      [b.art, b.wert, b.wochen, b.seit ?? '', b.text].join('|');

  /// Rewards reached since the last time this was asked (for the result
  /// page: "Belohnung erreicht"); each is told once. The first time after
  /// the update all reached ones count as told already.
  static Future<List<Belohnung>> neuErreicht({DateTime? jetzt}) async {
    final erreicht = [
      for (final s in await staende(jetzt: jetzt))
        if (s.erreicht) s.belohnung
    ];
    final prefs = await SharedPreferences.getInstance();
    final gemeldet = prefs.getStringList(_gemeldetKey);
    final alle = {for (final b in erreicht) _schluessel(b)};
    await prefs.setStringList(_gemeldetKey, alle.toList());
    if (gemeldet == null) return const [];
    final schon = gemeldet.toSet();
    return [
      for (final b in erreicht)
        if (!schon.contains(_schluessel(b)) && !b.eingeloest) b
    ];
  }
}
