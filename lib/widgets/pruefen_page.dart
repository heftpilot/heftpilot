import 'dart:math';

import 'package:flutter/material.dart';
import 'package:heftpilot/daten/inhalt.dart';
import 'package:heftpilot/widgets/probe_stift.dart';
import 'package:heftpilot/daten/listenstand.dart';
import 'package:heftpilot/utilities/darstellung.dart';
import 'package:heftpilot/utilities/breite.dart';
import 'package:heftpilot/utilities/meldungen.dart';
import 'package:heftpilot/utilities/pruefung.dart';
import 'package:heftpilot/utilities/nutzung.dart';
import 'package:heftpilot/utilities/vorlesen.dart';
import 'package:heftpilot/utilities/wortkasten.dart';
import 'package:heftpilot/widgets/beleg_zeile.dart';
import 'package:heftpilot/widgets/deko.dart';
import 'package:heftpilot/widgets/ergebnis_seite.dart';
import 'package:heftpilot/widgets/medien_anzeige.dart';
import 'package:heftpilot/widgets/melde_knopf.dart';

/// Checked exercises for subject cards.
enum PruefArt {
  /// Choose the right answer out of three (or yes/no); for multiple-choice
  /// cards tick all right ones.
  auswahl,

  /// Type the missing words of the answer.
  luecke,
}

/// A round of choice or gap exercises. Unlike flashcards the app checks the
/// answer, so it counts fully in the Wortkasten and for stamps. Laid out
/// like writing (question on exercise-book paper, one input line with the
/// send arrow), so the child finds everything in the same place.
class PruefenPage extends StatefulWidget {
  final PruefArt art;

  /// Cards to practise (those of the list that allow this exercise).
  final List<Karte> karten;

  /// All cards of the list: their answers are the wrong options.
  final List<Karte> alle;

  /// The list for learning progress and stamps, practised in rounds of up
  /// to 20 cards chosen by the Wortkasten; null for repeat rounds with the
  /// wrong cards.
  final Listenstand? stand;

  const PruefenPage({
    super.key,
    required this.art,
    required this.karten,
    required this.alle,
    this.stand,
  });

  @override
  State<PruefenPage> createState() => _PruefenPageState();
}

