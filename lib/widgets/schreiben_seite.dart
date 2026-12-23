import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:heftpilot/widgets/von_vorn.dart';
import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/daten/inhalt.dart';
import 'package:heftpilot/widgets/probe_stift.dart';
import 'package:heftpilot/daten/listenstand.dart';
import 'package:heftpilot/utilities/darstellung.dart';
import 'package:heftpilot/utilities/lernhilfe.dart';
import 'package:heftpilot/utilities/nutzung.dart';
import 'package:heftpilot/utilities/vorlesen.dart';
import 'package:heftpilot/utilities/wortkasten.dart';
import 'package:heftpilot/widgets/antwort_chips.dart';
import 'package:heftpilot/widgets/deko.dart';
import 'package:heftpilot/widgets/ergebnis_seite.dart';
import 'package:heftpilot/widgets/karteikarten_seite.dart';
import 'package:heftpilot/widgets/medien_anzeige.dart';
import 'package:heftpilot/widgets/beleg_zeile.dart';
import 'package:heftpilot/widgets/melde_knopf.dart';

/// State of a writing round, kept per chapter so an interrupted round goes
/// on with the same cards, the same order and the same counts. Cards are
/// named by their stable keys, positions refer to [karten].
class SchreibStand {
  final List<Karte> karten;
  final List<int> offen;
  final List<int> falsch;

  /// First answer already in the learning progress.
  final List<int> bewertet;

  const SchreibStand(this.karten, this.offen, this.falsch, this.bewertet);

  String alsText() => jsonEncode({
        'karten': [for (final k in karten) k.lernSchluessel],
        'offen': offen,
        'falsch': falsch,
        'bewertet': bewertet,
      });

  /// Reads a saved round against the cards it was started with. Null (start
  /// anew) when it cannot be read, nothing is open any more, or an open card
  /// is gone; cards already done that are gone make the round shorter.
  static SchreibStand? lesen(String? text, List<Karte> vorhanden) {
    if (text == null) return null;
    try {
      final d = jsonDecode(text) as Map<String, dynamic>;
      final schluessel = (d['karten'] as List).cast<String>();
      final offen = (d['offen'] as List).cast<int>();
      final falsch = (d['falsch'] as List).cast<int>();
      final bewertet = (d['bewertet'] as List).cast<int>();
      if (offen.isEmpty) return null;

      final frei = [...vorhanden];
      final gefunden = <Karte?>[];
      for (final s in schluessel) {
        final i = frei.indexWhere((k) => k.lernSchluessel == s);
        gefunden.add(i < 0 ? null : frei.removeAt(i));
      }
      if (offen
          .any((i) => i < 0 || i >= gefunden.length || gefunden[i] == null)) {
        return null;
      }
      // drop cards that are gone, renumber the rest
      final neu = <int, int>{};
      final karten = <Karte>[];
      for (var i = 0; i < gefunden.length; i++) {
        if (gefunden[i] != null) {
          neu[i] = karten.length;
          karten.add(gefunden[i]!);
        }
      }
      List<int> umrechnen(List<int> l) => [
            for (final i in l)
              if (neu.containsKey(i)) neu[i]!
          ];
      return SchreibStand(
          karten, umrechnen(offen), umrechnen(falsch), umrechnen(bewertet));
    } catch (_) {
      return null;
    }
  }
}

enum _Phase {
  /// waiting for the answer
  eingabe,

  /// praised, the next card follows by itself
  richtig,

  /// wrong: look at the right spelling
  aufgedeckt,

  /// covered: write it from memory
  zugedeckt,

  /// right from memory, the next card follows by itself
  gutGemerkt,
}

/// Checked exercise: the child sees the question and types the answer.
/// After a mistake: look – cover – write – compare.
class SchreibenSeite extends StatefulWidget {
  final List<Karte> karten;

  /// List for learning progress, rounds and stamps; null for the practice
  /// cards.
  final Listenstand? stand;

