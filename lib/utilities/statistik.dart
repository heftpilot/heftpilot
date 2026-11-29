import 'package:heftpilot/daten/gliederung.dart';
import 'package:heftpilot/daten/inhalt.dart';
import 'package:heftpilot/daten/zaehler.dart';
import 'package:heftpilot/utilities/runden.dart';

/// Statistics and suggestions as pure functions: they get the cards with
/// their state and the counts and work out what the child and the parents
/// see. Nothing here reads the database or the clock.

/// How far a card is: never practised, practised (box 1), known once
/// (box 2, "gekonnt"), sure (box 3 and up, "sicher").
enum Stufe { nie, geuebt, gekonnt, sicher }

/// A card with its box, whether it is due and its counts.
class KarteStand {
  final Karte karte;
  final int fach;
  final bool faellig;
  final KartenZaehler zaehler;
  const KarteStand(this.karte, this.fach, this.faellig,
      [this.zaehler = KartenZaehler.keiner]);

  Stufe get stufe => fach >= sicherAb
      ? Stufe.sicher
      : fach == 2
          ? Stufe.gekonnt
          : fach == 1
              ? Stufe.geuebt
              : Stufe.nie;

  bool get sicher => stufe == Stufe.sicher;
  bool get schwierig => istSchwierig(zaehler, fach);
}

/// A box from which on a card counts as "sicher" (as in the Wortkasten).
const sicherAb = 3;

/// Difficult: wrong at least three times, no more right than wrong
/// (right = answers − wrong), and not yet sure. A card that becomes sure
/// drops out.
bool istSchwierig(KartenZaehler z, int fach) =>
    fach < sicherAb && z.falsch >= 3 && z.richtig <= z.falsch;

/// Numbers of a group of cards.
class Bilanz {
  final int gesamt, sicher, gekonnt, geuebt, nie, faellig, schwierig;
  const Bilanz(this.gesamt, this.sicher, this.gekonnt, this.geuebt, this.nie,
      this.faellig, this.schwierig);

  static const leer = Bilanz(0, 0, 0, 0, 0, 0, 0);

  /// Share of sure cards, 0 to 1.
  double get anteilSicher => gesamt == 0 ? 0 : sicher / gesamt;

  Bilanz operator +(Bilanz o) => Bilanz(
      gesamt + o.gesamt,
      sicher + o.sicher,
      gekonnt + o.gekonnt,
      geuebt + o.geuebt,
      nie + o.nie,
      faellig + o.faellig,
      schwierig + o.schwierig);
}

Bilanz bilanzVon(Iterable<KarteStand> karten) {
  var gesamt = 0, sicher = 0, gekonnt = 0, geuebt = 0, nie = 0;
  var faellig = 0, schwierig = 0;
  for (final k in karten) {
    gesamt++;
    switch (k.stufe) {
      case Stufe.sicher:
        sicher++;
      case Stufe.gekonnt:
        gekonnt++;
      case Stufe.geuebt:
        geuebt++;
      case Stufe.nie:
        nie++;
    }
    if (k.faellig) faellig++;
    if (k.schwierig) schwierig++;
  }
  return Bilanz(gesamt, sicher, gekonnt, geuebt, nie, faellig, schwierig);
}

/// A list with its cards and the subject it belongs to.
class ListeStand {
  final Liste liste;
  final String fach;
  final List<KarteStand> karten;
  const ListeStand(this.liste, this.fach, this.karten);

  Bilanz get bilanz => bilanzVon(karten);
}

class ThemaAuswertung {
  final ThemaKnoten knoten;
  final List<ListeStand> listen;
  ThemaAuswertung(this.knoten, this.listen);
  Bilanz get bilanz => listen.fold(Bilanz.leer, (a, l) => a + l.bilanz);
}

class HeftAuswertung {
  final HeftKnoten knoten;
  final List<ThemaAuswertung> themen;
  HeftAuswertung(this.knoten, this.themen);
  Bilanz get bilanz => themen.fold(Bilanz.leer, (a, t) => a + t.bilanz);
}

class FachAuswertung {
  final FachKnoten knoten;
  final List<HeftAuswertung> hefte;
  FachAuswertung(this.knoten, this.hefte);
  Bilanz get bilanz => hefte.fold(Bilanz.leer, (a, h) => a + h.bilanz);

  Iterable<KarteStand> get karten => hefte
      .expand((h) => h.themen)
      .expand((t) => t.listen)
      .expand((l) => l.karten);

