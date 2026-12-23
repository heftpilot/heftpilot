import 'dart:math';

import 'package:flutter/material.dart';
import 'package:heftpilot/daten/inhalt.dart';
import 'package:heftpilot/widgets/probe_stift.dart';
import 'package:heftpilot/daten/listenstand.dart';
import 'package:heftpilot/utilities/darstellung.dart';
import 'package:heftpilot/utilities/lernhilfe.dart';
import 'package:heftpilot/utilities/meldungen.dart';
import 'package:heftpilot/utilities/nutzung.dart';
import 'package:heftpilot/utilities/vorlesen.dart';
import 'package:heftpilot/utilities/wortkasten.dart';
import 'package:heftpilot/widgets/deko.dart';
import 'package:heftpilot/widgets/ergebnis_seite.dart';
import 'package:heftpilot/widgets/heute_dran.dart';
import 'package:heftpilot/widgets/karteikarte.dart';
import 'package:heftpilot/widgets/beleg_zeile.dart';
import 'package:heftpilot/widgets/melde_knopf.dart';

/// Answers of other cards with the same question ("sie" → she / they),
/// searched among [karten], in their order. Only vocabulary cards (those
/// with a direction) share meanings, split at commas: "ihnen, sie". Any other
/// card only matches a card whose question is literally the same, as a comma
/// there is just punctuation ("Maßstab 1 : 50 000, auf der Karte 4 cm …").
/// Cards and writing both use this, so the two always agree.
List<String> auchMoeglich(Karte karte, List<Karte> karten) => [
      for (final k in karten)
        if (!identical(k, karte) && _gleich(k, karte)) ...k.antworten
    ];

bool _gleich(Karte a, Karte b) => a.richtung != null && b.richtung != null
    ? gleicheFrage(a.frage, b.frage)
    : normalisieren(a.frage) == normalisieren(b.frage);

/// Learning, not testing: the child turns the card over and says itself
/// whether it knew the answer. No stamp; "weiß ich" brings a card at most
/// to "gekonnt".
class KarteikartenSeite extends StatefulWidget {
  final List<Karte> karten;

  /// List for learning progress and rounds; null for the practice cards.
  final Listenstand? stand;

  /// Part the exercise was started from.
  final TeilAnsicht? teil;

  const KarteikartenSeite(
      {super.key, required this.karten, this.stand, this.teil});

  @override
  State<KarteikartenSeite> createState() => _KarteikartenSeiteState();
}