  /// Part the exercise was started from.
  final TeilAnsicht? teil;

  const SchreibenSeite(
      {super.key, required this.karten, this.stand, this.teil});

  @override
  State<SchreibenSeite> createState() => _SchreibenSeiteState();
}

class _SchreibenSeiteState extends State<SchreibenSeite>
    with ProbeAbbau<SchreibenSeite> {
  @override
  Liste? get probeListe => widget.stand?.liste;

  final Set<Karte> _nurGezaehlt = {};
  final _uhr = Nutzungsuhr(Nutzung.schreiben);
  List<Karte>? runde;
  List<Karte> offen = [];
  List<Karte> falsch = [];
  Set<Karte> bewertet = {};

  // the card on top
  _Phase phase = _Phase.eingabe;
  final Set<int> geschafft = {}; // meanings written (without the aid)
  String eingegeben = '';
  String? naechste; // spelling closest to the input
  bool alleZeigen = false;
  bool fastRichtig = false;
  String auchMoeglichText = '';
  bool kommtWieder = false;

  /// Written from memory once: the label then asks to look again.
  bool schonZugedeckt = false;
  Timer? _weiterNach;

  final eingabe = TextEditingController();
  final fokus = FocusNode();
  ScaffoldMessengerState? _meldungen;

  String? get _rundenSchluessel => widget.stand?.rundenSchluessel(widget.teil);

  Karte get karte => offen.first;

  @override
  void initState() {
    super.initState();
    Vorlesen.aufwaermen();
    WidgetsBinding.instance.addPostFrameCallback((_) => _starten());
  }

  @override
  void dispose() {
    _uhr.ende();
    _weiterNach?.cancel();
    _meldungen?.hideCurrentSnackBar();
    eingabe.dispose();
    fokus.dispose();
    super.dispose();
  }

  Future<void> _starten() async {
    final schluessel = _rundenSchluessel;
    final gemerkt = schluessel == null
        ? null
        : SchreibStand.lesen(
            await Ablage.rundeLesen(schluessel), widget.karten);
    if (!mounted) return;
    if (gemerkt != null) {
      final k = gemerkt.karten;
      setState(() {
        runde = k;
        offen = [for (final i in gemerkt.offen) k[i]];
        falsch = [for (final i in gemerkt.falsch) k[i]];
        bewertet = {for (final i in gemerkt.bewertet) k[i]};
      });
      _meldungen = ScaffoldMessenger.of(context);
      _meldungen!.showSnackBar(SnackBar(
        duration: const Duration(seconds: 6),
        content: Text('Weiter bei Karte ${_erledigt + 1} von ${k.length}'),
        action: SnackBarAction(label: 'Von vorn', onPressed: _vonVorn),
      ));
    } else {
      _neueRunde();
    }
    _karteZeigen();
  }

  void _neueRunde() {
    final r = Wortkasten.videoZuerst(widget.stand != null
        ? Wortkasten.runde(widget.karten)
        : ([...widget.karten]..shuffle()));
    setState(() {
      runde = r;
      offen = [...r];
      falsch = [];
      bewertet = {};
    });
  }

  /// Forgets the saved round and starts a new one.
  Future<void> _vonVorn() async {
    final schluessel = _rundenSchluessel;
    if (schluessel != null) await Ablage.rundeSetzen(schluessel, null);
    _weiterNach?.cancel();
    _neueRunde();
    _karteZeigen();
  }

  int get _erledigt => (runde?.length ?? 0) - offen.toSet().length;

  Future<void> _merken() async {
    final schluessel = _rundenSchluessel;
    final r = runde;
    if (schluessel == null || r == null) return;
    if (offen.isEmpty) {
      await Ablage.rundeSetzen(schluessel, null);
      return;
    }
    await Ablage.rundeSetzen(
        schluessel,
        SchreibStand(
            r,
            [for (final k in offen) r.indexOf(k)],
            [for (final k in falsch) r.indexOf(k)],
            [for (final k in bewertet) r.indexOf(k)]).alsText());
  }

  /// Shows the card on top (or the result when the round is done).
  void _karteZeigen({bool gleicheKarte = false}) {
    if (offen.isEmpty) {
      _ende();
      return;
    }
    setState(() {
      phase = _Phase.eingabe;
      if (!gleicheKarte) geschafft.clear();
      eingegeben = '';
      naechste = null;
      alleZeigen = false;
      fastRichtig = false;
      auchMoeglichText = '';
      schonZugedeckt = false;
      eingabe.clear();
    });
    _merken();
    if (Vorlesen.autoFuer(Seite.vorne)) Vorlesen().sprechen(karte.frage);
    _fokus();
  }

  /// Cursor into the field once it is enabled again.
  void _fokus() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) fokus.requestFocus();
      });

  /// Meanings of the card still asked for: all with the learning aid,
  /// otherwise those not written yet.
  List<int> get _benoetigt => [
        for (var i = 0; i < karte.antworten.length; i++)
          if (Lernhilfe.aktiv || !geschafft.contains(i)) i
      ];

  /// Answers of other cards with the same question, among the cards the
  /// exercise was started with.
  List<String> get _andere => auchMoeglich(karte, widget.karten);

  void _bewerten(bool richtig) {
    final k = karte;
    if (widget.stand == null) {
      // repeat round: only the first answer to a card counts, in the
      // statistics only
      if (_nurGezaehlt.add(k)) Wortkasten.nurZaehlen(k, richtig);
      return;
    }
    if (bewertet.contains(k)) return;
    bewertet.add(k);
    Wortkasten.antwort(k, richtig);
  }

  void _pruefen() {
    switch (phase) {
      case _Phase.eingabe:
        _antwortPruefen();
      case _Phase.zugedeckt:
        _ausDemKopfPruefen();
      case _Phase.richtig || _Phase.aufgedeckt || _Phase.gutGemerkt:
        return; // nothing to check now
    }
  }

  void _antwortPruefen() {
    final text = eingabe.text.trim();
    final k = karte;
    final benoetigt = _benoetigt;
    final eigene = [for (final i in benoetigt) k.antworten[i]];
    final andere = _andere;
    final r = text.isEmpty
        ? const Pruefung(-1, false, null)
        : pruefen(text, [...eigene, ...andere]);

    if (!r.richtig) {
      _bewerten(false);
      if (!falsch.contains(k)) {
        falsch.add(k);
        offen.add(k); // once more at the end of the round
      }
      _aufdecken(text);
      _merken();
      return;
    }

    _bewerten(true); // also via another card with the same question (K5)
    final eigeneTreffer = r.index < eigene.length;
    if (eigeneTreffer) geschafft.add(benoetigt[r.index]);
    final fertig = !eigeneTreffer ||
        Lernhilfe.aktiv ||
        k.antworten.length <= 1 ||
        geschafft.length >= k.antworten.length;
    final alle = <String>{};
    final auch = <String>[];
    for (final a in [...k.antworten, ...andere]) {
      if (normalisieren(a) == normalisieren(text)) continue;
      if (alle.add(normalisieren(a))) auch.add(a);
    }
    setState(() {
      phase = _Phase.richtig;
      eingegeben = text;
      fastRichtig = !r.exakt;
      naechste = r.naechste;
      // the other meanings stay hidden while they are still asked for
      auchMoeglichText = fertig ? auch.join(' · ') : '';
    });
    _merken(); // answer K18: never rated twice after an interruption
    _weiterNach = Timer(Duration(seconds: fastRichtig ? 4 : 2), () {
      if (!mounted) return;
      if (fertig) {
        offen.removeAt(0);
        _karteZeigen();
      } else {
        _karteZeigen(gleicheKarte: true);
      }
    });
  }

  void _aufdecken(String text) {
    final eigene = [for (final i in _benoetigt) karte.antworten[i]];
    final form = text.isEmpty ? null : pruefen(text, eigene).naechste;
    setState(() {
      phase = _Phase.aufgedeckt;
      eingegeben = text;
      naechste = form;
      alleZeigen = text.isEmpty;
      eingabe.clear();
    });
    if (Vorlesen.autoFuer(Seite.hinten)) {
      Vorlesen().sprechen(form ?? karte.antworten.firstOrNull ?? '',
          seite: Seite.hinten);
    }
  }

  void _gemerkt() {
    setState(() {
      phase = _Phase.zugedeckt;
      schonZugedeckt = true;
      eingabe.clear();
    });
    _fokus();
  }

  void _ausDemKopfPruefen() {
    final text = eingabe.text.trim();
    final eigene = [for (final i in _benoetigt) karte.antworten[i]];
    final r =
        text.isEmpty ? const Pruefung(-1, false, null) : pruefen(text, eigene);
    if (!r.richtig) {
      _aufdecken(text);
      return;
    }
    setState(() {
      phase = _Phase.gutGemerkt;
      // answer K4: only when the card really comes again
      kommtWieder = offen.skip(1).contains(karte);
      eingabe.clear();
    });
    _weiterNach = Timer(const Duration(seconds: 2), () {
      if (!mounted) return;
      offen.removeAt(0);
      _karteZeigen();
    });
  }

  /// Skips without praise and without learning progress.
  void _weiter() {
    if (phase != _Phase.aufgedeckt && phase != _Phase.zugedeckt) return;
    offen.removeAt(0);
    _karteZeigen();
  }

  void _ende() {
    _meldungen?.hideCurrentSnackBar();
    final r = runde ?? [];
    final schluessel = _rundenSchluessel;
    if (schluessel != null) Ablage.rundeSetzen(schluessel, null);
    Navigator.of(context).pushReplacement(MaterialPageRoute(
      builder: (_) => ErgebnisSeite(
        richtig: [
          for (final k in r)
            if (!falsch.contains(k)) k
        ],
        zumUeben: falsch,
        stand: widget.stand,
        teil: widget.teil,
        geprueft: true,
        nochmal: () => SchreibenSeite(karten: [...falsch]),
        naechsteRunde: widget.stand == null
            ? null
            : () => SchreibenSeite(
                karten: widget.karten, stand: widget.stand, teil: widget.teil),
      ),
    ));
  }

  // ------------------------------------------------------------- display

  Widget _frage() {
    final gruen = phase == _Phase.richtig;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(19),
        border: Border.all(
            color: gruen ? Colors.green : Colors.transparent, width: 3),
      ),
      child: Heftpapier(
        innen: const EdgeInsets.fromLTRB(20, 26, 44, 26),
        child: Column(
          children: [
            MedienAnzeige(karte.medienVorne, bildHoehe: 150),
            Row(
              children: [
                Expanded(
                  child: Text(karte.frage,
                      style: const TextStyle(
                          fontSize: 24, fontWeight: FontWeight.bold)),
                ),
                IconButton(
                  tooltip: 'Vorlesen',
                  icon: const Icon(Icons.volume_up),
                  onPressed: () => Vorlesen().sprechen(karte.frage),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _rueckmeldung(ThemeData theme) {
    final gruenFett = TextStyle(
        color: Colors.green[700], fontWeight: FontWeight.bold, fontSize: 20);
    switch (phase) {
      case _Phase.eingabe:
        return const [];
      case _Phase.richtig:
        return [
          Text(
              Darstellung.text(
                  fastRichtig ? 'Richtig! 👍' : 'Richtig! 😊👏', 'Richtig.'),
              style: gruenFett),
          if (fastRichtig && naechste != null)
            Vergleich(eingabe: eingegeben, richtig: naechste!),
          if (auchMoeglichText.isNotEmpty)
            Text('Auch möglich: $auchMoeglichText'),
          MedienAnzeige(karte.medienHinten, bildHoehe: 150),
        ];
      case _Phase.gutGemerkt:
        return [
          Text('Gut gemerkt! ✍️', style: gruenFett),
          if (kommtWieder)
            const Text('Das Wort kommt am Ende der Runde nochmal.'),
        ];
      case _Phase.zugedeckt:
        return const [Text('Das Wort ist zugedeckt. Schreib es aus dem Kopf.')];
      case _Phase.aufgedeckt:
        final noch = [for (final i in _benoetigt) karte.antworten[i]];
        return [
          Text('Noch nicht ganz – so schreibt man es:',
              style: TextStyle(
                  color: Colors.orange[800],
                  fontWeight: FontWeight.bold,
                  fontSize: 18)),
          if (noch.length <= 1) ...[
            Text('Richtig wäre: „${noch.firstOrNull ?? ''}“', style: gruenFett),
            if (eingegeben.isNotEmpty && naechste != null)
              Vergleich(eingabe: eingegeben, richtig: naechste!),
          ] else if (!alleZeigen) ...[
            if (naechste != null)
              Vergleich(eingabe: eingegeben, richtig: naechste!),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => setState(() => alleZeigen = true),
                child: const Text('Alle Antworten zeigen',
                    style: TextStyle(
                        color: Colors.blue,
                        decoration: TextDecoration.underline)),
              ),
            ),
          ] else ...[
            Text('Richtig wäre:', style: gruenFett),
            AntwortChips(noch,
                maxHoehe: 80,
                onTap: (a) => Vorlesen().sprechen(a, seite: Seite.hinten)),
          ],
          MedienAnzeige(karte.medienHinten, bildHoehe: 150),
        ];
    }
  }

  String get _beschriftung => switch (phase) {
        _Phase.aufgedeckt => schonZugedeckt
            ? 'Schau es dir nochmal an, dann „Gemerkt“'
            : 'Erst anschauen, dann „Gemerkt“',
        _Phase.zugedeckt => 'Jetzt aus dem Kopf schreiben',
        _ => 'Deine Antwort',
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final r = runde;
    final appBar = AppBar(
      title: const Text('Schreiben'),
      actions: [
        ProbeStift(liste: probeListe, karte: offen.isEmpty ? null : karte),
        const VorlesenKnopf(),
        if (widget.stand != null)
          IconButton(
            tooltip: 'Von vorn',
            icon: const Icon(Icons.restart_alt),
            onPressed: () async {
              if (await vonVornBestaetigen(context, begonnen: _erledigt > 0)) {
                await _vonVorn();
              }
            },
          ),
      ],
    );
    if (r == null || offen.isEmpty) {
      return Scaffold(
          appBar: appBar,
          body: const Center(child: CircularProgressIndicator()));
    }
    final n = r.length;
    final erledigt = _erledigt;
    final gesperrt = phase != _Phase.eingabe && phase != _Phase.zugedeckt;
    final weiterAn = phase == _Phase.aufgedeckt || phase == _Phase.zugedeckt;
    return Scaffold(
      appBar: appBar,
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(10, 4, 10, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FlugBalken(
              wert: erledigt / n,
              text: 'Karte ${(erledigt + 1).clamp(1, n)} von $n',
              stuecke: [
                for (final k in r)
                  falsch.contains(k) ? 2 : (offen.contains(k) ? 0 : 1)
              ],
            ),
            const SizedBox(height: 12),
            _frage(),
            const SizedBox(height: 16),
            for (final w in _rueckmeldung(theme))
              Padding(padding: const EdgeInsets.only(bottom: 8), child: w),
            // the answer stays on screen until the child goes on
            if (phase == _Phase.aufgedeckt) ...[
              BelegZeile(karte: karte),
              MeldeKnopf(key: ValueKey(karte), karte: karte),
            ],
            Row(
              children: [
                if (weiterAn)
                  IconButton(
                    tooltip: 'Weiter',
                    icon: const Icon(Icons.skip_next),
                    onPressed: _weiter,
                  ),
                Expanded(
                  child: TextField(
                    controller: eingabe,
                    focusNode: fokus,
                    autofocus: true,
                    enabled: !gesperrt,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) {
                      _pruefen();
                      if (phase == _Phase.eingabe ||
                          phase == _Phase.zugedeckt) {
                        fokus.requestFocus();
                      }
                    },
                    onChanged: (_) {
                      Eingabe.jetzt();
                      _meldungen?.hideCurrentSnackBar();
                    },
                    // the phone must not correct the spelling for the child
                    autocorrect: false,
                    enableSuggestions: false,
                    spellCheckConfiguration:
                        const SpellCheckConfiguration.disabled(),
                    smartQuotesType: SmartQuotesType.disabled,
                    smartDashesType: SmartDashesType.disabled,
                    textCapitalization: TextCapitalization.none,
                    decoration: InputDecoration(
                      labelText: _beschriftung,
                      // the long hints after a mistake fit only small,
                      // next to the "Weiter" button
                      floatingLabelBehavior: phase == _Phase.aufgedeckt
                          ? FloatingLabelBehavior.always
                          : FloatingLabelBehavior.auto,
                    ),
                  ),
                ),
                ListenableBuilder(
                  listenable: eingabe,
                  builder: (context, _) => IconButton(
                    // an empty field counts as "don't know" and shows the answer
                    tooltip: eingabe.text.isEmpty ? 'Lösung zeigen' : 'Prüfen',
                    icon: const Icon(Icons.send),
                    onPressed: gesperrt ? null : _pruefen,
                  ),
                ),
              ],
            ),
            if (phase == _Phase.aufgedeckt) ...[
              const SizedBox(height: 12),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52)),
                onPressed: _gemerkt,
                icon: const Icon(Icons.visibility_off),
                label: const Text('Gemerkt – jetzt aus dem Kopf',
                    style: TextStyle(fontSize: 17)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Input and right spelling letter by letter, one above the other;
/// differences on yellow and bold, missing letters as "_". Differences only
/// in upper/lower case are not marked.
class Vergleich extends StatelessWidget {
  final String eingabe;
  final String richtig;
  const Vergleich({super.key, required this.eingabe, required this.richtig});

  @override
  Widget build(BuildContext context) {
    final zeichen =
        vergleichen(ohneSatzzeichen(eingabe), ohneSatzzeichen(richtig));
    final grund = Theme.of(context).colorScheme.onSurface;
    const gelb = Color(0xFFFDE68A);
    Widget zelle(String? c, bool anders, {bool unten = false}) => Container(
          width: 24,
          alignment: Alignment.center,
          color: anders ? gelb : null,
          child: Text(
            c ?? (unten ? ' ' : '_'),
            style: TextStyle(
              fontSize: 22,
              fontWeight: anders ? FontWeight.bold : FontWeight.normal,
              color: anders
                  ? (unten ? const Color(0xFF166534) : Colors.black)
                  : grund,
            ),
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Du hast geschrieben:'),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [for (final z in zeichen) zelle(z.ist, !z.gleich)]),
              const SizedBox(height: 2),
              const Text('So schreibt man es:'),
              Row(children: [
                for (final z in zeichen) zelle(z.soll, !z.gleich, unten: true)
              ]),
            ],
          ),
        ),
        Row(
          children: [
            TextButton.icon(
              onPressed: () =>
                  Vorlesen().sprechen(richtig, seite: Seite.hinten),
              icon: const Icon(Icons.volume_up),
              label: const Text('Vorlesen'),
            ),
            TextButton.icon(
              onPressed: () => Vorlesen().buchstabieren(richtig),
              icon: const Icon(Icons.abc),
              label: const Text('Buchstabieren'),
            ),
          ],
        ),
      ],
    );
  }
}
