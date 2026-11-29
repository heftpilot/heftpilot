import 'package:flutter/material.dart';
import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/daten/inhalt.dart';
import 'package:heftpilot/daten/listenstand.dart';
import 'package:heftpilot/utilities/darstellung.dart';
import 'package:heftpilot/utilities/pruefung.dart';
import 'package:heftpilot/utilities/runden.dart';
import 'package:heftpilot/utilities/statistik.dart';
import 'package:heftpilot/utilities/wortkasten.dart';
import 'package:heftpilot/widgets/deko.dart';
import 'package:heftpilot/widgets/karteikarten_seite.dart';
import 'package:heftpilot/widgets/listen_seite.dart';
import 'package:heftpilot/widgets/pruefen_page.dart';
import 'package:heftpilot/widgets/schreiben_seite.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Cards a repeat round (no stamp) can write: multiple choice cards need
/// ticking and have no single answer to type.
List<Karte> _schreibbar(List<Karte> karten) =>
    [for (final k in karten) if (!k.mehrfach) k];

/// The checked round that follows flashcards: choose the answer, else fill
/// the gap, with the cards of the list that allow it. Null for vocabulary
/// lists and when no card allows either (the flashcards then stay).
Widget? pruefrundeNachKarten(Listenstand s) {
  if (istVokabelliste(s.liste.titel)) return null;
  final alle = [for (final k in s.karten) (k, k.antwortText)];
  final auswahl = <Karte>[];
  final luecken = <Karte>[];
  for (final k in s.karten) {
    if (k.mehrfach) {
      if (mehrfachFuer(k, alle) != null) auswahl.add(k);
      continue;
    }
    if (auswahlFuer(k, k.antwortText, alle) != null) auswahl.add(k);
    if (lueckenFuer(k.antwortText, k.luecken) != null) luecken.add(k);
  }
  if (auswahl.isNotEmpty) {
    return PruefenPage(
        art: PruefArt.auswahl, karten: auswahl, alle: s.karten, stand: s);
  }
  if (luecken.isNotEmpty) {
    return PruefenPage(
        art: PruefArt.luecke, karten: luecken, alle: s.karten, stand: s);
  }
  return null;
}

/// A normal round of a list: writing, or flashcards when the answers are
/// too long to type. The Wortkasten picks the cards (due ones first); with
/// [nur] only from those cards (the ones of an occasion not sure yet). The
/// list is opened, so it is no longer "Neu".
Future<void> rundeDerListe(BuildContext context, Liste liste,
    {Set<String>? nur}) async {
  await Ablage.neuLoeschen(liste.schluessel);
  final s = await Listenstand.laden(liste);
  if (!context.mounted) return;
  var karten = s.karten;
  if (nur != null) {
    final auswahl = [for (final k in karten) if (nur.contains(k.lernSchluessel)) k];
    if (auswahl.isNotEmpty) karten = auswahl;
  }
  final lang = karten.any((k) => k.antworten.any(langeAntwort));
  final schreibbar = _schreibbar(karten);
  final Widget seite = lang || schreibbar.isEmpty
      ? KarteikartenSeite(karten: karten, stand: s)
      : SchreibenSeite(karten: schreibbar, stand: s);
  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => seite));
}

/// A repeat round with just these cards, without a stamp (like "die
/// Übungskarten nochmal"). At most one round of cards; [karten] are in the
/// order of importance (the most difficult first).
Future<void> wiederholungsrunde(BuildContext context, List<Karte> alle) async {
  final karten = alle.take(Wortkasten.rundenGroesse).toList();
  final lang = karten.any((k) => k.antworten.any(langeAntwort));
  final schreibbar = _schreibbar(karten);
  final Widget seite = lang || schreibbar.isEmpty
      ? KarteikartenSeite(karten: karten)
      : SchreibenSeite(karten: schreibbar);
  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => seite));
}

