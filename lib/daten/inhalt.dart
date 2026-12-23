import 'package:heftpilot/daten/schluessel.dart';
import 'package:heftpilot/utilities/medien.dart';

/// What the app practises: lists of cards, each card with its answers, and
/// parts of a list (usually one page of the exercise book).

class Liste {
  /// Packages of a draft tried out by a moderator start with this; such
  /// lists are kept apart from the lists of the class (see
  /// `Ablage.probeListen`).
  static const probePraefix = 'probe-';

  /// A draft being tried out, not yet approved.
  bool get istProbe => paket?.startsWith(probePraefix) ?? false;

  /// Number in the local database; changes when the list is loaded again.
  final int nr;

  /// Stable key ([listenSchluessel]); stays when the list is loaded again.
  final String schluessel;

  final String titel;
  final String beschreibung;

  /// Server package the list came with; null for lists loaded by hand.
  final String? paket;

  /// Class folder on the content server; empty for lists loaded by hand.
  final String klasse;

  /// Most recent date in the exercise book (ISO, e.g. 2026-10-02), for the
  /// order on the start page; null when the file has none.
  final String? datum;

  /// Worksheets as stored (JSON); see [arbeitsblaetter].
  final String? arbeitsblaetterJson;

  /// Kind from the server: [ListenArt.eintrag] or [ListenArt.vokabeln]; null
  /// for lists without it (older packages, import by hand).
  final ListenArt? art;

  /// Place in the outline (exercise book number, topic id, order in the
  /// topic, page); all null for lists without a place.
  final int? heft;
  final String? thema;
  final int? reihenfolge;
  final int? heftseite;

  /// Documents (exercise-book pages, entries) of the cards, for the
  /// highlights that point at single entries.
  final List<String> dokumente;

  /// `meldeknopf: aus` in the entry: no "Hier stimmt was nicht" in this list,
  /// whatever the parents' switch says.
  final bool meldeknopf;

  /// The list may carry cards with a deliberately wrong answer ([KiFehler]).
  final bool versteckteFehler;

  const Liste({
    this.meldeknopf = true,
    this.versteckteFehler = false,
    required this.nr,
    required this.schluessel,
    required this.titel,
    this.beschreibung = '',
    this.paket,
    this.klasse = '',
    this.datum,
    this.arbeitsblaetterJson,
    this.art,
    this.heft,
    this.thema,
    this.reihenfolge,
    this.heftseite,
    this.dokumente = const [],
  });

  /// A vocabulary list: by the server's kind, else by the arrow in the title.
  bool get istVokabeln =>
      art != null ? art == ListenArt.vokabeln : istVokabelTitel(titel);

  /// The title as shown in the app.
  String get anzeigeTitel => titelAnzeige(titel);

  List<Medium> get arbeitsblaetter =>
      Medien.arbeitsblaetter(arbeitsblaetterJson);
}

/// Kind of a list as the server names it.
enum ListenArt {
  eintrag,
  vokabeln;

  static ListenArt? ausText(Object? t) => switch (t) {
        'eintrag' => ListenArt.eintrag,
        'vokabeln' => ListenArt.vokabeln,
        _ => null,
      };
}

/// A card the app can show with a deliberately wrong answer ("the AI made a
/// mistake"; the child learns to compare with the exercise book). The card
/// itself carries the correct answer; [falsch] is what is shown instead
/// while the parents' switch "Versteckte KI-Fehler" is on. While it is
/// shown ([Karte.kiAktiv]) the card never changes learning progress,
/// statistics or rewards.
class KiFehler {
  /// The wrong answer to show.
  final String falsch;
  final String warum;
  final String heftstelle;

  /// The correct answer; only set on a card that is shown wrong.
  final String richtig;
  const KiFehler(
      {required this.falsch,
      this.warum = '',
      this.heftstelle = '',
      this.richtig = ''});

  /// "Richtig ist: …", the reason and the place in the book.
  String get aufloesung {
    final b = StringBuffer('Richtig ist: $richtig');
    if (warum.trim().isNotEmpty) b.write('\n${warum.trim()}');
    if (heftstelle.trim().isNotEmpty) b.write('\n(${heftstelle.trim()})');
    return b.toString();
  }
}

class Karte {
  final int nr;

  /// Not null: this card may be shown with a deliberately wrong answer.
  final KiFehler? kiFehler;

  /// This copy is shown with the wrong answer now (switch on): then it
  /// counts nowhere.
  final bool kiAktiv;
  final String frage;

  /// None, one or several meanings, in their order.
  final List<String> antworten;

  /// Media of both sides as stored (JSON); see [medienVorne], [medienHinten].
  final String? medien;

  /// Words of the answer typed into gaps.
  final List<String> luecken;

  /// Own wrong answers for the choice.
  final List<String> falsch;

  /// Multiple choice: all right answers (at least two); the child must tick
  /// all of them and none of the [falsch] ones. Empty for other cards.
  final List<String> richtig;

  final String klasse;
  final String dokument;
  final String schluessel;
  final Richtung? richtung;

  /// The sentence(s) of the reading text that prove the answer; several are
  /// separated by " | ". Shown only after answering, see [belegSaetze].
  final String? beleg;

