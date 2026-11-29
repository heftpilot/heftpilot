import 'package:flutter/material.dart';
import 'package:heftpilot/utilities/rechnen.dart';
import 'package:heftpilot/utilities/reise.dart';
import 'package:heftpilot/widgets/rechnen_runde_page.dart';

/// Choose what to practise: times tables (all or one row), division,
/// plus/minus, tens and hundreds, word problems, mixed.
class RechnenPage extends StatefulWidget {
  const RechnenPage({super.key});

  @override
  State<RechnenPage> createState() => _RechnenPageState();
}

class _RechnenPageState extends State<RechnenPage> {
  @override
  void initState() {
    super.initState();
    Rechnen.laden().then((_) {
      if (mounted) setState(() {});
    });
  }

  void starten(Bereich bereich, {int? reihe}) {
    Navigator.of(context)
        .push(MaterialPageRoute(
            builder: (_) => RechnenRundePage(bereich: bereich, reihe: reihe)))
        .then((_) => setState(() {}));
  }

  Future<void> reiheWaehlen(Bereich bereich) async {
    final reihe = await showModalBottomSheet<int>(
      context: context,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text("Welche Reihe?",
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                alignment: WrapAlignment.center,
                children: [
                  for (var r = 2; r <= 10; r++)
                    SizedBox(
                      width: 64,
                      height: 52,
                      child: FilledButton.tonal(
                        onPressed: () => Navigator.pop(context, r),
                        child: Text("$r",
                            style: const TextStyle(fontSize: 20)),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (reihe != null) starten(bereich, reihe: reihe);
  }

  Widget kachel(Bereich b) {
    final geschafft = Reise.hatStempel(Rechnen.stempelKapitel(b, null).schluessel);
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => starten(b),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Text(b.symbol, style: const TextStyle(fontSize: 30)),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(b.name,
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold)),
                    Text(b.beispiel, style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
              if (geschafft) const Text("✓", style: TextStyle(fontSize: 20)),
              if (b == Bereich.einmaleins || b == Bereich.geteilt)
                TextButton(
                  onPressed: () => reiheWaehlen(b),
                  child: const Text("Reihe"),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final offen = Rechnen.schwierige.length;
    return Scaffold(
      appBar: AppBar(title: const Text("Kopfrechnen")),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 12),
            child: Text(
              "Je Runde ${Rechnen.rundenLaenge} Aufgaben, ohne Zeitdruck. "
              "Ab 90 % gibt es einen Stempel."
              "${offen > 0 ? " $offen knifflige Aufgaben von früher kommen wieder dran." : ""}",
            ),
          ),
          for (final (stufe, titel) in const [
            (4, "Grundschulstoff (4. Klasse) wiederholen"),
            (5, "5. Klasse"),
          ]) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 14, 6, 6),
              child: Text(titel,
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.bold)),
            ),
            for (final b in Bereich.values.where((b) => b.stufe == stufe))
              kachel(b),
          ],
        ],
      ),
    );
  }
}
