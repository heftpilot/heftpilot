import 'package:flutter/material.dart';
import 'package:heftpilot/daten/listenstand.dart';
import 'package:heftpilot/widgets/deko.dart';

/// Colour of a subject, from the list title.
Color fachFarbe(String titel) {
  final t = titel.toLowerCase();
  if (t.startsWith('englisch') || t.contains('→ englisch')) {
    return const Color(0xFF2563EB);
  }
  if (t.startsWith('deutsch')) return const Color(0xFFF97316);
  if (t.startsWith('geographie')) return const Color(0xFF16A34A);
  if (t.startsWith('mathe') || t.startsWith('kopfrechnen')) {
    return const Color(0xFF9333EA);
  }
  return const Color(0xFF0EA5E9);
}

/// Tile of a list on the start page: subject stripe and symbol, title,
/// description, and the stamp or the way to it. The arithmetic tile looks
/// the same without stamp, bar and star.
class ListenKachel extends StatelessWidget {
  final String titel;
  final String beschreibung;
  final VoidCallback onTap;

  /// Stamps and progress; null while not yet worked out (and for the
  /// arithmetic tile).
  final Listenstand? stand;

  /// Pinned to the top; null: no star (arithmetic tile).
  final bool? favorit;
  final VoidCallback? onFavorit;

  const ListenKachel({
    super.key,
    required this.titel,
    this.beschreibung = '',
    required this.onTap,
    this.stand,
    this.favorit,
    this.onFavorit,
  });

  @override
  Widget build(BuildContext context) {
    final farbe = fachFarbe(titel);
    final theme = Theme.of(context);
    final s = stand;
    final abzeichen = _abzeichen(s);
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(height: 6, color: farbe),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(fachSymbol(titel),
                            style: const TextStyle(fontSize: 26)),
                        const Spacer(),
                        if (abzeichen != null)
                          Tooltip(
                            message: 'Stempel bekommen',
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                border: Border.all(color: farbe, width: 2),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(abzeichen,
                                  style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: farbe)),
                            ),
                          ),
                        if (favorit != null)
                          SizedBox(
                            width: 34,
                            height: 34,
                            child: IconButton(
                              padding: EdgeInsets.zero,
                              tooltip: favorit! ? 'Nicht mehr oben' : 'Oben anheften',
                              onPressed: onFavorit,
                              icon: Icon(
                                favorit! ? Icons.star : Icons.star_border,
                                color: favorit! ? Colors.amber[700] : theme.hintColor,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(titel,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    const Spacer(),
                    Text(beschreibung,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
            ),
            if (s != null && !s.geschafft)
              Tooltip(
                message: 'Weg zum Stempel',
                child: LinearProgressIndicator(
                  value: s.wegZumStempel,
                  minHeight: 6,
                  color: farbe,
                  backgroundColor: farbe.withValues(alpha: 0.15),
                ),
              ),
          ],
        ),
      ),
    );
  }

  static String? _abzeichen(Listenstand? s) => listenAbzeichen(s);
}

/// "✓ Stempel" for a list done; "✓ n von m Seiten" for a vocabulary list
/// with page stamps; null while there is nothing to show.
String? listenAbzeichen(Listenstand? s) {
  if (s == null) return null;
  if (s.seitenStempel) {
    final n = s.seitenMitStempel;
    return n == 0 ? null : '✓ $n von ${s.seiten.length} Seiten';
  }
  return s.geschafft ? '✓ Stempel' : null;
}
