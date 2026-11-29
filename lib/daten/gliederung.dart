import 'package:heftpilot/daten/inhalt.dart';
import 'package:heftpilot/utilities/runden.dart';

/// The outline of the start page: subject → exercise book → topic → lists,
/// as the server's catalogue describes it, plus the highlights moderators
/// pin to the top ("Schulaufgabe Englisch – 22.10.").

/// An exercise book of a subject (catalogue order).
class Heft {
  final String paket;
  final int nummer;
  final String name;

  /// `seite` (vocabulary book) or `datum` (exercise book).
  final String ordnung;
  const Heft(this.paket, this.nummer, this.name, this.ordnung);

  String get anzeige => name.isEmpty ? 'Heft $nummer' : name;
}

/// A topic inside an exercise book ("1 Unit 1").
class Thema {
  final String paket;
  final String id;
  final int heft;
  final String nummer;
  final String name;
  final String anzeige;
  const Thema(
      this.paket, this.id, this.heft, this.nummer, this.name, this.anzeige);

  String get text => anzeige.isNotEmpty ? anzeige : name;
}

/// What a moderator pinned: a reason with an end date and the topics and
/// single entries concerned.
class Hervorhebung {
  final String id;
  final String anlass;

  /// Last day (ISO, e.g. 2026-10-22); the highlight disappears afterwards.
  final String bis;
  final List<String> themen;
  final List<String> dokumente;

  /// Of a weekly plan: lessons per week by subject (package name), from the
  /// timetable of the class; the plan weighs the subjects by it.
  final Map<String, int> gewichte;
  const Hervorhebung(
      this.id, this.anlass, this.bis, this.themen, this.dokumente,
      [this.gewichte = const {}]);

  /// The end lies within [tage] days (today included, not yet past).
  bool naheAm(DateTime heute, {int tage = 7}) {
    final ende = DateTime.tryParse(bis);
    if (ende == null) return false;
    final n = tageZwischen(heute, ende);
    return n >= 0 && n <= tage;
  }

  /// A weekly plan (the server marks its id with "p-"): lists in a fixed
  /// order to go through, not an occasion.
  bool get plan => id.startsWith('p-');

  /// How many days after its end a plan still leads "Los geht's" when no
  /// newer plan runs, so that what was not done in the week is not lost.
  static const planNachfrist = 7;

  /// A plan past its end, within the days of grace.
  bool nachfristAm(DateTime heute) {
    final ende = DateTime.tryParse(bis);
    if (!plan || ende == null || aktivAm(heute)) return false;
    return _tag(ende.add(const Duration(days: planNachfrist)))
            .compareTo(_tag(heute)) >=
        0;
  }

  /// Whether [l] is one of the lists the highlight points at.
  bool betrifft(Liste l) =>
      (l.thema != null && themen.contains(l.thema)) ||
      l.dokumente.any(dokumente.contains);

  /// The lists in the order of the highlight (topics first, then entries),
  /// each once.
  List<Liste> geordnet(List<Liste> alle) {
    final nrn = <int>{};
    final r = <Liste>[];
    for (final t in themen) {
      for (final l in alle) {
        if (l.thema == t && nrn.add(l.nr)) r.add(l);
      }
    }
    for (final d in dokumente) {
      for (final l in alle) {
        if (l.dokumente.contains(d) && nrn.add(l.nr)) r.add(l);
      }
    }
    return r;
  }

  /// Still shown on [heute] (the end day included).
  bool aktivAm(DateTime heute) => bis.compareTo(_tag(heute)) >= 0;

  /// "heute", "morgen", "noch 5 Tage".
  String restText(DateTime heute) {
    final ende = DateTime.tryParse(bis);
    if (ende == null) return '';
    final tage = tageZwischen(heute, ende);
    if (tage <= 0) return 'heute';
    if (tage == 1) return 'morgen';
    return 'noch $tage Tage';
  }

  /// The lists the highlight points at, in the order given.
  List<Liste> listen(List<Liste> alle) => [
        for (final l in alle)
          if ((l.thema != null && themen.contains(l.thema)) ||
              l.dokumente.any(dokumente.contains))
            l
      ];
}

String _tag(DateTime d) => '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// How long a list counts as "Neu" at most.
const neuDauer = Duration(days: 14);

bool neuAktiv(String seit, DateTime jetzt) {
  final t = DateTime.tryParse(seit);
  return t != null && jetzt.difference(t) < neuDauer;
}

class ThemaKnoten {
  /// Null: lists without a topic.
  final Thema? thema;
  final List<Liste> listen;
  ThemaKnoten(this.thema, this.listen);

  String get name => thema?.text ?? 'Ohne Thema';
  String get id => thema?.id ?? '';
}

class HeftKnoten {
  /// Null: lists without an exercise book.
  final Heft? heft;
  final List<ThemaKnoten> themen;
  HeftKnoten(this.heft, this.themen);

  String get name => heft?.anzeige ?? 'Ohne Heft';
  int get nummer => heft?.nummer ?? 0;
  Iterable<Liste> get alleListen => themen.expand((t) => t.listen);

  /// One topic only (or only lists without a topic): show its lists
  /// directly.
  bool get themenEbeneWeg => themen.length <= 1;
}

class FachKnoten {
  /// Server package; empty for lists loaded by hand.
  final String paket;
  final String titel;
  final List<HeftKnoten> hefte;

  /// Exercise books hidden in this app.
  final int ausgeblendet;
  FachKnoten(this.paket, this.titel, this.hefte, this.ausgeblendet);

  Iterable<Liste> get alleListen => hefte.expand((h) => h.alleListen);

  /// One exercise book only: show its topics directly.
  bool get heftEbeneWeg => hefte.length <= 1;
}