  /// The most difficult cards: most wrong first, then the most recent
  /// practice.
  List<KarteStand> schwierigste(int hoechstens) =>
      schwierigsteKarten(karten, hoechstens);
}

/// Difficult cards, most wrong first; with equal numbers the one practised
/// last first.
List<KarteStand> schwierigsteKarten(Iterable<KarteStand> karten, int hoechstens) {
  final liste = karten.where((k) => k.schwierig).toList()
    ..sort((a, b) {
      final c = b.zaehler.falsch.compareTo(a.zaehler.falsch);
      return c != 0
          ? c
          : (b.zaehler.letzter ?? '').compareTo(a.zaehler.letzter ?? '');
    });
  return liste.take(hoechstens).toList();
}

/// The outline of the cards: subject → exercise book → topic → list, as
/// the start page shows it, with the numbers of every level. [stand] is the
/// state of the cards by list number.
List<FachAuswertung> auswerten(List<FachKnoten> baum, Map<int, List<KarteStand>> stand) {
  return [
    for (final f in baum)
      FachAuswertung(f, [
        for (final h in f.hefte)
          HeftAuswertung(h, [
            for (final t in h.themen)
              ThemaAuswertung(t, [
                for (final l in t.listen)
                  ListeStand(l, f.titel, stand[l.nr] ?? const []),
              ]),
          ]),
      ]),
  ];
}

// ------------------------------------------------------------------ weeks

/// What was practised in one week (Monday to Sunday).
class Woche {
  final DateTime montag;

  /// Days with practice, seconds with an exercise open, rounds done.
  final int tage, sekunden, runden;
  const Woche(this.montag, this.tage, this.sekunden, this.runden);

  int get minuten => (sekunden + 59) ~/ 60;
}

DateTime _montag(DateTime d) => tagVor(d, d.weekday - 1);

/// This week and the [anzahl] − 1 weeks before it, the current one first.
/// [tage] are the practice days with time, [runden] the rounds per day
/// (ISO date → number).
List<Woche> wochen(List<TagesZeit> tage, Map<String, int> runden, DateTime heute,
    {int anzahl = 5}) {
  final dieseWoche = _montag(heute);
  final ergebnis = <Woche>[];
  for (var i = 0; i < anzahl; i++) {
    final von = tagVor(dieseWoche, 7 * i);
    final tageText = {
      for (var d = 0; d < 7; d++)
        tagText(DateTime(von.year, von.month, von.day + d))
    };
    final geuebt = <String>{};
    var sekunden = 0, rundenZahl = 0;
    for (final t in tage) {
      if (!tageText.contains(t.tag)) continue;
      sekunden += t.sekunden;
      if (t.sekunden > 0 || t.antworten > 0) geuebt.add(t.tag);
    }
    for (final e in runden.entries) {
      if (!tageText.contains(e.key)) continue;
      rundenZahl += e.value;
      if (e.value > 0) geuebt.add(e.key);
    }
    ergebnis.add(Woche(von, geuebt.length, sekunden, rundenZahl));
  }
  return ergebnis;
}

// --------------------------------------------------------------- occasions

/// How a pinned occasion stands: its cards, the share that is sure and the
/// days left.
class AnlassStand {
  final Hervorhebung anlass;
  final List<ListeStand> listen;
  final List<KarteStand> karten;
  final int tageBis;
  const AnlassStand(this.anlass, this.listen, this.karten, this.tageBis);

  Bilanz get bilanz => bilanzVon(karten);
  List<KarteStand> get unsicher => [for (final k in karten) if (!k.sicher) k];

  /// The list with the most cards that are not sure yet.
  ListeStand? get meisteUnsichere {
    ListeStand? beste;
    var anzahl = 0;
    for (final l in listen) {
      final n = l.karten.where((k) => !k.sicher).length;
      if (n > anzahl) {
        anzahl = n;
        beste = l;
      }
    }
    return beste;
  }
}

/// The cards of an occasion: all cards of the lists of its topics, and of
/// the lists named by single entries only the cards of those entries.
AnlassStand anlassStand(Hervorhebung h, List<ListeStand> alle, DateTime heute) {
  final listen = <ListeStand>[];
  final karten = <KarteStand>[];
  for (final l in alle) {
    final nachThema = l.liste.thema != null && h.themen.contains(l.liste.thema);
    final nachDokument = l.liste.dokumente.any(h.dokumente.contains);
    if (!nachThema && !nachDokument) continue;
    listen.add(l);
    karten.addAll(nachThema
        ? l.karten
        : [for (final k in l.karten) if (h.dokumente.contains(k.karte.dokument)) k]);
  }
  final ende = DateTime.tryParse(h.bis);
  final tage = ende == null
      ? 0
      : tageZwischen(heute, ende);
  return AnlassStand(h, listen, karten, tage);
}

