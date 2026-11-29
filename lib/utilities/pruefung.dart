import 'dart:math';

import 'package:heftpilot/daten/inhalt.dart';
import 'package:heftpilot/utilities/lernhilfe.dart';

/// Checked exercises for subject cards (not vocabulary): choose the right
/// answer out of three, or fill in the gaps of the answer. Unlike flashcards
/// the app checks the answer, so these rounds count for stamps.

/// Vocabulary lists are named "Englisch → Deutsch"; they are practised by
/// writing, the choice is only for subject cards.
bool istVokabelliste(String? titel) => istVokabelTitel(titel ?? '');

/// A choice: the options in the order shown and the right one.
class Auswahl {
  final List<String> optionen;
  final String richtig;
  const Auswahl(this.optionen, this.richtig);
}

/// "Ja" or "Nein" when the answer starts with it ("Nein, Höhenunterschiede
/// sind nicht mehr erkennbar."); then the choice is just yes or no.
String? jaNein(String antwort) {
  final n = normalisieren(antwort);
  if (RegExp(r'^ja\b').hasMatch(n)) return 'Ja';
  if (RegExp(r'^nein\b').hasMatch(n)) return 'Nein';
  return null;
}

/// The choice for [karte] with its answer [antwort]: the right answer and
/// two wrong ones – first those set by hand in the class repo (X: line),
/// then answers of other cards of the same list ([liste]: card and its
/// answer), preferring ones of similar length so the right one does not
/// stand out. Never an answer that would also be right (same text, or a
/// card with the same question). null when there are not enough.
Auswahl? auswahlFuer(Karte karte, String antwort, List<(Karte, String)> liste,
    {Random? zufall}) {
  final r = zufall ?? Random();
  final jn = jaNein(antwort);
  if (jn != null) return Auswahl(const ['Ja', 'Nein'], jn);

  final richtigN = normalisieren(antwort);
  final frageN = normalisieren(karte.frage);
  final gesehen = <String>{richtigN};
  final falsche = <String>[];
  for (final f in karte.falsch) {
    if (falsche.length < 2 && gesehen.add(normalisieren(f))) falsche.add(f);
  }

  if (falsche.length < 2) {
    final kandidaten = <String>[];
    for (final (w, a) in liste) {
      if (identical(w, karte) || w.mehrfach || a.trim().isEmpty || jaNein(a) != null) {
        continue;
      }
      if (normalisieren(w.frage) == frageN) continue; // also right
      if (gesehen.contains(normalisieren(a))) continue;
      gesehen.add(normalisieren(a));
      kandidaten.add(a);
    }
    // closest in length first; pick at random among the four closest
    kandidaten.sort((a, b) => (a.length - antwort.length)
        .abs()
        .compareTo((b.length - antwort.length).abs()));
    final nahe = kandidaten.take(4).toList()..shuffle(r);
    falsche.addAll(nahe.take(2 - falsche.length));
  }
  if (falsche.length < 2) return null;
  return Auswahl([antwort, ...falsche]..shuffle(r), antwort);
}

/// An answer with gaps: [teile] are the text pieces around the gaps
/// (always one more than [luecken]).
class LueckenText {
  final List<String> teile;
  final List<String> luecken;
  const LueckenText(this.teile, this.luecken);
}

/// Cuts the gap words (in order, first occurrence after the previous gap)
/// out of [antwort]. Words not found are left out; null if none is found.
LueckenText? lueckenFuer(String antwort, List<String> woerter) {
  final teile = <String>[];
  final luecken = <String>[];
  var rest = antwort;
  for (final w in woerter) {
    final i = rest.indexOf(w);
    if (w.isEmpty || i < 0) continue;
    teile.add(rest.substring(0, i));
    luecken.add(w);
    rest = rest.substring(i + w.length);
  }
  if (luecken.isEmpty) return null;
  teile.add(rest);
  return LueckenText(teile, luecken);
}

/// Checks one gap like writing does (tolerant with the learning aid).
bool lueckeRichtig(String eingabe, String luecke) =>
    pruefen(eingabe, [luecke]).richtig;

/// Spelled exactly (apart from case and punctuation); a gap accepted with
/// small slips still shows the right spelling.
bool lueckeGenau(String eingabe, String luecke) =>
    normalisieren(eingabe) == normalisieren(luecke);

/// Multiple choice (`R:` line): the right answers among some wrong ones; the
/// child ticks boxes.
class MehrfachAuswahl {
  /// All options in the order shown.
  final List<String> optionen;

  /// The right ones among [optionen].
  final Set<String> richtig;
  const MehrfachAuswahl(this.optionen, this.richtig);
}

/// The most wrong options the app picks itself next to the right ones.
const maxFalscheOptionen = 3;

/// The options of a multiple-choice card: all its right answers and all the
/// wrong ones set by hand (`X:`) if there are any, otherwise up to
/// [maxFalscheOptionen] answers of other cards of the list ([andere]: card
/// and its answer), closest in length first. Never an answer that would
/// also be right or belongs to a card with the same question. null for
/// other cards, or when there is no wrong option (then ticking everything
/// would be the answer).
MehrfachAuswahl? mehrfachFuer(Karte karte, List<(Karte, String)> andere,
    {Random? zufall}) {
  if (!karte.mehrfach) return null;
  final r = zufall ?? Random();
  final richtig = <String>[];
  final gesehen = <String>{};
  for (final a in karte.richtig) {
    if (a.trim().isNotEmpty && gesehen.add(normalisieren(a))) richtig.add(a);
  }
  if (richtig.length < 2) return null;

  final falsche = <String>[];
  for (final f in karte.falsch) {
    // set by hand: all of them, the author decided
    if (f.trim().isNotEmpty && gesehen.add(normalisieren(f))) {
      falsche.add(f);
    }
  }
  if (falsche.isEmpty) {
    final frageN = normalisieren(karte.frage);
    final laenge = richtig.fold<int>(0, (m, a) => m + a.length) ~/ richtig.length;
    final kandidaten = <String>[];
    for (final (w, a) in andere) {
      if (identical(w, karte) || w.mehrfach || a.trim().isEmpty) continue;
      if (normalisieren(w.frage) == frageN) continue;
      if (!gesehen.add(normalisieren(a))) continue;
      kandidaten.add(a);
    }
    kandidaten.sort((a, b) =>
        (a.length - laenge).abs().compareTo((b.length - laenge).abs()));
    final nahe = kandidaten.take(maxFalscheOptionen + 2).toList()..shuffle(r);
    falsche.addAll(nahe.take(maxFalscheOptionen));
  }
  if (falsche.isEmpty) return null;
  return MehrfachAuswahl(
      [...richtig, ...falsche]..shuffle(r), richtig.toSet());
}

/// How a multiple-choice answer turned out: right only if all right options
/// and no wrong one are ticked.
class MehrfachErgebnis {
  final bool richtig;

  /// Right options that were not ticked.
  final List<String> fehlend;

  /// Wrong options that were ticked.
  final List<String> zuViel;
  const MehrfachErgebnis(this.richtig, this.fehlend, this.zuViel);
}

MehrfachErgebnis mehrfachPruefen(MehrfachAuswahl a, Set<String> gewaehlt) {
  final fehlend = [
    for (final o in a.optionen)
      if (a.richtig.contains(o) && !gewaehlt.contains(o)) o
  ];
  final zuViel = [
    for (final o in a.optionen)
      if (!a.richtig.contains(o) && gewaehlt.contains(o)) o
  ];
  return MehrfachErgebnis(fehlend.isEmpty && zuViel.isEmpty, fehlend, zuViel);
}
