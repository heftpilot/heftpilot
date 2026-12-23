import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/daten/inhalt.dart';
import 'package:heftpilot/utilities/meldungen.dart';
import 'package:heftpilot/utilities/reise.dart';
import 'package:heftpilot/utilities/wortkasten.dart';

/// A list with its cards and parts, and what it means for stamps
/// (docs/rewrite/README.md, answer K1):
/// - subject list: one stamp for the whole list (90 % of all cards sicher,
///   at least 3); a part done (90 % sicher) gets a star;
/// - vocabulary list with pages: every page of the exercise book is a
///   chapter with its own stamp (90 % of its cards sicher, at least 3),
///   keyed by the document of the page, the same for both directions.
class Listenstand {
  final Liste liste;
  final List<Karte> karten;
  final List<TeilAnsicht> teile;

  Listenstand(this.liste, this.karten, List<Teil> teile)
      : teile = teileAufloesen(teile, karten);

  static Future<Listenstand> laden(Liste liste) async => Listenstand(
      liste,
      await Ablage.karten(liste.nr, ohneKi: Meldungen.ohneKi(liste)),
      await Ablage.teile(liste.nr));

  bool get istVokabeln => istVokabelTitel(liste.titel);

  static bool _istSeite(TeilAnsicht t) => (t.teil.dokument ?? '').isNotEmpty;

  /// Stamps per page instead of one for the list.
  bool get seitenStempel => istVokabeln && teile.any(_istSeite);

  /// Pages that can earn a stamp (enough cards).
  List<TeilAnsicht> get seiten => [
        for (final t in teile)
          if (_istSeite(t) && t.karten.length >= Reise.mindestWoerter) t
      ];

  Kapitel get listenKapitel => Kapitel(liste.schluessel, liste.titel);

  Kapitel seitenKapitel(TeilAnsicht t) => Kapitel(
      '${liste.klasse}|seite:${t.teil.dokument}', '${liste.titel} · ${t.name}');

  /// Key of a part for its star and its interrupted round.
  String teilSchluessel(TeilAnsicht t) =>
      '${liste.schluessel}#${_istSeite(t) ? t.teil.dokument : 'teil${t.nummer}'}';

  /// Where an interrupted writing round is kept.
  String rundenSchluessel(TeilAnsicht? teil) =>
      teil == null ? liste.schluessel : teilSchluessel(teil);

  bool seiteGeschafft(TeilAnsicht t) =>
      Reise.hatStempel(seitenKapitel(t).schluessel);

  /// Pages with a stamp, for the tile and the list page.
  int get seitenMitStempel => seiten.where(seiteGeschafft).length;

  /// The most recent page still without a stamp, or null.
  TeilAnsicht? get naechsteSeite =>
      seiten.where((t) => !seiteGeschafft(t)).lastOrNull;

  /// The list has its stamp (subject list) or all its pages have one.
  bool get geschafft => seitenStempel
      ? seiten.isNotEmpty && naechsteSeite == null
      : Reise.hatStempel(liste.schluessel);

  /// Something left that can still earn a stamp ("Los geht's").
  bool get stempelOffen => seitenStempel
      ? naechsteSeite != null
      : karten.length >= Reise.mindestWoerter && !geschafft;

  /// Way to the next stamp, 0..1: the whole list, or the next page.
  double get wegZumStempel {
    if (!seitenStempel) {
      return Wortkasten.stempelFortschritt(karten, Reise.schwelle);
    }
    final s = naechsteSeite;
    return s == null ? 1 : Wortkasten.stempelFortschritt(s.karten, Reise.schwelle);
  }

  /// The chapter a round from [teil] (or the whole list) is about, for the
  /// texts on the result page: the page, or the whole list.
  (Kapitel, List<Karte>) bezug(TeilAnsicht? teil) =>
      seitenStempel && teil != null && _istSeite(teil)
          ? (seitenKapitel(teil), teil.karten)
          : (listenKapitel, karten);

  /// After a checked round: award every stamp now earned and the stars of
  /// parts now done.
  Future<Auswertung> auswerten() async {
    // a draft being tried out earns nothing
    if (liste.istProbe) return const Auswertung([], false);
    final neu = <Stempel>[];
    if (seitenStempel) {
      for (final s in seiten) {
        final st = await Reise.vergeben(
            seitenKapitel(s), Wortkasten.sicherAnzahl(s.karten), s.karten.length);
        if (st != null) neu.add(st);
      }
    } else {
      final st = await Reise.vergeben(
          listenKapitel, Wortkasten.sicherAnzahl(karten), karten.length);
      if (st != null) neu.add(st);
    }
    var stern = false;
    if (!seitenStempel) {
      for (final t in teile) {
        if (Wortkasten.sicherAnzahl(t.karten) >=
                (Reise.schwelle * t.karten.length).ceil() &&
            await Reise.sternVergeben(teilSchluessel(t))) {
          stern = true;
        }
      }
    }
    return Auswertung(neu, stern);
  }
}

class Auswertung {
  final List<Stempel> neueStempel;

  /// A part of a subject list got its star.
  final bool neuerStern;
  const Auswertung(this.neueStempel, this.neuerStern);
}
