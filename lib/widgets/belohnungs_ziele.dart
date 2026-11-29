import 'package:flutter/material.dart';
import 'package:heftpilot/utilities/belohnungen.dart';

/// The child's goals: rewards reached but not yet handed over ("zeig das
/// deinen Eltern"), then the others with a bar and what is left. No playing
/// time, no times of day: only learning, cards, days and stamps.
class BelohnungsZiele extends StatefulWidget {
  /// Leave out the goals for stamps that are not reached yet (the passport
  /// shows the next one at the top already).
  final bool ohneStempelZiele;
  const BelohnungsZiele({super.key, this.ohneStempelZiele = false});

  @override
  State<BelohnungsZiele> createState() => _BelohnungsZieleState();
}

class _BelohnungsZieleState extends State<BelohnungsZiele> {
  List<BelohnungsStand>? staende;

  @override
  void initState() {
    super.initState();
    Belohnungen.staende().then((s) {
      if (mounted) setState(() => staende = s);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = staende ?? const <BelohnungsStand>[];
    final offen = [for (final x in s) if (x.offen) x];
    final ziele = [
      for (final x in s)
        if (!x.erreicht &&
            !(widget.ohneStempelZiele &&
                x.belohnung.art == BelohnungsArt.stempel))
          x
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final x in offen)
          Card(
            color: theme.colorScheme.secondary.withValues(alpha: 0.2),
            child: ListTile(
              leading: const Text("🎁", style: TextStyle(fontSize: 28)),
              title: Text(x.belohnung.text,
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: const Text("Geschafft – zeig das deinen Eltern!"),
            ),
          ),
        if (ziele.isNotEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text("Meine Ziele", style: theme.textTheme.titleMedium),
                  for (final x in ziele)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text("🎁 ${x.belohnung.text}",
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600)),
                          const SizedBox(height: 4),
                          LinearProgressIndicator(
                            value: x.anteil,
                            minHeight: 8,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          const SizedBox(height: 2),
                          Text(x.noch, style: theme.textTheme.bodySmall),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
