import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:heftpilot/utilities/belohnungen.dart';
import 'package:heftpilot/utilities/darstellung.dart';
import 'package:heftpilot/daten/inhalt.dart';
import 'package:heftpilot/daten/listenstand.dart';
import 'package:heftpilot/utilities/reise.dart';
import 'package:heftpilot/utilities/runden.dart';
import 'package:heftpilot/utilities/staedte.dart';
import 'package:heftpilot/utilities/statistik.dart';
import 'package:heftpilot/utilities/statistik_laden.dart';
import 'package:heftpilot/utilities/wochenplan.dart';
import 'package:heftpilot/utilities/wortkasten.dart';
import 'package:heftpilot/widgets/deko.dart';
import 'package:heftpilot/widgets/erkundung_seite.dart';
import 'package:heftpilot/widgets/heute_dran.dart';
import 'package:heftpilot/widgets/puzzle_bild.dart';
import 'package:heftpilot/widgets/karte_aendern_seite.dart';
import 'package:heftpilot/widgets/karten_uebersicht.dart';
import 'package:heftpilot/widgets/probe_stift.dart';
import 'package:heftpilot/widgets/stempel_widget.dart';

/// After every exercise: how it went, stamps earned on the way, the cards
/// right and to practise. Replaces the exercise.
class ErgebnisSeite extends StatefulWidget {
  /// Cards of the round never put on "to practise".
  final List<Karte> richtig;
  final List<Karte> zumUeben;

  /// List the round belongs to; null for a round of the practice cards.
  final Listenstand? stand;

  /// Part the round was started from.
  final TeilAnsicht? teil;

  /// The app checked the answers (writing, choice, gap); only then stamps.
  final bool geprueft;

  /// "Die Übungskarten nochmal": the same exercise with [zumUeben].
  final Widget Function() nochmal;

  /// "Die nächste Runde": the same exercise again with the next cards of
  /// the list; null where that makes no sense (repeat rounds, flashcards).
  final Widget Function()? naechsteRunde;

  /// After flashcards: the checked round of the same list (choose the
  /// answer or fill the gap); returns null when no card allows it.
  final Widget? Function()? pruefen;

  const ErgebnisSeite({
    super.key,
    required this.richtig,
    required this.zumUeben,
    required this.stand,
    this.teil,
    required this.geprueft,
    required this.nochmal,
    this.naechsteRunde,
    this.pruefen,
  });

  @override
  State<ErgebnisSeite> createState() => _ErgebnisSeiteState();
}

