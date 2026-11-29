import 'package:flutter/material.dart';
import 'package:heftpilot/utilities/runden.dart';
import 'package:heftpilot/utilities/statistik.dart';
import 'package:heftpilot/utilities/statistik_laden.dart';
import 'package:heftpilot/widgets/belohnungs_ziele.dart';
import 'package:heftpilot/widgets/deko.dart';
import 'package:heftpilot/widgets/heute_dran.dart';
import 'package:heftpilot/widgets/stufen_balken.dart';

/// "Mein Fortschritt" for the child: per subject how many cards are sure,
/// known, practised or never practised, how many are due; the streak, the
/// days and minutes of this week and the daily goal; the difficult cards as
/// a number with a button to practise them. The parents see the same numbers
/// in their area, which the page says.
class FortschrittSeite extends StatefulWidget {
  const FortschrittSeite({super.key});

  @override
  State<FortschrittSeite> createState() => _FortschrittSeiteState();
}

class _FortschrittSeiteState extends State<FortschrittSeite> {
  StatistikDaten? daten;

  @override
  void initState() {
    super.initState();
    Runden.geaendert.addListener(_laden);
    _laden();
  }

  @override
  void dispose() {
    Runden.geaendert.removeListener(_laden);
    super.dispose();
  }

  Future<void> _laden() async {
    final d = await StatistikDaten.laden();
    if (mounted) setState(() => daten = d);
  }

  Widget _woche(StatistikDaten d, ThemeData theme) {
    final w = d.wochenListe.first;
    final serie = Runden.serie();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Diese Woche', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 20,
              runSpacing: 8,
              children: [
                _zahl('${w.tage}', w.tage == 1 ? 'Übungstag' : 'Übungstage'),
                _zahl('${w.minuten}', 'Minuten'),
                _zahl('${w.runden}', w.runden == 1 ? 'Runde' : 'Runden'),
                _zahl('$serie', serie == 1 ? 'Tag in Folge' : 'Tage in Folge'),
              ],
            ),
            const SizedBox(height: 10),
            Text(
                Runden.heute() >= Runden.tagesziel
                    ? 'Tagesziel heute geschafft ✅'
                    : 'Tagesziel heute: ${Runden.heute()} von '
                        '${Runden.tagesziel} Runden',
                style: theme.textTheme.bodyMedium),
          ],
        ),
      ),
    );
  }

  Widget _zahl(String zahl, String text) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(zahl,
              style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
          Text(text, style: Theme.of(context).textTheme.bodySmall),
        ],
      );

  Widget _fach(FachAuswertung f, ThemeData theme) {
    final b = f.bilanz;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(fachSymbol(f.knoten.titel),
                    style: const TextStyle(fontSize: 24)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(f.knoten.titel,
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold)),
                ),
                if (b.faellig > 0)
                  Text(b.faellig == 1 ? '1 fällig' : '${b.faellig} fällig',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
              ],
            ),
            const SizedBox(height: 10),
            StufenBalken(bilanz: b),
          ],
        ),
      ),
    );
  }

  Widget _schwierig(StatistikDaten d, ThemeData theme) {
    final karten = schwierigsteKarten(d.karten, 1 << 30);
    if (karten.isEmpty) return const SizedBox.shrink();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
                karten.length == 1
                    ? '1 schwierige Karte'
                    : '${karten.length} schwierige Karten',
                style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text('Diese Karten klappen noch nicht so oft. Mit etwas Üben '
                'werden sie sicher.',
                style: theme.textTheme.bodySmall),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: () async {
                // one round: the most difficult ones first, at most 12
                await wiederholungsrunde(context, [for (final k in karten) k.karte]);
                if (mounted) await _laden();
              },
              icon: const Icon(Icons.fitness_center),
              label: const Text('Üben'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final d = daten;
    return Scaffold(
      appBar: AppBar(title: const Text('Mein Fortschritt')),
      body: d == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(12),
              children: [
                _woche(d, theme),
                const BelohnungsZiele(),
                _schwierig(d, theme),
                for (final f in d.faecher) _fach(f, theme),
                if (d.faecher.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('Noch keine Listen.', textAlign: TextAlign.center),
                  ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text('Das sehen deine Eltern.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall),
                ),
              ],
            ),
    );
  }
}