  const Karte({
    this.nr = 0,
    this.kiFehler,
    this.kiAktiv = false,
    required this.frage,
    this.antworten = const [],
    this.beleg,
    this.medien,
    this.luecken = const [],
    this.falsch = const [],
    this.richtig = const [],
    this.klasse = '',
    this.dokument = '',
    String? schluessel,
    this.richtung,
  }) : schluessel = schluessel ?? '';

  bool get mehrfach => richtig.length >= 2;

  /// The same card with its deliberately wrong answer instead of the right
  /// one; [kiFehler] then holds the right one for the solution.
  Karte alsKiAktiv() {
    final ki = kiFehler;
    if (ki == null) return this;
    return Karte(
      nr: nr,
      kiAktiv: true,
      kiFehler: KiFehler(
          falsch: ki.falsch,
          warum: ki.warum,
          heftstelle: ki.heftstelle,
          richtig: antwortText),
      frage: frage,
      antworten: [ki.falsch],
      beleg: beleg,
      medien: medien,
      klasse: klasse,
      dokument: dokument,
      schluessel: schluessel,
      richtung: richtung,
    );
  }

  /// The sentences of [beleg], one by one; empty without a proof.
  List<String> get belegSaetze => [
        for (final s in (beleg ?? '').split(' | '))
          if (s.trim().isNotEmpty) s.trim()
      ];

  /// All meanings in one text, as the checked exercises use it.
  String get antwortText => antworten.join(', ');

  List<Medium> get medienVorne => Medien.seite(medien, 'vorne');
  List<Medium> get medienHinten => Medien.seite(medien, 'hinten');

  /// Videos of both sides (own and YouTube), front first.
  List<Medium> get videos => [
        for (final m in [...medienVorne, ...medienHinten])
          if (m.art == 'video' || m.istYoutube) m
      ];

  /// Where the learning progress of this card is kept: class, document, key
  /// and direction. Two cards with the same key share their progress.
  String get lernSchluessel =>
      [klasse, dokument, schluessel, richtung?.name ?? ''].join('\u001f');
}

/// Range of a list from position [von] to [bis] (both included, counted
/// from 0). Missing start: from the first card; missing end: to the last.
class Teil {
  final int? von;
  final int? bis;

  /// Document of the exercise-book page (vocabulary lists); its stamp hangs
  /// on it.
  final String? dokument;

  /// Name shown, e.g. "Heft S. 5".
  final String? titel;

  const Teil({this.von, this.bis, this.dokument, this.titel});
}

/// A part as shown: its cards, its number without gaps and its name.
class TeilAnsicht {
  final Teil teil;

  /// 1, 2, 3 … over the parts that are shown.
  final int nummer;
  final List<Karte> karten;

  const TeilAnsicht(this.teil, this.nummer, this.karten);

  String get name {
    final t = teil.titel?.trim() ?? '';
    return t.isNotEmpty ? t : 'Teil $nummer';
  }
}

/// The parts of a list with their cards. Limits outside the list are cut
/// to it; a part without cards is left out and not counted.
List<TeilAnsicht> teileAufloesen(List<Teil> teile, List<Karte> karten) {
  final ergebnis = <TeilAnsicht>[];
  if (karten.isEmpty) return ergebnis;
  for (final t in teile) {
    final von = (t.von ?? 0).clamp(0, karten.length);
    final bis = (t.bis ?? karten.length - 1).clamp(-1, karten.length - 1);
    if (bis < von) continue;
    ergebnis
        .add(TeilAnsicht(t, ergebnis.length + 1, karten.sublist(von, bis + 1)));
  }
  return ergebnis;
}

/// How a subject or list title is shown: a title that starts with the word
/// "Mathe" starts with "Mathematik" ("Mathe: Brüche" → "Mathematik: Brüche").
/// Only for the display: the stored title stays as the server wrote it
/// (packages are compared by it).
String titelAnzeige(String titel) => titel.replaceFirstMapped(
    RegExp(r'^(\s*)Mathe\b', caseSensitive: false), (m) => '${m[1]}Mathematik');

/// A list name with an arrow ("Englisch → Deutsch") is a vocabulary list.
bool istVokabelTitel(String titel) => titel.contains('→');

/// Stable key of a list, built when it is loaded:
/// - vocabulary list: direction and document of its first card (the first
///   page of a growing list stays the first);
/// - subject list: the document of its cards;
/// - list without server keys: its title.
/// Always prefixed by the class, so classes on one device do not mix.
String listenSchluessel(String klasse, String titel, List<Karte> karten) {
  final erste = karten.where((k) => k.dokument.isNotEmpty).firstOrNull;
  final String kern;
  if (erste == null || erste.dokument.startsWith(eigenesDokument)) {
    kern = '$eigenesDokument$titel';
  } else if (istVokabelTitel(titel)) {
    kern = 'vokabeln:${erste.richtung?.name ?? ''}:${erste.dokument}';
  } else {
    kern = erste.dokument;
  }
  return '$klasse|$kern';
}

/// Document of the cards of a list without server keys: its title.
const eigenesDokument = 'eigen:';