class _ErgebnisSeiteState extends State<ErgebnisSeite>
    with ProbeAbbau<ErgebnisSeite> {
  @override
  Liste? get probeListe => widget.stand?.liste;

  final _konfetti = ConfettiController(duration: const Duration(seconds: 3));
  List<Stempel> neueStempel = [];
  List<Belohnung> neueBelohnungen = [];
  bool neuerStern = false;

  /// Reward of a round done (75 % right): puzzle piece of the next city,
  /// the daily goal; null while not worked out or no round of a list.
  bool? rundeOk;
  int puzzleStand = 0;
  bool neuesTeil = false;
  bool tageszielErreicht = false;

  /// The game was played once for this round; the button is gone then.
  bool spielGespielt = false;

  /// Where to go on: the list that follows in the outline, and the first
  /// line of "Heute dran" that is not this list. Null while not worked out
  /// or when there is none.
  Liste? naechsteListe;
  Vorschlag? naechsterVorschlag;

  @override
  void initState() {
    super.initState();
    _auswerten().whenComplete(() {
      Runden.geaendert.value++;
      _weiterLaden();
    });
  }

  /// Reads after the round was evaluated, so "Heute dran" knows what this
  /// round did.
  Future<void> _weiterLaden() async {
    try {
      final d = await StatistikDaten.laden();
      final jetzt = widget.stand?.liste;
      Liste? folgende;
      if (jetzt != null) {
        final reihe = d.sichtbar;
        final i = reihe.indexWhere((l) => l.liste.nr == jetzt.nr);
        if (i >= 0 && i + 1 < reihe.length) folgende = reihe[i + 1].liste;
      }
      Vorschlag? vorschlag;
      for (final v in d.vorschlaege) {
        // not the list just practised, and not the one already offered
        final nr = v.liste?.liste.nr;
        if (jetzt != null && nr == jetzt.nr) continue;
        if (folgende != null && nr == folgende.nr) continue;
        vorschlag = v;
        break;
      }
      if (mounted) {
        setState(() {
          naechsteListe = folgende;
          naechsterVorschlag = vorschlag;
        });
      }
    } on Exception {
      // the buttons are a nicety: "Fertig" always works
    }
  }

  /// Leaves the results and starts [weiter] from where the exercise was
  /// opened.
  Future<void> _weitergehen(Future<void> Function(BuildContext) weiter) async {
    final navigator = Navigator.of(context);
    navigator.pop();
    await weiter(navigator.context);
  }

  @override
  void dispose() {
    _konfetti.stop();
    _konfetti.dispose();
    super.dispose();
  }

  Future<void> _auswerten() async {
    final s = widget.stand;
    if (!widget.geprueft || s == null) return;
    final a = await s.auswerten();
    if (!mounted) return;
    final nachher = Reise.stempel.length;
    setState(() {
      neueStempel = a.neueStempel;
      neuerStern = a.neuerStern;
    });
    if (a.neueStempel.isNotEmpty && !Darstellung.sachlich) _konfetti.play();
    await _runde(nachher);
    // rewards of every kind reached by now (stamps, learning time, cards,
    // daily goal – after the round is counted), each told once
    final belohnungen = await Belohnungen.neuErreicht();
    if (mounted) setState(() => neueBelohnungen = belohnungen);
  }

  /// A round of a list, checked by the app: with 75 % right it counts for
  /// the day, earns a puzzle piece of the next city and a game.
  Future<void> _runde(int stempel) async {
    final gesamt = widget.richtig.length + widget.zumUeben.length;
    final ok = rundeGeschafft(widget.richtig.length, gesamt,
        verfuegbar: widget.stand?.karten.length ?? 1 << 30);
    if (!ok) {
      if (mounted) setState(() => rundeOk = false);
      return;
    }
    final liste = widget.stand?.liste;
    if (liste != null && !liste.istProbe) await Wochenplan.markieren(liste);
    final vorher = Runden.heute();
    // a draft being tried out does not count for the child's day
    if (liste == null || !liste.istProbe) await Runden.rundeZaehlen();
    final davor = await Runden.puzzleStand(stempel);
    final danach = await Runden.puzzleTeil(stempel);
    if (!mounted) return;
    final ziel =
        vorher < Runden.tagesziel && Runden.heute() >= Runden.tagesziel;
    setState(() {
      rundeOk = true;
      puzzleStand = danach;
      neuesTeil = danach > davor;
      tageszielErreicht = ziel;
    });
    if (ziel && !Darstellung.sachlich) _konfetti.play();
  }

  /// The reward block of a round done: puzzle, daily goal, game.
  Widget _lohn(ThemeData theme) {
    // the puzzle is the picture of the next city of the passport; the game
    // is about any cities
    final stadt = staedte[Reise.stempel.length % staedte.length];
    final fertig = puzzleStand >= puzzleTeile;
    final ziel = Runden.tagesziel;
    final heute = Runden.heute();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text(Darstellung.text('🧩 Runde geschafft!', 'Runde geschafft'),
                style: theme.textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text(
                fertig
                    ? 'Das Puzzle von ${stadt.name} ist komplett. Den Stempel '
                        'gibt es, wenn der Stoff sicher sitzt.'
                    : neuesTeil
                        ? 'Neues Puzzleteil für ${stadt.name}: '
                            '$puzzleStand von $puzzleTeile'
                        : '$puzzleStand von $puzzleTeile Teilen für ${stadt.name}',
                textAlign: TextAlign.center),
            const SizedBox(height: 12),
            PuzzleBild(stadt: stadt, teile: puzzleStand),
            const SizedBox(height: 12),
            Text(
                heute >= ziel
                    ? '${Darstellung.text('✅ ', '✓ ')}Tagesziel erreicht: $heute '
                        '${heute == 1 ? 'Runde' : 'Runden'} heute'
                    : 'Heute: $heute von $ziel Runden',
                style: tageszielErreicht
                    ? const TextStyle(fontWeight: FontWeight.bold)
                    : null),
            if (Runden.serie() >= 2)
              Text('${Runden.serie()} Tage in Folge geübt'),
            if (Runden.spielAn && !spielGespielt) ...[
              const SizedBox(height: 12),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52)),
                onPressed: () async {
                  await Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => const ErkundungSeite()));
                  if (mounted) setState(() => spielGespielt = true);
                },
                icon: const Icon(Icons.public),
                label: const Text('Stadt-Erkundung',
                    style: TextStyle(fontSize: 17)),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _landung(Stempel s, ThemeData theme) {
    final nr = Reise.stempel.indexOf(s) + 1;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text(
                Darstellung.text(
                    '✈️ Gelandet in ${s.stadt}!', 'Stempel: ${s.stadt}'),
                style: theme.textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text('Kapitel geschafft: ${s.kapitel}',
                style: theme.textTheme.bodySmall, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            // falls in large and see-through, springs onto the page
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 700),
              curve: Darstellung.sachlich ? Curves.linear : Curves.easeOutBack,
              builder: (context, t, child) => Opacity(
                opacity: t.clamp(0.0, 1.0),
                child: Transform.scale(
                    scale: Darstellung.sachlich ? 1 : 2 - t, child: child),
              ),
              child: StempelWidget(stempel: s),
            ),
            const SizedBox(height: 12),
            Text('Stempel Nr. $nr in deinem Reisepass'),
          ],
        ),
      ),
    );
  }

  Widget _belohnung(Belohnung b, ThemeData theme) => Container(
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: theme.colorScheme.secondary.withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
            Darstellung.text(
                '🎁 Belohnung erreicht: ${b.text}\nZeig das deinen Eltern!',
                'Belohnung erreicht: ${b.text}'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.bold)),
      );

  /// The chapter of this round already had its stamp.
  bool _schonGestempelt(Listenstand s) {
    final t = widget.teil;
    if (s.seitenStempel && t != null && s.seiten.contains(t)) {
      return s.seiteGeschafft(t);
    }
    return s.geschafft;
  }

  List<Widget> _texte(ThemeData theme) {
    final s = widget.stand;
    final klein = theme.textTheme.bodyMedium;
    final texte = <Widget>[];
    void text(String t, {TextStyle? stil}) => texte.add(Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text(t, textAlign: TextAlign.center, style: stil ?? klein),
        ));

    if (s != null && neueStempel.isEmpty && _schonGestempelt(s)) {
      text(Darstellung.text('✅ Für diese Liste hast du schon einen Stempel.',
          'Für diese Liste gibt es schon einen Stempel.'));
    }
    if (s != null && neuerStern) {
      final k = Wortkasten.stempelFehlt(s.karten, Reise.schwelle);
      text(
          k == 0 || s.geschafft
              ? Darstellung.text('Teil geschafft! ⭐', 'Teil geschafft.')
              : '${Darstellung.text('Teil geschafft! ⭐', 'Teil geschafft.')} Noch $k ${k == 1 ? 'Karte' : 'Karten'} '
                  'bis zum Stempel der Liste',
          stil: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold));
    }
    if (!widget.geprueft) {
      text('Mit Karteikarten lernst du die Karten kennen. Stempel gibt es beim '
          'Prüfen (Schreiben, Antwort wählen, Wort einsetzen) – da prüft der '
          'Heftpilot mit.');
    } else if (s != null) {
      final (_, karten) = s.bezug(widget.teil);
      final seite = s.seitenStempel && karten.length != s.karten.length;
      final bezug = seite
          ? 'Auf dieser Heftseite'
          : karten.length != s.karten.length
              ? 'In diesem Teil'
              : 'In der ganzen Liste';
      text(
          '$bezug: ${Wortkasten.gekonntAnzahl(karten)} von ${karten.length} Karten '
          'gekonnt, davon ${Wortkasten.sicherAnzahl(karten)} schon sicher.\n'
          'Sicher ist eine Karte, wenn sie auch an einem späteren Tag noch '
          'richtig ist. Ab 90 % sicher gibt es den Stempel '
          '${seite ? 'für die Heftseite' : s.seitenStempel ? 'für jede Heftseite' : 'für die ganze Liste'}.');
    }
    final naechste = Reise.naechsteBelohnung();
    if (naechste != null) {
      text(
          'Noch ${naechste.stempel - Reise.stempel.length} Stempel bis: '
          '${naechste.text}',
          stil: theme.textTheme.bodySmall);
    }
    return texte;
  }

  /// One big button for the way on, the other ways behind "Mehr", a small
  /// "Fertig" at the end.
  List<Widget> _knoepfe(BuildContext context, Liste? naechsteListe,
      Vorschlag? naechsterVorschlag) {
    final pruefSeite = widget.geprueft ? null : widget.pruefen?.call();
    final wege =
        <({Key? key, IconData icon, String text, VoidCallback aktion})>[
      if (pruefSeite != null)
        (
          key: const ValueKey('jetzt-pruefen'),
          icon: Icons.checklist,
          text: 'Jetzt prüfen',
          aktion: () => Navigator.of(context)
              .pushReplacement(MaterialPageRoute(builder: (_) => pruefSeite)),
        ),
      if (widget.naechsteRunde != null)
        (
          key: null,
          icon: Icons.skip_next,
          text: 'Nächste Runde',
          aktion: () => Navigator.of(context).pushReplacement(
              MaterialPageRoute(builder: (_) => widget.naechsteRunde!())),
        ),
      if (widget.zumUeben.isNotEmpty)
        (
          key: null,
          icon: Icons.replay,
          text: 'Die Übungskarten nochmal',
          aktion: () => Navigator.of(context).pushReplacement(
              MaterialPageRoute(builder: (_) => widget.nochmal())),
        ),
      if (naechsteListe != null)
        (
          key: const ValueKey('naechste-liste'),
          icon: Icons.arrow_forward,
          text: 'Nächste Liste: ${naechsteListe.anzeigeTitel}',
          aktion: () => _weitergehen((c) => rundeDerListe(c, naechsteListe)),
        ),
      if (naechsterVorschlag != null)
        (
          key: const ValueKey('naechster-vorschlag'),
          icon: Icons.today,
          text: 'Heute dran: ${naechsterVorschlag.text}',
          aktion: () =>
              _weitergehen((c) => vorschlagOeffnen(c, naechsterVorschlag)),
        ),
    ];
    Widget knopf(
            ({Key? key, IconData icon, String text, VoidCallback aktion}) w,
            bool gross) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: (gross ? FilledButton.icon : OutlinedButton.icon)(
            key: w.key,
            style: (gross ? FilledButton.styleFrom : OutlinedButton.styleFrom)(
                minimumSize: Size.fromHeight(gross ? 60 : 52)),
            onPressed: w.aktion,
            icon: Icon(w.icon),
            label: Text(w.text,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: gross ? 18 : 16)),
          ),
        );
    return [
      if (wege.isNotEmpty) knopf(wege.first, true),
      if (wege.length > 1)
        ExpansionTile(
          title: const Text('Mehr'),
          shape: const Border(),
          collapsedShape: const Border(),
          children: [for (final w in wege.skip(1)) knopf(w, false)],
        ),
      TextButton.icon(
        onPressed: () => Navigator.of(context).pop(),
        icon: const Icon(Icons.check),
        label: const Text('Fertig', style: TextStyle(fontSize: 17)),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final gesamt = widget.richtig.length + widget.zumUeben.length;
    final prozent =
        gesamt == 0 ? 0 : (widget.richtig.length * 100 / gesamt).round();
    return Scaffold(
      appBar: AppBar(title: const Text('Ergebnis')),
      body: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
            children: [
              const Landung(),
              Text('$prozent %',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 44, fontWeight: FontWeight.bold)),
              for (final s in neueStempel) _landung(s, theme),
              if (rundeOk == true) _lohn(theme),
              if (rundeOk == false && widget.geprueft && widget.stand != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                      'Für ein Puzzleteil brauchst du mindestens 75 % richtig. '
                      'Die nächste Runde klappt bestimmt!',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium),
                ),
              for (final b in neueBelohnungen) _belohnung(b, theme),
              ..._texte(theme),
              const SizedBox(height: 16),
              // the way on comes first, so no scrolling past the card lists
              ..._knoepfe(context, naechsteListe, naechsterVorschlag),
              const SizedBox(height: 12),
              if (widget.richtig.isNotEmpty) ...[
                Text(
                    Darstellung.text('${widget.richtig.length} richtig 😊👏',
                        '${widget.richtig.length} richtig'),
                    style: theme.textTheme.titleMedium),
                for (final k in widget.richtig) KartenUebersicht(k),
                const SizedBox(height: 16),
              ],
              if (widget.zumUeben.isNotEmpty) ...[
                Text('${widget.zumUeben.length} zum Üben 💪',
                    style: theme.textTheme.titleMedium),
                for (final k in widget.zumUeben)
                  KartenUebersicht(k,
                      onAendern: probeListe?.istProbe == true
                          ? (k) =>
                              KarteAendernSeite.oeffnen(context, probeListe!, k)
                          : null),
              ] else
                Text(Darstellung.text('Alles richtig! 🎉', 'Alles richtig'),
                    style: theme.textTheme.titleMedium),
            ],
          ),
          Align(
            alignment: Alignment.topCenter,
            child: ConfettiWidget(
              confettiController: _konfetti,
              blastDirectionality: BlastDirectionality.explosive,
              colors: const [
                Color(0xFF2563EB),
                Color(0xFFF97316),
                Color(0xFF16A34A),
                Color(0xFFFACC15),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
