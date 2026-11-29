import 'package:flutter/material.dart';
import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/utilities/nutzung_auswertung.dart';
import 'package:heftpilot/utilities/runden.dart';
import 'package:heftpilot/utilities/statistik.dart';
import 'package:heftpilot/utilities/statistik_laden.dart';
import 'package:heftpilot/utilities/uebungsuhr.dart';
import 'package:heftpilot/widgets/deko.dart';
import 'package:heftpilot/widgets/stufen_balken.dart';
import 'package:heftpilot/widgets/zeit_ansicht.dart';

/// "21.10." from an ISO date.
String kurzDatum(String? iso) {
  final d = iso == null ? null : DateTime.tryParse(iso);
  return d == null ? '–' : '${d.day}.${d.month}.';
}

/// Parents' area: how the time went (this week by day, the weeks before,
/// each week and day with its details), what was practised in the outline subject → exercise book → topic → list with the numbers of
/// the cards, the most difficult cards per subject, and "Statistik löschen".
/// Only on this device; nothing goes to the server.
class StatistikPage extends StatefulWidget {
  const StatistikPage({super.key});

  @override
  State<StatistikPage> createState() => _StatistikPageState();
}

class _StatistikPageState extends State<StatistikPage> {
  StatistikDaten? daten;
  List<WocheNutzung>? wochen;

  @override
  void initState() {
    super.initState();
    _laden();
  }

  Future<void> _laden() async {
    final d = await StatistikDaten.laden();
    final w = await wochenNutzungLaden(jetzt: d.heute, rundenProTag: Runden.proTag);
    if (mounted) {
      setState(() {
        daten = d;
        wochen = w;
      });
    }
  }

  Future<void> _loeschen() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Statistik löschen?'),
        content: const Text('Die Zähler (wie oft geübt und falsch, erster und '
            'letzter Tag), die Übungsminuten und die Zeit (Lernen, Spiel, '
            'Sitzungen, Videos) werden gelöscht. Lernstand, Stempel, Sterne, '
            'Puzzle, Belohnungen sowie Serie, Tagesziel und Runden bleiben.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Abbrechen')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Löschen')),
        ],
      ),
    );
    if (ok != true) return;
    await Ablage.statistikLoeschen();
    await StatistikSeit.neu();
    await _laden();
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Statistik gelöscht')));
    }
  }

  Widget _wochen(StatistikDaten d, ThemeData theme) {
    final liste = d.wochenListe;
    final meiste = liste.fold<int>(1, (m, w) => w.minuten > m ? w.minuten : m);
    String name(int i, Woche w) => i == 0
        ? 'Diese Woche'
        : i == 1
            ? 'Letzte Woche'
            : 'ab ${w.montag.day}.${w.montag.month}.';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Wochen', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            for (final (i, w) in liste.indexed)
              InkWell(
                key: ValueKey('woche-$i'),
                onTap: () => wocheOeffnen(context,
                    wocheMit(wochen ?? const [], w.montag), d.heute),
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(name(i, w),
                                style:
                                    const TextStyle(fontWeight: FontWeight.w600)),
                          ),
                          const Icon(Icons.chevron_right, size: 20),
                        ],
                      ),
                      const SizedBox(height: 2),
                      LinearProgressIndicator(
                        value: w.minuten / meiste,
                        minHeight: 8,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      const SizedBox(height: 2),
                      Text('${w.tage} ${w.tage == 1 ? 'Tag' : 'Tage'} · '
                          '${w.minuten} Minuten · '
                          '${w.runden} ${w.runden == 1 ? 'Runde' : 'Runden'}',
                          style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _zeile(String titel, Bilanz b, {double einzug = 0}) => Padding(
        padding: EdgeInsets.fromLTRB(16 + einzug, 8, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                    child: Text(titel,
                        style: const TextStyle(fontWeight: FontWeight.w600))),
                if (b.faellig > 0)
                  Text('${b.faellig} fällig',
                      style: const TextStyle(fontSize: 12)),
              ],
            ),
            const SizedBox(height: 4),
            StufenBalken(bilanz: b),
          ],
        ),
      );

  Widget _fach(FachAuswertung f) {
    final b = f.bilanz;
    final schwer = f.schwierigste(10);
    return Card(
      child: ExpansionTile(
        shape: const Border(),
        collapsedShape: const Border(),
        leading: Text(fachSymbol(f.knoten.titel), style: const TextStyle(fontSize: 22)),
        title: Text(f.knoten.titel,
            style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: StufenBalken(bilanz: b),
        children: [
          for (final h in f.hefte)
            ExpansionTile(
              shape: const Border(),
              collapsedShape: const Border(),
              tilePadding: const EdgeInsets.only(left: 28, right: 16),
              title: Text(h.knoten.name),
              subtitle: StufenBalken(bilanz: h.bilanz, legende: false),
              children: [
                for (final t in h.themen)
                  ExpansionTile(
                    shape: const Border(),
                    collapsedShape: const Border(),
                    tilePadding: const EdgeInsets.only(left: 44, right: 16),
                    title: Text(t.knoten.name),
                    subtitle: StufenBalken(bilanz: t.bilanz, legende: false),
                    children: [
                      for (final l in t.listen)
                        _zeile(l.liste.anzeigeTitel, l.bilanz, einzug: 40),
                    ],
                  ),
              ],
            ),
          if (schwer.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Text('Schwierigste Karten',
                  style: Theme.of(context).textTheme.titleSmall),
            ),
          for (final k in schwer)
            ListTile(
              dense: true,
              title: Text(k.karte.frage, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text('${k.zaehler.anzahl}× geübt · '
                  '${k.zaehler.falsch}× falsch · zuletzt ${kurzDatum(k.zaehler.letzter)}'),
            ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final d = daten;
    return Scaffold(
      appBar: AppBar(title: const Text('Was wurde geübt')),
      body: d == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(12),
              children: [
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(
                      'Nur auf diesem Gerät, nichts geht an den Server. '
                      'Gezählt wird seit ${kurzDatum(StatistikSeit.tag)}, '
                      'Karten davor stehen bei 0.',
                      style: theme.textTheme.bodySmall),
                ),
                _wochen(d, theme),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Alle Karten', style: theme.textTheme.titleMedium),
                        const SizedBox(height: 8),
                        StufenBalken(bilanz: d.bilanz),
                        if (d.bilanz.schwierig > 0)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                                '${d.bilanz.schwierig} schwierige '
                                '${d.bilanz.schwierig == 1 ? 'Karte' : 'Karten'}',
                                style: theme.textTheme.bodySmall),
                          ),
                      ],
                    ),
                  ),
                ),
                for (final f in d.faecher) _fach(f),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _loeschen,
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Statistik löschen'),
                ),
                const SizedBox(height: 24),
              ],
            ),
    );
  }
}