/// How a subject is named in the app: "Mathe" is "Mathematik" (the server
/// keeps its word, see [titelAnzeige]).
String fachAnzeigeName(String titel) => titelAnzeige(titel.trim());

/// Subject name for lists of a package that has none stored: the package
/// id with a capital.
String fachNameAusId(String paket) => paket.isEmpty
    ? 'Eigene Listen'
    : paket[0].toUpperCase() + paket.substring(1);

/// Key of an exercise book in the hidden set.
String heftSchluessel(String paket, int nummer) => '$paket|$nummer';

/// Builds the outline.
/// - [fachTitel]: package id → subject name, in catalogue order;
/// - [hefte], [themen]: all of them, in catalogue order;
/// - [ausgeblendet]: [heftSchluessel] of hidden exercise books.
/// Lists are ordered by `reihenfolge` (lists without one come last, then
/// the order of [listen]). Lists without a place come under "Ohne Heft" /
/// "Ohne Thema".
List<FachKnoten> gliederungBauen({
  required List<Liste> listen,
  required Map<String, String> fachTitel,
  required List<Heft> hefte,
  required List<Thema> themen,
  Set<String> ausgeblendet = const {},
}) {
  final nummeriert = [for (var i = 0; i < listen.length; i++) (i, listen[i])];
  nummeriert.sort((a, b) {
    final ra = a.$2.reihenfolge, rb = b.$2.reihenfolge;
    if (ra != rb) {
      if (ra == null) return 1;
      if (rb == null) return -1;
      return ra.compareTo(rb);
    }
    return a.$1.compareTo(b.$1);
  });

  // packages in catalogue order, then others; lists loaded by hand last
  final reihe = <String>{
    ...fachTitel.keys,
    for (final l in listen) l.paket ?? '',
  }.toList()
    ..sort((a, b) => (a.isEmpty ? 1 : 0).compareTo(b.isEmpty ? 1 : 0));

  final faecher = <FachKnoten>[];
  for (final paket in reihe) {
    final meine = [
      for (final (_, l) in nummeriert)
        if ((l.paket ?? '') == paket) l
    ];
    if (meine.isEmpty) continue;
    final meineHefte = hefte.where((h) => h.paket == paket).toList();
    final meineThemen = themen.where((t) => t.paket == paket).toList();

    // exercise books in catalogue order, then unknown ones, then none
    final nummern = <int?>[
      for (final h in meineHefte) h.nummer,
      ...{for (final l in meine) l.heft}
          .where((n) => n != null && !meineHefte.any((h) => h.nummer == n)),
      if (meine.any((l) => l.heft == null)) null,
    ];
    final heftKnoten = <HeftKnoten>[];
    var versteckt = 0;
    for (final nr in nummern) {
      final imHeft = [for (final l in meine) if (l.heft == nr) l];
      if (imHeft.isEmpty) continue;
      if (nr != null && ausgeblendet.contains(heftSchluessel(paket, nr))) {
        versteckt++;
        continue;
      }
      final heft = nr == null
          ? null
          : meineHefte.where((h) => h.nummer == nr).firstOrNull ??
              Heft(paket, nr, '', 'datum');
      final ids = <String?>[
        for (final t in meineThemen)
          if (t.heft == nr) t.id,
        ...{for (final l in imHeft) l.thema}
            .where((id) => id != null && !meineThemen.any((t) => t.id == id)),
        if (imHeft.any((l) => l.thema == null)) null,
      ];
      final themaKnoten = <ThemaKnoten>[];
      for (final id in ids) {
        final imThema = [for (final l in imHeft) if (l.thema == id) l];
        if (imThema.isEmpty) continue;
        final thema = id == null
            ? null
            : meineThemen.where((t) => t.id == id).firstOrNull ??
                Thema(paket, id, nr ?? 0, '', 'Thema', 'Thema');
        themaKnoten.add(ThemaKnoten(thema, imThema));
      }
      heftKnoten.add(HeftKnoten(heft, themaKnoten));
    }
    faecher.add(FachKnoten(
        paket,
        fachAnzeigeName(fachTitel[paket] ?? fachNameAusId(paket)),
        heftKnoten,
        versteckt));
  }
  return faecher;
}

/// What a package says about its outline: the subject name and its exercise
/// books and topics (catalogue order).
class PaketGliederung {
  final String titel;
  final List<Heft> hefte;
  final List<Thema> themen;
  const PaketGliederung(this.titel, this.hefte, this.themen);
}

// ---------------------------------------------------------------- opened rows

/// Ids of the rows that can be folded, kept in the preferences.
String fachId(FachKnoten f) => 'f:${f.paket}';
String heftId(FachKnoten f, HeftKnoten h) => 'h:${f.paket}:${h.nummer}';
String themaId(FachKnoten f, HeftKnoten h, ThemaKnoten t) =>
    't:${f.paket}:${h.nummer}:${t.id}';

/// The rows to open to see [liste]: its subject, exercise book and topic.
Set<String> wegZu(List<FachKnoten> faecher, Liste liste) {
  for (final f in faecher) {
    for (final h in f.hefte) {
      for (final t in h.themen) {
        if (t.listen.any((l) => l.nr == liste.nr)) {
          return {fachId(f), heftId(f, h), themaId(f, h, t)};
        }
      }
    }
  }
  return {};
}

/// The newest list: latest date in the exercise book, otherwise the last
/// one loaded. null without lists.
Liste? neuesteListe(List<Liste> listen) {
  Liste? beste;
  for (final l in listen) {
    if (beste == null) {
      beste = l;
      continue;
    }
    final a = l.datum, b = beste.datum;
    if (a != null && (b == null || a.compareTo(b) >= 0)) {
      beste = l;
    } else if (a == null && b == null) {
      beste = l;
    }
  }
  return beste;
}