// ------------------------------------------------------------ suggestions

enum VorschlagArt { anlass, faellig, schwierig, neu }

/// A line of "Heute dran": what to say and what to open.
class Vorschlag {
  final VorschlagArt art;
  final String text;

  /// The list to open (anlass, faellig, neu).
  final ListeStand? liste;

  /// The cards for a round (anlass: the ones not sure yet; schwierig: the
  /// difficult ones of the subject).
  final List<KarteStand> karten;
  const Vorschlag(this.art, this.text, {this.liste, this.karten = const []});
}

/// Days left in words.
String tageBisText(int tage) => tage <= 0
    ? 'heute'
    : tage == 1
        ? 'morgen'
        : 'in $tage Tagen';

/// At most three lines, at most one per kind, in this order: (1) an
/// occasion that runs and is at most 14 days away, (2) the list with the
/// most due cards, (3) the subject with the most difficult cards, (4) a
/// list never practised. [neu] are the keys of lists marked "Neu".
List<Vorschlag> vorschlaegeVon({
  required List<AnlassStand> anlaesse,
  required List<ListeStand> listen,
  Set<String> neu = const {},
  int hoechstens = 3,
}) {
  final ergebnis = <Vorschlag>[];

  final nah = [
    for (final a in anlaesse)
      if (a.tageBis >= 0 && a.tageBis <= 14 && a.unsicher.isNotEmpty) a
  ]..sort((a, b) => a.tageBis.compareTo(b.tageBis));
  if (nah.isNotEmpty) {
    final a = nah.first;
    final prozent = (a.bilanz.anteilSicher * 100).round();
    ergebnis.add(Vorschlag(
      VorschlagArt.anlass,
      '${a.anlass.anlass} ${tageBisText(a.tageBis)} – $prozent % sicher',
      liste: a.meisteUnsichere,
      karten: a.unsicher,
    ));
  }

  ListeStand? meistFaellig;
  var faellig = 0;
  for (final l in listen) {
    final n = l.bilanz.faellig;
    if (n > faellig) {
      faellig = n;
      meistFaellig = l;
    }
  }
  if (meistFaellig != null) {
    ergebnis.add(Vorschlag(
      VorschlagArt.faellig,
      '$faellig ${faellig == 1 ? 'fällige Karte' : 'fällige Karten'} in '
      '${meistFaellig.liste.anzeigeTitel}',
      liste: meistFaellig,
    ));
  }

  // per package (two packages with the same title are two subjects), the
  // name shown is the subject's
  final jeFach = <String, List<KarteStand>>{};
  final fachName = <String, String>{};
  for (final l in listen) {
    final schluessel = l.liste.paket ?? 'eigene:${l.fach}';
    fachName[schluessel] = l.fach;
    jeFach
        .putIfAbsent(schluessel, () => [])
        .addAll(l.karten.where((k) => k.schwierig));
  }
  String? schwerstes;
  var schwer = 0;
  jeFach.forEach((schluessel, karten) {
    if (karten.length > schwer) {
      schwer = karten.length;
      schwerstes = schluessel;
    }
  });
  if (schwerstes != null) {
    ergebnis.add(Vorschlag(
      VorschlagArt.schwierig,
      '$schwer ${schwer == 1 ? 'schwierige Karte' : 'schwierige Karten'} in '
      '${fachName[schwerstes]}',
      karten: schwierigsteKarten(jeFach[schwerstes]!, schwer),
    ));
  }

  final nieGeuebt = [
    for (final l in listen)
      if (l.karten.isNotEmpty && l.bilanz.nie == l.karten.length) l
  ];
  if (nieGeuebt.isNotEmpty) {
    // lists marked "Neu" first, otherwise the one with the latest date
    nieGeuebt.sort((a, b) {
      final na = neu.contains(a.liste.schluessel), nb = neu.contains(b.liste.schluessel);
      if (na != nb) return na ? -1 : 1;
      return (b.liste.datum ?? '').compareTo(a.liste.datum ?? '');
    });
    final l = nieGeuebt.first;
    ergebnis.add(Vorschlag(VorschlagArt.neu, 'Neu: ${l.liste.anzeigeTitel}', liste: l));
  }

  return ergebnis.take(hoechstens).toList();
}
