import 'package:flutter/foundation.dart';
import 'package:heftpilot/utilities/wortkasten.dart';
import 'package:heftpilot/utilities/darstellung.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Short rounds and what they earn: a round of at most
/// [Wortkasten.rundenGroesse] cards is "geschafft" with 75 % right; each
/// round done earns a puzzle piece of the next city and a short game. Days
/// with rounds give the daily goal and a streak without punishment. All of it
/// stays on the device; the parents see the numbers in their area.

/// Share of right answers for a round to count.
const geschafftAnteil = 0.75;

/// Pieces of the puzzle of one city.
const puzzleTeile = 6;

/// A round counts only from this many cards (a list with fewer cards: all of
/// them), so one card at a time cannot earn pieces, goals and games.
const mindestRunde = 5;

/// All cards done, and at least 75 % of them right. [verfuegbar] is the
/// number of cards the list has: a smaller list can make a round of all its
/// cards, but never fewer than [mindestRunde] otherwise.
bool rundeGeschafft(int richtig, int gesamt, {int verfuegbar = 1 << 30}) =>
    gesamt > 0 &&
    gesamt >= (verfuegbar < mindestRunde ? verfuegbar : mindestRunde) &&
    richtig >= (gesamt * geschafftAnteil) - 1e-9;

String tagText(DateTime d) => '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// The day [n] days before [d], counted in calendar days: a day with the
/// clock changed is not 24 hours long, so no Duration arithmetic.
DateTime tagVor(DateTime d, int n) => DateTime(d.year, d.month, d.day - n);

/// Whole calendar days from [von] to [bis] (negative when [bis] is earlier),
/// also over a change of the clock.
int tageZwischen(DateTime von, DateTime bis) =>
    DateTime.utc(bis.year, bis.month, bis.day)
        .difference(DateTime.utc(von.year, von.month, von.day))
        .inDays;

/// Days in a row with at least one round, counted back from today. A day
/// without a round does not break the streak once a week (one free day in
/// any seven); today does not count against the streak until it is over.
/// Free days are not counted.
int serieBerechnen(Set<String> tage, DateTime heute) {
  if (tage.isEmpty) return 0;
  final erster = tage.reduce((a, b) => a.compareTo(b) < 0 ? a : b);
  var tag = DateTime(heute.year, heute.month, heute.day);
  if (!tage.contains(tagText(tag))) tag = tagVor(tag, 1);
  var serie = 0;
  DateTime? letzteLuecke;
  while (tagText(tag).compareTo(erster) >= 0) {
    if (tage.contains(tagText(tag))) {
      serie++;
    } else if (letzteLuecke == null ||
        tageZwischen(tag, letzteLuecke) >= 7) {
      letzteLuecke = tag; // the free day
    } else {
      break;
    }
    tag = tagVor(tag, 1);
  }
  return serie;
}

/// Settings of the parents and what was achieved.
class Runden {
  /// Counts up when a result page has worked out stamps, rounds and puzzle:
  /// the pages below it (start, list, progress) load their numbers again
  /// then, not already when the exercise page is replaced by the result.
  static final ValueNotifier<int> geaendert = ValueNotifier(0);

  static const _tageKey = 'runden_tage'; // "2026-10-16:3"
  static const _zielKey = 'tagesziel';
  static const _groesseKey = 'runden_groesse';
  static const _spielKey = 'spiel_an';
  static const _puzzleKey = 'puzzle_';

  static const standardTagesziel = 2;

  /// Short rounds of 6 cards are the standard; with them three rounds a day.
  static const kurzeRunde = 6;
  static const langeRunde = 12;

  /// Rounds per day.
  static Map<String, int> proTag = {};
  static int tagesziel = standardTagesziel;

  /// Null: the standard of the look (on when playful, off when plain).
  static bool? spielGewaehlt;

  static Future<void> laden() async {
    final prefs = await SharedPreferences.getInstance();
    proTag = {};
    for (final e in prefs.getStringList(_tageKey) ?? const <String>[]) {
      final i = e.lastIndexOf(':');
      final n = i < 0 ? null : int.tryParse(e.substring(i + 1));
      if (n != null) proTag[e.substring(0, i)] = n;
    }
    groesseGewaehlt = prefs.getInt(_groesseKey);
    zielGewaehlt = prefs.getInt(_zielKey);
    Darstellung.beiAenderung = anwenden;
    anwenden();
    spielGewaehlt = prefs.getBool(_spielKey);
  }

  /// Whether a game follows a round.
  static bool get spielAn => spielGewaehlt ?? !Darstellung.sachlich;

  static Future<void> spielSetzen(bool an) async {
    spielGewaehlt = an;
    await (await SharedPreferences.getInstance()).setBool(_spielKey, an);
  }

  /// Null: the standard of the look (short for the playful one, normal for
  /// the plain one, which is for older children).
  static int? groesseGewaehlt;
  static int? zielGewaehlt;

  /// Works out cards per round and daily goal from the choices and the look.
  /// Three short rounds or two long ones, as long as the parents did not
  /// choose a goal themselves.
  static void anwenden() {
    Wortkasten.rundenGroesse = groesseGewaehlt ??
        (Darstellung.sachlich ? langeRunde : kurzeRunde);
    tagesziel = zielGewaehlt ??
        (Wortkasten.rundenGroesse <= kurzeRunde ? 3 : standardTagesziel);
  }

  /// Cards per round (6 or 12).
  static Future<void> rundeSetzen(int karten) async {
    groesseGewaehlt = karten;
    anwenden();
    await (await SharedPreferences.getInstance()).setInt(_groesseKey, karten);
  }

  static Future<void> tageszielSetzen(int runden) async {
    tagesziel = zielGewaehlt = runden.clamp(1, 5);
    await (await SharedPreferences.getInstance()).setInt(_zielKey, tagesziel);
  }

  /// A round was done today.
  static Future<void> rundeZaehlen({DateTime? jetzt}) async {
    final tag = tagText(jetzt ?? DateTime.now());
    proTag[tag] = (proTag[tag] ?? 0) + 1;
    await (await SharedPreferences.getInstance()).setStringList(
        _tageKey, [for (final e in proTag.entries) '${e.key}:${e.value}']);
  }

  static int heute({DateTime? jetzt}) =>
      proTag[tagText(jetzt ?? DateTime.now())] ?? 0;

  static int get rundenGesamt => proTag.values.fold(0, (a, b) => a + b);
  static int get tageMitRunde => proTag.length;

  static int serie({DateTime? jetzt}) =>
      serieBerechnen(proTag.keys.toSet(), jetzt ?? DateTime.now());

  /// 0 to 1 for the ring on the start page.
  static double tagesFortschritt({DateTime? jetzt}) =>
      (heute(jetzt: jetzt) / tagesziel).clamp(0.0, 1.0);

  // --------------------------------------------------------------- puzzle

  /// Pieces of the puzzle of the city after [stempel] stamps (the next
  /// destination). The puzzle starts again with every new stamp.
  static Future<int> puzzleStand(int stempel) async =>
      ((await SharedPreferences.getInstance()).getInt('$_puzzleKey$stempel') ??
              0)
          .clamp(0, puzzleTeile);

  /// One piece more; returns the new number (stays at [puzzleTeile]).
  static Future<int> puzzleTeil(int stempel) async {
    final prefs = await SharedPreferences.getInstance();
    final neu = ((prefs.getInt('$_puzzleKey$stempel') ?? 0) + 1)
        .clamp(0, puzzleTeile);
    await prefs.setInt('$_puzzleKey$stempel', neu);
    return neu;
  }
}