/// What a line of "Heute dran" opens.
Future<void> vorschlagOeffnen(BuildContext context, Vorschlag v) async {
  switch (v.art) {
    case VorschlagArt.anlass:
      final l = v.liste;
      if (l != null) {
        // the cards of the occasion that are not sure yet, in that list
        final nur = {
          for (final k in v.karten)
            if (l.karten.contains(k)) k.karte.lernSchluessel
        };
        await rundeDerListe(context, l.liste, nur: nur);
      }
    case VorschlagArt.faellig:
      final l = v.liste;
      if (l != null) await rundeDerListe(context, l.liste);
    case VorschlagArt.schwierig:
      await wiederholungsrunde(context, [for (final k in v.karten) k.karte]);
    case VorschlagArt.neu:
      final l = v.liste;
      if (l != null) {
        await Ablage.neuLoeschen(l.liste.schluessel);
        if (!context.mounted) return;
        await Navigator.of(context).push(ListenSeite.route(l.liste));
      }
  }
}

/// The box under the pinned occasions: at most three lines of what to do
/// today, or "Alles erledigt". A tap on the title folds it to one line (and
/// opens it again); the choice is kept for the next start.
class HeuteDran extends StatefulWidget {
  final List<Vorschlag> vorschlaege;

  /// Opens the line; the start page reloads afterwards.
  final void Function(Vorschlag) onOeffnen;
  const HeuteDran(
      {super.key, required this.vorschlaege, required this.onOeffnen});

  static const _key = 'heute_dran_zu';

  @override
  State<HeuteDran> createState() => _HeuteDranState();
}

class _HeuteDranState extends State<HeuteDran> {
  bool zu = false;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (mounted) setState(() => zu = p.getBool(HeuteDran._key) ?? false);
    });
  }

  Future<void> _umschalten() async {
    setState(() => zu = !zu);
    await (await SharedPreferences.getInstance()).setBool(HeuteDran._key, zu);
  }

  static IconData _symbol(VorschlagArt a) => switch (a) {
        VorschlagArt.anlass => Icons.event,
        VorschlagArt.faellig => Icons.schedule,
        VorschlagArt.schwierig => Icons.fitness_center,
        VorschlagArt.neu => Icons.fiber_new,
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final vorschlaege = widget.vorschlaege;
    final fertig = vorschlaege.isEmpty;
    // folded: one line with the number of suggestions
    final kurz = fertig
        ? 'alles erledigt'
        : vorschlaege.length == 1
            ? '1 Vorschlag'
            : '${vorschlaege.length} Vorschläge';
    final kopf = InkWell(
      onTap: _umschalten,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 8, 4),
        child: Row(
          children: [
            Expanded(
              child: Text(zu ? 'Heute dran · $kurz' : 'Heute dran',
                  style: theme.textTheme.titleMedium),
            ),
            IconButton(
              tooltip: zu ? 'Aufklappen' : 'Zuklappen',
              onPressed: _umschalten,
              icon: Icon(zu ? Icons.expand_more : Icons.expand_less),
            ),
          ],
        ),
      ),
    );
    final zeilen = <Widget>[
      if (fertig)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: Text(
              Runden.heute() >= Runden.tagesziel
                  ? 'Alles erledigt für heute – Tagesziel geschafft ✅'
                  : 'Alles erledigt für heute. Tagesziel: '
                      '${Runden.heute()} von ${Runden.tagesziel} Runden.',
              style: theme.textTheme.bodyMedium),
        ),
      for (final v in vorschlaege)
        ListTile(
          dense: Darstellung.sachlich,
          leading: Icon(_symbol(v.art)),
          title: Text(v.text,
              style: const TextStyle(fontWeight: FontWeight.w600)),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => widget.onOeffnen(v),
        ),
    ];
    final inhalt = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [kopf, if (!zu) ...zeilen, if (zu) const SizedBox(height: 4)],
    );
    if (Darstellung.sachlich) return inhalt;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
      child: Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
            side: BorderSide(color: fliegerOrange.withValues(alpha: 0.5)),
            borderRadius: BorderRadius.circular(16)),
        child: inhalt,
      ),
    );
  }
}
