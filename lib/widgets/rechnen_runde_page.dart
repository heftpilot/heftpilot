import 'dart:convert';

import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:heftpilot/widgets/von_vorn.dart';
import 'package:heftpilot/utilities/darstellung.dart';
import 'package:heftpilot/utilities/nutzung.dart';
import 'package:heftpilot/utilities/rechnen.dart';
import 'package:heftpilot/utilities/reise.dart';
import 'package:heftpilot/utilities/vorlesen.dart';
import 'package:heftpilot/widgets/deko.dart';
import 'package:heftpilot/widgets/stempel_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One round of mental arithmetic with a large number pad.
class RechnenRundePage extends StatefulWidget {
  final Bereich bereich;
  final int? reihe;
  const RechnenRundePage({super.key, required this.bereich, this.reihe});

  @override
  State<RechnenRundePage> createState() => _RechnenRundePageState();
}

class _RechnenRundePageState extends State<RechnenRundePage> {
  late List<Aufgabe> alle = Rechnen.runde(widget.bereich, reihe: widget.reihe);
  late List<Aufgabe> offen = [...alle];
  final Set<Aufgabe> falsch = {};
  final _uhr = Nutzungsuhr(Nutzung.rechnen);

  /// Progress of an interrupted round, per area (and times-table row).
  String get _speicherKey =>
      'rechnen:${Rechnen.kapitel(widget.bereich, widget.reihe)}';

  @override
  void initState() {
    super.initState();
    _fortsetzen();
  }

  /// Picks up an interrupted round: same tasks, same position.
  Future<void> _fortsetzen() async {
    final prefs = await SharedPreferences.getInstance();
    final text = prefs.getString(_speicherKey);
    if (text == null || !mounted) return;
    try {
      final stand = jsonDecode(text) as Map<String, dynamic>;
      final gespeichert = (stand['alle'] as List)
          .map((j) => Aufgabe.fromJson(Map<String, dynamic>.from(j as Map)))
          .toList();
      final offenIdx = (stand['offen'] as List).cast<int>();
      if (offenIdx.isEmpty) return;
      setState(() {
        alle = gespeichert;
        offen = [for (final i in offenIdx) gespeichert[i]];
        falsch
          ..clear()
          ..addAll([for (final i in (stand['falsch'] as List).cast<int>()) gespeichert[i]]);
      });
      if (mounted) {
        _hinweis = ScaffoldMessenger.of(context);
        _hinweis!.showSnackBar(SnackBar(
          duration: const Duration(seconds: 6),
          content: Text("Weiter bei Aufgabe ${erledigt + 1} von ${alle.length}"),
          action: SnackBarAction(label: "Von vorn", onPressed: vonVorn),
        ));
      }
    } catch (_) {
      await prefs.remove(_speicherKey);
    }
  }

  Future<void> _speichern() async {
    final prefs = await SharedPreferences.getInstance();
    if (offen.isEmpty || fertig) {
      await prefs.remove(_speicherKey);
      return;
    }
    await prefs.setString(
        _speicherKey,
        jsonEncode({
          'alle': alle.map((a) => a.toJson()).toList(),
          'offen': offen.map((a) => alle.indexOf(a)).toList(),
          'falsch': falsch.map((a) => alle.indexOf(a)).toList(),
        }));
  }

