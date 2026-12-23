import 'package:flutter/material.dart';

import '../daten/inhalt.dart';

/// "So steht es im Text: …" under the solution: the sentence(s) of the
/// reading text that prove the answer, one under the other. Shown only after
/// answering, so the caller puts it where the solution appears.
///
/// A card that is shown with a deliberately wrong answer ([Karte.kiAktiv])
/// shows nothing here: its proof stands in the resolution ([KiAufloesung]),
/// not before. Nothing without a proof.
class BelegZeile extends StatelessWidget {
  final Karte karte;
  const BelegZeile({super.key, required this.karte});

  @override
  Widget build(BuildContext context) {
    if (karte.kiAktiv) return const SizedBox.shrink();
    return BelegText(karte: karte);
  }
}

/// The proof itself, without the check for a wrong answer: used by
/// [BelegZeile] and inside the resolution of a hidden mistake.
class BelegText extends StatelessWidget {
  final Karte karte;
  const BelegText({super.key, required this.karte});

  @override
  Widget build(BuildContext context) {
    final saetze = karte.belegSaetze;
    if (saetze.isEmpty) return const SizedBox.shrink();
    final stil = Theme.of(context).textTheme.bodyMedium;
    return Padding(
      key: const ValueKey('beleg'),
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('So steht es im Text:',
              style: stil?.copyWith(fontWeight: FontWeight.bold)),
          for (final s in saetze)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child:
                  Text(s, style: stil?.copyWith(fontStyle: FontStyle.italic)),
            ),
        ],
      ),
    );
  }
}