class _PruefenPageState extends State<PruefenPage>
    with ProbeAbbau<PruefenPage> {
  @override
  Liste? get probeListe => widget.stand?.liste;

  final _uhr = Nutzungsuhr(Nutzung.pruefen);
  final Map<Karte, Auswahl> auswahl = {};
  final Map<Karte, LueckenText> luecken = {};
  final Map<Karte, MehrfachAuswahl> mehrfach = {};
  List<Karte> runde = [];
  final List<Karte> falsch = [];

  /// Cards with a deliberately wrong answer the child found by tapping
  /// "Hier stimmt was nicht".
  final Set<Karte> kiErkannt = {};
  int index = 0;
  bool geladen = false;

  // the card on top
  String? gewaehlt;

  /// Multiple choice: the ticked options, and the result once checked.
  final Set<String> angekreuzt = {};
  MehrfachErgebnis? mehrfachErgebnis;
  final eingabe = TextEditingController();
  final eingabeFokus = FocusNode();

  /// Typed gaps so far, one after the other.
  List<String> eingaben = [];
  List<bool>? lueckenOk;
  List<bool> lueckenGenau = [];

  bool get ausgewertet =>
      gewaehlt != null || lueckenOk != null || mehrfachErgebnis != null;
  Karte get karte => runde[index];

  @override
  void initState() {
    super.initState();
    Vorlesen.aufwaermen();
    _laden();
  }

  @override
  void dispose() {
    _uhr.ende();
    eingabe.dispose();
    eingabeFokus.dispose();
    super.dispose();
  }

  Future<void> _laden() async {
    final liste = [for (final w in widget.alle) (w, w.antwortText)];
    final moeglich = <Karte>[];
    for (final w in widget.karten) {
      final text = w.antwortText;
      if (widget.art == PruefArt.auswahl && w.mehrfach) {
        final m = mehrfachFuer(w, liste);
        if (m != null) {
          mehrfach[w] = m;
          moeglich.add(w);
        }
      } else if (widget.art == PruefArt.auswahl) {
        final a = auswahlFuer(w, text, liste);
        if (a != null) {
          auswahl[w] = a;
          moeglich.add(w);
        }
      } else {
        final l = lueckenFuer(text, w.luecken);
        if (l != null) {
          luecken[w] = l;
          moeglich.add(w);
        }
      }
    }
    // cards with a deliberately wrong answer: asked as a choice like the
    // others, mixed into the round, but never counted and never an option
    // for other cards
    final kiRunde = <Karte>[];
    if (widget.art == PruefArt.auswahl) {
      for (final w in await Meldungen.kiKartenFuer(widget.stand?.liste)) {
        final a = auswahlFuer(w, w.antwortText, liste);
        if (a != null) {
          auswahl[w] = a;
          kiRunde.add(w);
        }
      }
    }
    if (!mounted) return;
    setState(() {
      runde = Wortkasten.videoZuerst(widget.stand != null
          ? Wortkasten.runde(moeglich)
          : ([...moeglich]..shuffle()));
      for (final w in kiRunde) {
        runde.insert(Random().nextInt(runde.length + 1), w);
      }
      geladen = true;
      _neueKarte();
    });
    if (mounted) await KiHinweis.einmalSagen(context);
  }

  void _neueKarte() {
    gewaehlt = null;
    angekreuzt.clear();
    mehrfachErgebnis = null;
    lueckenOk = null;
    lueckenGenau = [];
    eingaben = [];
    eingabe.clear();
    if (index >= runde.length) return;
    if (Vorlesen.autoFuer(Seite.vorne)) Vorlesen().sprechen(karte.frage);
    if (widget.art == PruefArt.luecke) eingabeFokus.requestFocus();
  }

  void _bewerten(bool richtig) {
    if (widget.stand != null) {
      Wortkasten.antwort(karte, richtig);
    } else {
      Wortkasten.nurZaehlen(karte, richtig); // repeat round: statistics only
    }
    if (!richtig && !karte.kiAktiv && !falsch.contains(karte)) {
      falsch.add(karte);
    }
  }

  void _waehlen(String option) {
    if (ausgewertet) return;
    setState(() => gewaehlt = option);
    _bewerten(option == auswahl[karte]!.richtig);
  }

  void _ankreuzen(String option, bool an) {
    if (ausgewertet) return;
    setState(() => an ? angekreuzt.add(option) : angekreuzt.remove(option));
  }

  /// Multiple choice: right only if all right options and no wrong one are
  /// ticked.
  void _mehrfachPruefen() {
    if (ausgewertet || angekreuzt.isEmpty) return;
    final e = mehrfachPruefen(mehrfach[karte]!, angekreuzt);
    setState(() => mehrfachErgebnis = e);
    _bewerten(e.richtig);
  }

  /// One gap typed: on to the next, after the last one check them all.
  void _lueckeEingeben() {
    if (ausgewertet || eingabe.text.trim().isEmpty) return;
    final l = luecken[karte]!;
    setState(() {
      eingaben.add(eingabe.text.trim());
      eingabe.clear();
    });
    if (eingaben.length < l.luecken.length) {
      eingabeFokus.requestFocus();
      return;
    }
    final ok = [
      for (var i = 0; i < l.luecken.length; i++)
        lueckeRichtig(eingaben[i], l.luecken[i])
    ];
    setState(() {
      lueckenOk = ok;
      // accepted with small slips (learning aid): still show the spelling
      lueckenGenau = [
        for (var i = 0; i < l.luecken.length; i++)
          lueckeGenau(eingaben[i], l.luecken[i])
      ];
    });
    _bewerten(ok.every((x) => x));
  }

  /// The "Weiter" button: scrolled into view once the answer is shown (long
  /// answers push it below the edge) and focused, so Enter goes on.
  final _weiterKey = GlobalKey();
  bool _gerollt = false;

  Future<void> _weiter() async {
    _gerollt = false;
    if (karte.kiAktiv && !kiErkannt.contains(karte)) {
      await KiHinweis.achtungZeigen(context, karte);
      if (!mounted) return;
    }
    if (index + 1 < runde.length) {
      setState(() {
        index++;
        _neueKarte();
      });
      return;
    }
    final richtig =
        runde.where((w) => !w.kiAktiv && !falsch.contains(w)).toList();
    Navigator.of(context).pushReplacement(MaterialPageRoute(
      builder: (context) => ErgebnisSeite(
        richtig: richtig,
        zumUeben: falsch,
        stand: widget.stand,
        geprueft: true,
        nochmal: () => PruefenPage(
          art: widget.art,
          karten: [...falsch],
          alle: widget.alle,
        ),
        naechsteRunde: widget.stand == null
            ? null
            : () => PruefenPage(
                art: widget.art,
                karten: widget.karten,
                alle: widget.alle,
                stand: widget.stand),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final titel =
        widget.art == PruefArt.auswahl ? "Antwort wählen" : "Wort einsetzen";
    if (!geladen) {
      return Scaffold(
          appBar: AppBar(title: Text(titel)),
          body: const Center(child: CircularProgressIndicator()));
    }
    if (ausgewertet && !_gerollt) {
      _gerollt = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final c = _weiterKey.currentContext;
        if (c != null && c.mounted) {
          Scrollable.ensureVisible(c,
              duration: const Duration(milliseconds: 200), alignment: 1);
        }
      });
    }
    if (runde.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(titel)),
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            widget.art == PruefArt.auswahl
                ? "Für diese Karten gibt es noch keine Auswahl – dafür braucht "
                    "die Liste mindestens drei verschiedene Antworten."
                : "In diesen Karten sind noch keine Lücken markiert.",
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(titel), actions: [
        ProbeStift(liste: probeListe, karte: karte),
        const VorlesenKnopf(),
      ]),
      body: SingleChildScrollView(
        child: Container(
          margin:
              const EdgeInsets.only(left: 10, right: 10, top: 4, bottom: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FlugBalken(
                wert: index / runde.length,
                text: "Karte ${index + 1} von ${runde.length}",
                stuecke: [
                  for (var j = 0; j < runde.length; j++)
                    j >= index + (ausgewertet ? 1 : 0)
                        ? 0
                        : (falsch.contains(runde[j]) ? 2 : 1)
                ],
              ),
              const SizedBox(height: 12),
              // the question on exercise-book paper, as in writing
              Heftpapier(
                innen: const EdgeInsets.fromLTRB(20, 26, 44, 26),
                child: Column(
                  children: [
                    MedienAnzeige(karte.medienVorne, bildHoehe: 150),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            karte.frage,
                            style: TextStyle(
                                fontSize: _frageGroesse(karte.frage),
                                fontWeight: FontWeight.bold),
                          ),
                        ),
                        IconButton(
                          tooltip: "Vorlesen",
                          icon: const Icon(Icons.volume_up),
                          onPressed: () => Vorlesen().sprechen(karte.frage),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              if (widget.art == PruefArt.auswahl) ..._auswahl(theme),
              if (widget.art == PruefArt.luecke) ..._luecke(theme),
              if (ausgewertet) ...[
                BelegZeile(karte: karte),
                const SizedBox(height: 8),
                MeldeKnopf(
                    key: ValueKey(karte),
                    karte: karte,
                    onKiErkannt: () => setState(() => kiErkannt.add(karte))),
                if (kiErkannt.contains(karte))
                  KiAufloesung(karte: karte, erkannt: true),
                const SizedBox(height: 8),
                FilledButton.icon(
                  key: _weiterKey,
                  autofocus: true,
                  style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52)),
                  onPressed: _weiter,
                  icon: const Icon(Icons.arrow_forward),
                  label: Text(index + 1 < runde.length ? "Weiter" : "Fertig",
                      style: const TextStyle(fontSize: 17)),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// Subject questions are sentences with long compound words
  /// ("Haupthimmelsrichtungen"): smaller, so no word is cut in the middle.
  double _frageGroesse(String frage) {
    final laengstes = frage
        .split(RegExp(r'\s+'))
        .fold<int>(0, (m, w) => w.length > m ? w.length : m);
    if (laengstes >= 18) return 18;
    if (laengstes >= 13 || frage.length > 60) return 21;
    return 26;
  }

  Widget _richtig(String text) => Text(text,
      textAlign: TextAlign.center,
      style: TextStyle(
          color: Colors.green[800], fontWeight: FontWeight.bold, fontSize: 20));

  Widget _nochNicht(String text) => Text(text,
      style: TextStyle(
          color: Colors.orange[800],
          fontWeight: FontWeight.bold,
          fontSize: 18));

  List<Widget> _mehrfach(ThemeData theme) {
    final m = mehrfach[karte]!;
    final e = mehrfachErgebnis;
    Color? farbe(String o) {
      if (e == null) return null;
      if (e.fehlend.contains(o)) return Colors.orange.withValues(alpha: 0.3);
      if (e.zuViel.contains(o)) return Colors.red.withValues(alpha: 0.25);
      if (m.richtig.contains(o)) return Colors.green.withValues(alpha: 0.25);
      return null;
    }

    String? hinweis(String o) {
      if (e == null) return null;
      if (e.fehlend.contains(o)) return 'fehlt';
      if (e.zuViel.contains(o)) return 'falsch';
      return null;
    }

    return [
      Text('Kreuze alle richtigen an.',
          style: theme.textTheme.bodyMedium, textAlign: TextAlign.center),
      const SizedBox(height: 8),
      ..._optionen(m.optionen, [
        for (final o in m.optionen)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Material(
              color: farbe(o) ?? Colors.transparent,
              shape: RoundedRectangleBorder(
                  side: BorderSide(color: theme.colorScheme.outline),
                  borderRadius: BorderRadius.circular(20)),
              clipBehavior: Clip.antiAlias,
              child: CheckboxListTile(
                value: angekreuzt.contains(o),
                onChanged:
                    ausgewertet ? null : (v) => _ankreuzen(o, v ?? false),
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(o,
                    style: TextStyle(
                        fontSize: 18, color: theme.colorScheme.onSurface)),
                secondary: hinweis(o) == null
                    ? null
                    : Text(hinweis(o)!,
                        style: const TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
          ),
      ]),
      if (e == null)
        FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          onPressed: angekreuzt.isEmpty ? null : _mehrfachPruefen,
          icon: const Icon(Icons.check),
          label: const Text('Prüfen', style: TextStyle(fontSize: 17)),
        )
      else if (e.richtig)
        _richtig(Darstellung.text('Richtig! 😊👏', 'Richtig.'))
      else ...[
        _nochNicht('Noch nicht ganz.'),
        if (e.fehlend.isNotEmpty)
          Text('Das fehlt: ${e.fehlend.join(', ')}',
              style: theme.textTheme.bodyLarge),
        if (e.zuViel.isNotEmpty)
          Text('Das war zu viel: ${e.zuViel.join(', ')}',
              style: theme.textTheme.bodyLarge),
      ],
    ];
  }

  /// On a tablet short answers stand in pairs side by side.
  List<Widget> _optionen(List<String> optionen, List<Widget> knoepfe) =>
      Breite.istTablet(context) &&
              optionen.length > 2 &&
              optionen.every((o) => o.length <= 40 && !o.contains('\n'))
          ? [Paare(children: knoepfe)]
          : knoepfe;

  List<Widget> _auswahl(ThemeData theme) {
    if (karte.mehrfach) return _mehrfach(theme);
    final a = auswahl[karte]!;
    final voll = karte.antwortText;
    return [
      ..._optionen(a.optionen, [
        for (final o in a.optionen)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                // after answering the buttons are locked but must stay readable
                disabledForegroundColor: theme.colorScheme.onSurface,
                minimumSize: const Size.fromHeight(56),
                alignment: Alignment.centerLeft,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                backgroundColor: !ausgewertet
                    ? null
                    : o == a.richtig
                        ? Colors.green.withValues(alpha: 0.25)
                        : (o == gewaehlt
                            ? Colors.red.withValues(alpha: 0.25)
                            : null),
              ),
              onPressed: ausgewertet ? null : () => _waehlen(o),
              child: Text(o, style: const TextStyle(fontSize: 18)),
            ),
          ),
      ]),
      if (ausgewertet)
        gewaehlt == a.richtig
            ? _richtig(Darstellung.text("Richtig! 😊👏", "Richtig."))
            : _nochNicht("Noch nicht ganz – richtig ist: ${a.richtig}"),
      // yes/no: the full answer explains why
      if (ausgewertet && (a.richtig == 'Ja' || a.richtig == 'Nein'))
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(voll, style: theme.textTheme.bodyLarge),
        ),
    ];
  }

  List<Widget> _luecke(ThemeData theme) {
    final l = luecken[karte]!;
    final n = l.luecken.length;
    final grund = TextStyle(
        fontSize: 22, height: 1.5, color: theme.colorScheme.onSurface);
    final spans = <TextSpan>[];
    for (var i = 0; i < n; i++) {
      spans.add(TextSpan(text: l.teile[i]));
      if (lueckenOk != null) {
        spans.add(TextSpan(
            text: l.luecken[i],
            style: TextStyle(
                fontWeight: FontWeight.bold,
                color:
                    lueckenOk![i] ? Colors.green[700] : Colors.orange[800])));
      } else if (i < eingaben.length) {
        spans.add(TextSpan(
            text: eingaben[i],
            style: const TextStyle(fontWeight: FontWeight.bold)));
      } else {
        // the gap to type now is marked
        spans.add(TextSpan(
            text: n > 1 ? " ___${i + 1}___ " : " ______ ",
            style: TextStyle(
                fontWeight: FontWeight.bold,
                color: i == eingaben.length ? fliegerOrange : null)));
      }
    }
    spans.add(TextSpan(text: l.teile.last));

    final rueckmeldung = <Widget>[];
    if (lueckenOk != null) {
      if (lueckenOk!.every((x) => x) && lueckenGenau.every((x) => x)) {
        rueckmeldung
            .add(_richtig(Darstellung.text("Richtig! 😊👏", "Richtig.")));
      }
      for (var i = 0; i < n; i++) {
        if (!lueckenOk![i]) {
          rueckmeldung.add(_nochNicht("Noch nicht ganz – so schreibt man es:"));
          rueckmeldung.add(Text(l.luecken[i],
              style:
                  const TextStyle(fontSize: 26, fontWeight: FontWeight.bold)));
          rueckmeldung.add(Text("Du hast geschrieben: ${eingaben[i]}",
              style: theme.textTheme.bodyMedium));
        } else if (!lueckenGenau[i]) {
          rueckmeldung
              .add(_richtig(Darstellung.text("Richtig! 👍", "Richtig.")));
          rueckmeldung.add(Text("So schreibt man es genau: ${l.luecken[i]}",
              style: const TextStyle(fontSize: 18)));
        }
        rueckmeldung.add(const SizedBox(height: 6));
      }
    }

    return [
      RichText(text: TextSpan(style: grund, children: spans)),
      const SizedBox(height: 16),
      ...rueckmeldung,
      if (!ausgewertet)
        Row(
          children: [
            Expanded(
              child: TextFormField(
                controller: eingabe,
                focusNode: eingabeFokus,
                autofocus: true,
                onFieldSubmitted: (_) => _lueckeEingeben(),
                // the phone must not correct the spelling for the child
                autocorrect: false,
                enableSuggestions: false,
                spellCheckConfiguration:
                    const SpellCheckConfiguration.disabled(),
                smartQuotesType: SmartQuotesType.disabled,
                smartDashesType: SmartDashesType.disabled,
                textCapitalization: TextCapitalization.none,
                decoration: InputDecoration(
                    labelText: n > 1
                        ? "Lücke ${eingaben.length + 1} von $n"
                        : "Lücke"),
              ),
            ),
            IconButton(
              tooltip: "Prüfen",
              onPressed: _lueckeEingeben,
              icon: const Icon(Icons.send),
            ),
          ],
        ),
    ];
  }
}
