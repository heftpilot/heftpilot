import 'dart:math';

import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/daten/inhalt.dart';
import 'package:heftpilot/utilities/lernhilfe.dart';
import 'package:heftpilot/utilities/runden.dart';

/// Leitner box per card: right moves a card one box up, wrong one box down
/// (with the learning aid) or back to box 1. Higher boxes come back later.
///
/// Cards are keyed by their stable keys (class, document, key, direction),
/// not by database number, list title or question text, so the progress
/// survives loading a package again and renaming a list. Kept in the local
/// database; [laden] reads it into memory at start.
class Wortkasten {
  /// Cards per round: 6 is about two minutes, 12 about five. The parents
  /// choose ([Runden.rundeSetzen]); this is the value before the settings
  /// are read.
  static int rundenGroesse = 12;
  static const sicherAb = 3;

  /// Days until a card in box n is due again (box 1: same day).
  static const abstandTage = {1: 0, 2: 1, 3: 3, 4: 7, 5: 21};

  static Map<String, (int, DateTime?)> _daten = {};

  static Future<void> laden() async {
    _daten = await Ablage.lernstaende();
  }

  /// Box 0 = never practised.
  static int fach(Karte k) => _daten[k.lernSchluessel]?.$1 ?? 0;

  static DateTime? _zuletzt(Karte k) => _daten[k.lernSchluessel]?.$2;

  /// Never practised: no progress at all (a card answered wrong is in box 0
  /// too, but it was seen).
  static bool neu(Karte k) => !_daten.containsKey(k.lernSchluessel);

  /// Cards with a video that were never practised come first, in the order
  /// of the list: the explanation is seen before the cards it explains,
  /// not somewhere in the middle of the round. Once practised they are
  /// mixed like the others.
  static List<Karte> videoZuerst(List<Karte> runde) {
    final vorn = [for (final k in runde) if (neu(k) && k.videos.isNotEmpty) k]
      ..sort((a, b) => a.nr.compareTo(b.nr));
    if (vorn.isEmpty) return runde;
    return [...vorn, for (final k in runde) if (!vorn.contains(k)) k];
  }

  static bool faellig(Karte k, {DateTime? jetzt}) {
    final f = fach(k);
    if (f == 0) return false; // new, handled separately
    final z = _zuletzt(k);
    if (z == null) return true;
    final heute = jetzt ?? DateTime.now();
    final tage = tageZwischen(z, heute);
    return tage >= (abstandTage[f] ?? 0);
  }

  static bool sicher(Karte k) => fach(k) >= sicherAb;

  static int sicherAnzahl(List<Karte> karten) => karten.where(sicher).length;

  /// Cards still to make "sicher" for a stamp ([schwelle] of all cards
  /// sicher); 0 when reached.
  static int stempelFehlt(List<Karte> karten, double schwelle) =>
      max(0, (schwelle * karten.length).ceil() - sicherAnzahl(karten));

  /// Way to the stamp, 0..1.
  static double stempelFortschritt(List<Karte> karten, double schwelle) =>
      karten.isEmpty
          ? 0
          : min(1, sicherAnzahl(karten) / (schwelle * karten.length).ceil());

  /// Known once (box 2) but not yet sicher: right again on a later day and
  /// they are.
  static int bisMorgen(List<Karte> karten) =>
      karten.where((k) => fach(k) == 2).length;

  /// Known at least once (box 2+); "sicher" needs a second day.
  static int gekonntAnzahl(List<Karte> karten) =>
      karten.where((k) => fach(k) >= 2).length;

  /// Highest box a flashcard answer can reach: flashcards are judged by
  /// the child, so they count as "gekonnt", but "sicher" needs a checked
  /// exercise (writing, choice, gap).
  static const bisFachKarteikarten = 2;

  /// Records the first answer to a card in a round. [bisFach] caps a right
  /// answer (it never lowers a box that is already higher). [sanft]: a wrong
  /// answer lowers the card by one box at most, also without the learning
  /// aid (flashcards: the child judges itself).
  static Future<void> antwort(Karte k, bool richtig,
      {DateTime? jetzt, int bisFach = 5, bool sanft = false}) async {
    // a card with a deliberately wrong answer never changes anything
    if (k.kiAktiv) return;
    final alt = fach(k);
    // right: one box up – a new card known at once goes straight to box 2
    // (back tomorrow), otherwise it would sit in box 1 with the wrong ones
    final neu = richtig
        ? max(alt, min(bisFach, min(5, max(alt, 1) + 1)))
        : (Lernhilfe.aktiv || sanft ? max(1, alt - 1) : 1);
    final zeit = jetzt ?? DateTime.now();
    _daten[k.lernSchluessel] = (neu, zeit);
    await Ablage.lernstandSetzen(k, neu, zeit);
    if (alt < sicherAb && neu >= sicherAb) {
      await Ablage.sicherErreicht(k, tagText(zeit)); // rewards "Karten"
    }
    await Ablage.zaehlen(k, richtig, tagText(zeit)); // statistics
  }

  /// A repeat round (no list, no stamp) changes no box, but the answer
  /// counts in the statistics: a difficult card that is now practised right
  /// gets more right answers and drops out of "schwierig".
  static Future<void> nurZaehlen(Karte k, bool richtig, {DateTime? jetzt}) async {
    if (k.kiAktiv) return;
    await Ablage.zaehlen(k, richtig, tagText(jetzt ?? DateTime.now()));
  }

  /// Known and right today (box 2 or higher, last answered today): it is
  /// not due before tomorrow, so it only fills a round when nothing else is
  /// left.
  static bool heuteRichtig(Karte k, DateTime heute) {
    final z = _zuletzt(k);
    return z != null && fach(k) >= 2 && tageZwischen(z, heute) == 0;
  }

  /// Up to [rundenGroesse] cards: due ones first (lowest box first; a card
  /// answered wrong is in box 1 and due the same day), the free places with
  /// new ones, then known cards that are not due, those not seen the longest
  /// first and those right today last. So in a long list every card comes
  /// up, and a round is not filled with words that were right minutes ago.
  static List<Karte> runde(List<Karte> karten,
      {Random? zufall, DateTime? jetzt}) {
    final r = zufall ?? Random();
    if (karten.length <= rundenGroesse) return [...karten]..shuffle(r);
    final heute = jetzt ?? DateTime.now();

    final faellige = karten.where((k) => faellig(k, jetzt: heute)).toList()
      ..shuffle(r)
      ..sort((a, b) => fach(a).compareTo(fach(b)));
    final neue = karten.where((k) => fach(k) == 0).toList()..shuffle(r);
    final rest = karten
        .where((k) => fach(k) > 0 && !faellige.contains(k))
        .toList()
      ..sort((a, b) {
        final heuteA = heuteRichtig(a, heute) ? 1 : 0;
        final heuteB = heuteRichtig(b, heute) ? 1 : 0;
        if (heuteA != heuteB) return heuteA.compareTo(heuteB);
        return (_zuletzt(a) ?? DateTime(2000))
            .compareTo(_zuletzt(b) ?? DateTime(2000));
      });

    final auswahl = <Karte>[];
    void nimm(Iterable<Karte> quelle, int bis) {
      for (final k in quelle) {
        if (auswahl.length >= bis) break;
        if (!auswahl.contains(k)) auswahl.add(k);
      }
    }

    nimm(faellige, rundenGroesse);
    nimm(neue, rundenGroesse);
    nimm(rest, rundenGroesse);
    return auswahl..shuffle(r);
  }
}
