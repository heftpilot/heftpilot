import 'package:flutter/material.dart';
import 'package:heftpilot/daten/inhalt.dart';
import 'package:heftpilot/daten/listenstand.dart';
import 'package:heftpilot/utilities/darstellung.dart';
import 'package:heftpilot/utilities/reise.dart';
import 'package:heftpilot/utilities/wortkasten.dart';

/// One part of a list (usually a page of the exercise book) on the list
/// page: first and last card, its stamp or star, and buttons to practise
/// only this part.
class TeilKarte extends StatelessWidget {
  final Listenstand stand;
  final TeilAnsicht teil;
  final bool schreibenMoeglich;
  final VoidCallback onKarteikarten;
  final VoidCallback onSchreiben;

  const TeilKarte({
    super.key,
    required this.stand,
    required this.teil,
    required this.schreibenMoeglich,
    required this.onKarteikarten,
    required this.onSchreiben,
  });

  /// Page of a vocabulary list: its stamp or the cards still missing;
  /// part of a subject list: its star.
  String? _zustand() {
    if (stand.seitenStempel) {
      if (!stand.seiten.contains(teil)) return null;
      if (stand.seiteGeschafft(teil)) return '✓ Stempel';
      final k = Wortkasten.stempelFehlt(teil.karten, Reise.schwelle);
      return k == 1 ? 'noch 1 Karte' : 'noch $k Karten';
    }
    return Reise.hatStern(stand.teilSchluessel(teil))
        ? Darstellung.text('⭐ geschafft', '✓ geschafft')
        : null;
  }

  @override
  Widget build(BuildContext context) {
    const gross = TextStyle(fontSize: 20);
    final zustand = _zustand();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Row(
          children: [
            Expanded(
              child: Column(
                children: [
                  Text(teil.name,
                      style: Theme.of(context).textTheme.labelLarge),
                  Text(teil.karten.first.frage,
                      style: gross, textAlign: TextAlign.center),
                  const Text('bis',
                      style: TextStyle(fontStyle: FontStyle.italic)),
                  Text(teil.karten.last.frage,
                      style: gross, textAlign: TextAlign.center),
                  if (zustand != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(zustand,
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                    ),
                ],
              ),
            ),
            Column(
              children: [
                IconButton(
                  tooltip: 'Karteikarten',
                  icon: const Icon(Icons.style),
                  onPressed: onKarteikarten,
                ),
                if (schreibenMoeglich)
                  IconButton(
                    tooltip: 'Schreiben',
                    icon: const Icon(Icons.edit),
                    onPressed: onSchreiben,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
