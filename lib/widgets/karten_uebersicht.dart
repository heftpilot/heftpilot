import 'package:flutter/material.dart';
import 'package:heftpilot/daten/inhalt.dart';
import 'package:heftpilot/widgets/antwort_chips.dart';

/// A card in an overview (list page, result page): question and answer.
/// One answer as large text, several as chips, none: only the question.
/// No media here.
class KartenUebersicht extends StatelessWidget {
  final Karte karte;

  /// Only for a draft being tried out: the pencil that changes the card.
  final void Function(Karte)? onAendern;
  const KartenUebersicht(this.karte, {super.key, this.onAendern});

  @override
  Widget build(BuildContext context) {
    final antworten = AntwortChips.einmal(karte.antworten);
    const gross = TextStyle(fontSize: 20);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (onAendern != null)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  key: const ValueKey('karte-aendern'),
                  onPressed: () => onAendern!(karte),
                  icon: const Icon(Icons.edit, size: 18),
                  label: const Text('Karte ändern'),
                ),
              ),
            Text(karte.frage, style: gross, textAlign: TextAlign.center),
            if (antworten.isNotEmpty) const SizedBox(height: 20),
            if (antworten.length == 1)
              Text(antworten.single, style: gross, textAlign: TextAlign.center),
            if (antworten.length > 1) AntwortChips(antworten),
          ],
        ),
      ),
    );
  }
}