  /// "Von vorn": new tasks, saved progress forgotten.
  Future<void> vonVorn() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_speicherKey);
    setState(() {
      alle = Rechnen.runde(widget.bereich, reihe: widget.reihe);
      offen = [...alle];
      falsch.clear();
      eingabe = "";
      letzteRichtig = null;
    });
  }
  String eingabe = "";
  bool? letzteRichtig; // null: waiting for input
  bool fertig = false;
  Stempel? neuerStempel;
  ScaffoldMessengerState? _hinweis;
  final _konfetti = ConfettiController(duration: const Duration(seconds: 3));

  Aufgabe get aktuell => offen.first;

  /// Typed answer as in school: 340 000, 7 R 5.
  String get eingabeText => eingabe.contains(",")
      ? eingabe
      : eingabe
          .split("R")
          .map((t) => t.isEmpty ? "" : zahlText(int.parse(t)))
          .join(" R ");
  int get erledigt => alle.length - offen.toSet().length;
  int get richtig => erledigt - falsch.where((a) => !offen.contains(a)).length;

  @override
  void dispose() {
    _uhr.ende();
    // the "go on at task …" hint must not stay on the next page
    _hinweis?.hideCurrentSnackBar();
    _konfetti.dispose();
    super.dispose();
  }

  void taste(String t) {
    if (letzteRichtig != null) return;
    setState(() {
      if (t == "⌫") {
        if (eingabe.isNotEmpty) eingabe = eingabe.substring(0, eingabe.length - 1);
      } else if (t == ",") {
        // decimal comma: only once and only after a digit
        if (eingabe.isNotEmpty && !eingabe.contains(",")) eingabe += ",";
      } else if (t == "R") {
        // remainder: only once and only after the quotient
        if (eingabe.isNotEmpty && !eingabe.contains("R")) eingabe += "R";
      } else if (eingabe.length < 9) {
        eingabe += t;
      }
    });
  }

  Future<void> pruefen() async {
    if (eingabe.isEmpty || letzteRichtig != null) return;
    final ok = aktuell.pruefe(eingabe);
    Rechnen.merken(aktuell, richtig: ok && !falsch.contains(aktuell));
    setState(() => letzteRichtig = ok);
    if (!ok) {
      falsch.add(aktuell);
      offen.add(aktuell); // comes again at the end of the round
      _speichern();
      return; // child reads the right answer, then taps "Weiter"
    }
    await Future.delayed(const Duration(milliseconds: 900));
    weiter();
  }

  void weiter() {
    offen.removeAt(0);
    setState(() {
      eingabe = "";
      letzteRichtig = null;
    });
    _speichern();
    if (offen.isEmpty) _ende();
  }

  Future<void> _ende() async {
    final ersterVersuchRichtig = alle.length - falsch.length;
    final s = await Reise.vergeben(
        Rechnen.stempelKapitel(widget.bereich, widget.reihe),
        ersterVersuchRichtig,
        alle.length);
    setState(() {
      fertig = true;
      neuerStempel = s;
    });
    if (s != null && !Darstellung.sachlich) _konfetti.play();
  }

  Widget tasten() {
    Widget knopf(String t, {Color? farbe, VoidCallback? aktion}) => Expanded(
          child: Padding(
            padding: const EdgeInsets.all(5),
            child: SizedBox(
              height: 62,
              child: FilledButton.tonal(
                style: FilledButton.styleFrom(
                  backgroundColor: farbe,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: aktion ?? () => taste(t),
                child: Text(t,
                    style: const TextStyle(
                        fontSize: 26, fontWeight: FontWeight.bold)),
              ),
            ),
          ),
        );
    return Column(
      children: [
        for (final zeile in const [
          ["1", "2", "3"],
          ["4", "5", "6"],
          ["7", "8", "9"],
        ])
          Row(children: [for (final t in zeile) knopf(t)]),
        Row(children: [
          knopf("⌫"),
          knopf("0"),
          if (aktuell.rest != null) knopf("R"),
          if (aktuell.komma > 0) knopf(","),
          knopf("✓", farbe: fliegerOrange, aktion: pruefen),
        ]),
      ],
    );
  }

  Widget uebung(BuildContext context) {
    final a = aktuell;
    final theme = Theme.of(context);
    final text = a.istText;
    return Column(
      children: [
        FlugBalken(
          wert: erledigt / alle.length,
          text: "Aufgabe ${(erledigt + 1).clamp(1, alle.length)} von "
              "${alle.length}   ✓ $richtig   ✗ ${falsch.length}",
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                Heftpapier(
                  innen: const EdgeInsets.fromLTRB(18, 18, 44, 18),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          a.frage,
                          style: TextStyle(
                              fontSize: text ? 19 : (a.anzeige != null ? 28 : 36),
                              fontWeight: FontWeight.bold,
                              height: 1.3),
                        ),
                      ),
                      IconButton(
                        tooltip: "Vorlesen",
                        icon: const Icon(Icons.volume_up),
                        onPressed: () =>
                            Vorlesen().sprechen(a.gesprochen, sprache: 'de-DE'),
                      ),
                    ],
                  ),
                ),
                if (widget.bereich == Bereich.schriftlich)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      "Rechne schriftlich im Heft und tippe nur das Ergebnis ein."
                      "${a.rest != null || a.zeichen == ':' ? " Bleibt ein Rest, tippe R und dann den Rest." : ""}",
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                const SizedBox(height: 16),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
                  decoration: BoxDecoration(
                    color: switch (letzteRichtig) {
                      true => Colors.green.withValues(alpha: 0.35),
                      false => Colors.orange.withValues(alpha: 0.3),
                      null => theme.colorScheme.surfaceContainerLow,
                    },
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    "${eingabe.isEmpty ? "?" : eingabeText}"
                    "${a.einheit != null ? " ${a.einheit}" : ""}",
                    style: const TextStyle(
                        fontSize: 34, fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(height: 10),
                if (letzteRichtig == true)
                  Text("Richtig! 😊",
                      style: TextStyle(
                          color: Colors.green[700],
                          fontSize: 20,
                          fontWeight: FontWeight.bold)),
                if (letzteRichtig == false) ...[
                  Text(
                    "Richtig wäre: ${a.vollstaendig}",
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  const Text("Die Aufgabe kommt am Ende noch einmal."),
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    onPressed: weiter,
                    icon: const Icon(Icons.arrow_forward),
                    label: const Text("Weiter"),
                  ),
                ],
              ],
            ),
          ),
        ),
        if (letzteRichtig == null)
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
              child: tasten(),
            ),
          ),
      ],
    );
  }

  Widget ergebnis(BuildContext context) {
    final prozent = ((alle.length - falsch.length) / alle.length * 100).round();
    final s = neuerStempel;
    return Stack(
      children: [
        ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Landung(),
            Center(
              child: Text("$prozent %",
                  style: const TextStyle(
                      fontSize: 36, fontWeight: FontWeight.bold)),
            ),
            Center(
              child: Text(
                  "${alle.length - falsch.length} von ${alle.length} "
                  "beim ersten Versuch richtig"),
            ),
            const SizedBox(height: 16),
            if (s != null) ...[
              Center(
                child: Text("✈️ Gelandet in ${s.stadt}!",
                    style: Theme.of(context)
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontWeight: FontWeight.bold)),
              ),
              const SizedBox(height: 12),
              Center(child: StempelWidget(stempel: s)),
            ] else if (prozent < 90)
              Center(
                child: Text(
                    "Ab 90 % gibt es einen Stempel aus "
                    "${Reise.naechstesZiel().stadt} ${Reise.naechstesZiel().flagge}",
                    textAlign: TextAlign.center),
              ),
            if (falsch.isNotEmpty) ...[
              const SizedBox(height: 20),
              const Text("Zum Üben 💪",
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              for (final a in falsch)
                ListTile(
                  dense: true,
                  title: Text(a.vollstaendig),
                ),
            ],
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () => Navigator.of(context).pushReplacement(
                  MaterialPageRoute(
                      builder: (_) => RechnenRundePage(
                          bereich: widget.bereich, reihe: widget.reihe))),
              icon: const Icon(Icons.replay),
              label: const Text("Noch eine Runde"),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.check),
              label: const Text("Fertig"),
            ),
          ],
        ),
        Align(
          alignment: Alignment.topCenter,
          child: ConfettiWidget(
            confettiController: _konfetti,
            blastDirectionality: BlastDirectionality.explosive,
            numberOfParticles: 30,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final titel = widget.reihe == null
        ? widget.bereich.name
        : "${widget.reihe}er-Reihe";
    return Scaffold(
      appBar: AppBar(
        title: Text(titel),
        actions: [
          if (!fertig)
            IconButton(
              tooltip: "Von vorn",
              icon: const Icon(Icons.restart_alt),
              onPressed: () async {
                if (await vonVornBestaetigen(context,
                    begonnen: falsch.isNotEmpty || offen.length < alle.length)) {
                  await vonVorn();
                }
              },
            ),
        ],
      ),
      body: fertig ? ergebnis(context) : uebung(context),
    );
  }
}
