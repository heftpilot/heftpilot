import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/daten/gliederung.dart';
import 'package:heftpilot/daten/zaehler.dart';
import 'package:heftpilot/utilities/meldungen.dart';
import 'package:heftpilot/utilities/runden.dart';
import 'package:heftpilot/utilities/statistik.dart';
import 'package:heftpilot/utilities/wortkasten.dart';

/// Everything the statistics pages show, read from the device once; the
/// numbers themselves come from the pure functions in statistik.dart.
class StatistikDaten {
  final DateTime heute;
  final List<FachAuswertung> faecher;
  final List<ListeStand> listen;

  /// Occasions that still run.
  final List<AnlassStand> anlaesse;
  final List<TagesZeit> tage;
  final Set<String> neu;

  /// The lists of the exercise books that are not hidden in the app: only
  /// from those "Heute dran" suggests something (the parents' statistics
  /// show all lists).
  final List<ListeStand> sichtbar;

  const StatistikDaten(this.heute, this.faecher, this.listen, this.anlaesse,
      this.tage, this.neu, this.sichtbar);

  /// All cards of all lists.
  Iterable<KarteStand> get karten => listen.expand((l) => l.karten);

  Bilanz get bilanz => bilanzVon(karten);

  List<Woche> get wochenListe => wochen(tage, Runden.proTag, heute);

  List<Vorschlag> get vorschlaege =>
      vorschlaegeVon(anlaesse: anlaesse, listen: sichtbar, neu: neu);

  static Future<StatistikDaten> laden({DateTime? jetzt}) async {
    final heute = jetzt ?? DateTime.now();
    final alle = await Ablage.listen();
    final zaehler = await Ablage.zaehler();
    final baum = gliederungBauen(
      listen: alle,
      fachTitel: await Ablage.faecher(),
      hefte: await Ablage.hefte(),
      themen: await Ablage.themen(),
    );
    final stand = <int, List<KarteStand>>{};
    for (final l in alle) {
      stand[l.nr] = [
        for (final k in await Ablage.karten(l.nr, ohneKi: Meldungen.ohneKi(l)))
          KarteStand(k, Wortkasten.fach(k), Wortkasten.faellig(k, jetzt: heute),
              zaehler[k.lernSchluessel] ?? KartenZaehler.keiner)
      ];
    }
    final faecher = auswerten(baum, stand);
    final listen = [
      for (final f in faecher)
        for (final h in f.hefte)
          for (final t in h.themen) ...t.listen
    ];
    final versteckt = await Ablage.ausgeblendet();
    final sichtbar = [
      for (final l in listen)
        if (l.liste.heft == null ||
            !versteckt.contains(heftSchluessel(l.liste.paket ?? '', l.liste.heft!)))
          l
    ];
    final anlaesse = [
      for (final h in await Ablage.hervorhebungen())
        if (h.aktivAm(heute) && !h.plan) anlassStand(h, sichtbar, heute)
    ];
    return StatistikDaten(heute, faecher, listen, anlaesse,
        await Ablage.uebungstage(), await Ablage.neuSchluessel(), sichtbar);
  }
}