class _KarteikartenSeiteState extends State<KarteikartenSeite>
    with ProbeAbbau<KarteikartenSeite> {
  @override
  Liste? get probeListe => widget.stand?.liste;

  final Set<Karte> _nurGezaehlt = {};
  List<Karte>? runde;
  final Map<Karte, String> moeglich = {};
  final List<Karte> zumUeben = [];
  int index = 0;
  final _uhr = Nutzungsuhr(Nutzung.karteikarten);

  /// The top card was turned to the answer at least once.
  bool umgedreht = false;
  String hinweis = '';

  /// Cards with a deliberately wrong answer the child found by tapping
  /// "Hier stimmt was nicht"; [_weiterBusy] while a note is shown.
  final Set<Karte> kiErkannt = {};
  bool _weiterBusy = false;

  @override
  void dispose() {
    _uhr.ende();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    Vorlesen.aufwaermen();
    final r = Wortkasten.videoZuerst(widget.stand != null
        ? Wortkasten.runde(widget.karten)
        : ([...widget.karten]..shuffle()));
    for (final k in r) {
      moeglich[k] = auchMoeglich(k, widget.karten).join(' · ');
    }
    runde = r;
    if (r.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _ende());
    } else {
      _frageVorlesen();
      _kiDazu();
    }
  }

  /// Mixes in cards with a deliberately wrong answer (never the first card,
  /// never counted) and tells the child once that they exist.
  Future<void> _kiDazu() async {
    final ki = await Meldungen.kiKartenFuer(widget.stand?.liste);
    if (!mounted) return;
    final r = runde;
    if (r != null && ki.isNotEmpty) {
      setState(() {
        for (final k in ki) {
          final von = min(index + 1, r.length);
          r.insert(von + Random().nextInt(r.length - von + 1), k);
        }
      });
    }
    if (mounted) await KiHinweis.einmalSagen(context);
  }

  Karte? get oben {
    final r = runde;
    return r != null && index < r.length ? r[index] : null;
  }

  void _frageVorlesen() {
    final k = oben;
    if (k != null && Vorlesen.autoFuer(Seite.vorne)) {
      Vorlesen().sprechen(k.frage);
    }
  }

  void _gedreht(bool antwort) {
    final k = oben;
    if (k == null) return;
    if (antwort) {
      setState(() => umgedreht = true);
      if (Vorlesen.autoFuer(Seite.hinten)) {
        Vorlesen().sprechen(k.antworten.join(', '), seite: Seite.hinten);
      }
    } else if (Vorlesen.autoFuer(Seite.vorne)) {
      Vorlesen().sprechen(k.frage);
    }
  }

  void _gezogen(int richtung) {
    setState(() {
      hinweis = switch (richtung) {
        1 => umgedreht
            ? Darstellung.text('Weiß ich! 😊👏', 'Gewusst')
            : Darstellung.text('Erst umdrehen 🔄', 'Erst umdrehen'),
        -1 => Darstellung.text('Muss ich noch üben 💪', 'Noch üben'),
        _ => '',
      };
    });
  }

  Future<void> _bewerten(bool weissIch) async {
    final k = oben;
    if (k == null || _weiterBusy) return;
    if (k.kiAktiv && !kiErkannt.contains(k)) {
      _weiterBusy = true;
      await KiHinweis.achtungZeigen(context, k);
      _weiterBusy = false;
      if (!mounted) return;
    }
    if (!weissIch && !k.kiAktiv && !zumUeben.contains(k)) {
      zumUeben.add(k);
    }
    if (widget.stand == null) {
      // repeat round: counts in the statistics only
      if (_nurGezaehlt.add(k)) Wortkasten.nurZaehlen(k, weissIch);
    } else {
      weissIch
          ? Wortkasten.antwort(k, true, bisFach: Wortkasten.bisFachKarteikarten)
          // answer K3: one box down at most
          : Wortkasten.antwort(k, false, sanft: true);
    }
    setState(() {
      index++;
      umgedreht = false;
      hinweis = '';
    });
    if (oben == null) {
      _ende();
    } else {
      _frageVorlesen();
    }
  }

  void _ende() {
    final r = runde ?? [];
    Navigator.of(context).pushReplacement(MaterialPageRoute(
      builder: (_) => ErgebnisSeite(
        richtig: [
          for (final k in r)
            if (!k.kiAktiv && !zumUeben.contains(k)) k
        ],
        zumUeben: zumUeben,
        stand: widget.stand,
        teil: widget.teil,
        geprueft: false,
        nochmal: () => KarteikartenSeite(karten: [...zumUeben]),
        pruefen: widget.stand == null
            ? null
            : () => pruefrundeNachKarten(widget.stand!),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final r = runde;
    final k = oben;
    // jump straight to the checked exercises of this list
    final pruefSeite =
        widget.stand == null ? null : pruefrundeNachKarten(widget.stand!);
    final appBar = AppBar(title: const Text('Karteikarten'), actions: [
      if (pruefSeite != null)
        TextButton.icon(
          key: const ValueKey('gleich-pruefen'),
          onPressed: () => Navigator.of(context)
              .pushReplacement(MaterialPageRoute(builder: (_) => pruefSeite)),
          icon: const Icon(Icons.checklist),
          label: const Text('Prüfen'),
        ),
      ProbeStift(liste: probeListe, karte: oben),
      const VorlesenKnopf(),
    ]);
    if (r == null || k == null) {
      return Scaffold(
          appBar: appBar,
          body: const Center(child: CircularProgressIndicator()));
    }
    final n = r.length;
    final i = (index + 1).clamp(1, n);
    final naechste = index + 1 < n ? r[index + 1] : null;
    return Scaffold(
      appBar: appBar,
      body: SafeArea(
        child: Column(
          children: [
            FlugBalken(
              wert: index / n,
              text: 'Karte $i von $n',
              stuecke: [
                for (var j = 0; j < n; j++)
                  j >= index ? 0 : (zumUeben.contains(r[j]) ? 2 : 1)
              ],
            ),
            SizedBox(
              height: 30,
              child: Center(
                  child: Text(hinweis, style: const TextStyle(fontSize: 18))),
            ),
            Expanded(
              child: Center(
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    if (naechste != null)
                      IgnorePointer(
                        child: Transform.translate(
                          offset: const Offset(0, 8),
                          child: Opacity(
                            opacity: 0.6,
                            child: Karteikarte(
                              key: ValueKey(('unten', index + 1)),
                              karte: naechste,
                              auchMoeglich: '',
                              onGedreht: (_) {},
                              onZiehen: (_) {},
                              onGeworfen: (_) {},
                              rechtsErlaubt: false,
                            ),
                          ),
                        ),
                      ),
                    Karteikarte(
                      key: ValueKey(('oben', index)),
                      karte: k,
                      auchMoeglich: moeglich[k] ?? '',
                      onGedreht: _gedreht,
                      onZiehen: _gezogen,
                      onGeworfen: _bewerten,
                      rechtsErlaubt: umgedreht,
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(
                umgedreht
                    ? 'Wusstest du es? Die Karte lässt sich noch einmal umdrehen.'
                    : 'Karte antippen zum Umdrehen',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            if (umgedreht)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(children: [
                  BelegZeile(karte: k),
                  MeldeKnopf(
                      key: ValueKey(('melden', index)),
                      karte: k,
                      onKiErkannt: () => setState(() => kiErkannt.add(k))),
                  if (kiErkannt.contains(k))
                    KiAufloesung(karte: k, erkannt: true),
                ]),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(56),
                          backgroundColor: fliegerOrange),
                      onPressed: () => _bewerten(false),
                      icon: const Icon(Icons.replay),
                      label: const Text('Noch üben',
                          style: TextStyle(fontSize: 17)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(56),
                          backgroundColor: const Color(0xFF16A34A)),
                      onPressed: umgedreht ? () => _bewerten(true) : null,
                      icon: const Icon(Icons.check),
                      label: const Text('Weiß ich',
                          style: TextStyle(fontSize: 17)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
