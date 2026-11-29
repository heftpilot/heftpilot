import 'package:flutter/material.dart';
import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/daten/listenstand.dart';
import 'package:heftpilot/utilities/reise.dart';
import 'package:heftpilot/utilities/wortkasten.dart';
import 'package:heftpilot/widgets/belohnungs_ziele.dart';
import 'package:heftpilot/widgets/fortschritt_seite.dart';
import 'package:heftpilot/widgets/stempel_widget.dart';

/// The travel passport: all stamps, the next destination and rewards.
class PassPage extends StatefulWidget {
  const PassPage({super.key});

  @override
  State<PassPage> createState() => _PassPageState();
}

class _PassPageState extends State<PassPage> {
  /// Lists without a stamp yet: (title, cards still to make sicher, way 0..1).
  List<(String, int, double)> unterwegs = [];

  @override
  void initState() {
    super.initState();
    Reise.laden().then((_) async {
      if (mounted) setState(() {});
      final liste = <(String, int, double)>[];
      for (final l in await Ablage.listen()) {
        final s = await Listenstand.laden(l);
        if (!s.stempelOffen) continue;
        // vocabulary list: the most recent page without a stamp
        final seite = s.seitenStempel ? s.naechsteSeite : null;
        final (kapitel, karten) =
            seite != null ? (s.seitenKapitel(seite), seite.karten) : (s.listenKapitel, s.karten);
        liste.add((
          kapitel.name,
          Wortkasten.stempelFehlt(karten, Reise.schwelle),
          Wortkasten.stempelFortschritt(karten, Reise.schwelle),
        ));
      }
      // closest to the stamp first
      liste.sort((a, b) => a.$2.compareTo(b.$2));
      if (mounted) setState(() => unterwegs = liste);
    });
  }

  Widget _unterwegs(ThemeData theme) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text("Unterwegs zum nächsten Stempel",
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text("Sicher ist eine Karte, wenn sie an einem anderen Tag "
                  "nochmal richtig ist – beim Prüfen (Schreiben, Antwort wählen, "
                  "Wort einsetzen).",
                  style: theme.textTheme.bodySmall),
              for (final (titel, fehlt, weg) in unterwegs) ...[
                const SizedBox(height: 12),
                Text(titel, style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                LinearProgressIndicator(
                  value: weg,
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(4),
                ),
                const SizedBox(height: 2),
                Text(fehlt == 1
                    ? "Noch 1 Karte sicher machen"
                    : "Noch $fehlt Karten sicher machen"),
              ],
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ziel = Reise.naechstesZiel();
    final naechste = Reise.naechsteBelohnung();
    final stempel = Reise.stempel.reversed.toList();

    return Scaffold(
      appBar: AppBar(title: const Text("Mein Reisepass")),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Text("${Reise.stempel.length} Stempel",
                      style: theme.textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text("Nächstes Ziel: ${ziel.stadt} ${ziel.flagge}"),
                  if (naechste != null) ...[
                    const SizedBox(height: 12),
                    LinearProgressIndicator(
                      value: Reise.stempel.length / naechste.stempel,
                      minHeight: 10,
                      borderRadius: BorderRadius.circular(5),
                    ),
                    const SizedBox(height: 6),
                    Text(
                        "Noch ${naechste.stempel - Reise.stempel.length} "
                        "Stempel bis: ${naechste.text}",
                        textAlign: TextAlign.center),
                  ],
                ],
              ),
            ),
          ),
          // reached rewards and the goals of the other kinds
          const BelohnungsZiele(ohneStempelZiele: true),
          Card(
            child: ListTile(
              leading: const Icon(Icons.insights),
              title: const Text("Mein Fortschritt",
                  style: TextStyle(fontWeight: FontWeight.bold)),
              subtitle: const Text("Was schon sicher ist, Übungstage und Serie"),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const FortschrittSeite())),
            ),
          ),
          if (unterwegs.isNotEmpty) _unterwegs(theme),
          const SizedBox(height: 16),
          if (stempel.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                "Noch keine Stempel.\nSchaffe ein Kapitel mit mindestens "
                "90 % – dann fliegst du nach London! ✈️",
                textAlign: TextAlign.center,
              ),
            )
          else
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 16,
              runSpacing: 16,
              children: [
                for (final s in stempel)
                  Tooltip(
                    message: s.kapitel,
                    triggerMode: TooltipTriggerMode.tap,
                    child: StempelWidget(stempel: s, groesse: 120),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
