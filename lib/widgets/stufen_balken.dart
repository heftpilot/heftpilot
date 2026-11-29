import 'package:flutter/material.dart';
import 'package:heftpilot/utilities/statistik.dart';

/// Colours of the steps; the numbers are always written next to them.
const stufenFarben = {
  Stufe.sicher: Color(0xFF16A34A),
  Stufe.gekonnt: Color(0xFF84CC16),
  Stufe.geuebt: Color(0xFFF59E0B),
  Stufe.nie: Color(0xFFCBD5E1),
};

const stufenNamen = {
  Stufe.sicher: 'sicher',
  Stufe.gekonnt: 'gekonnt',
  Stufe.geuebt: 'geübt',
  Stufe.nie: 'noch nie',
};

int _anzahl(Bilanz b, Stufe s) => switch (s) {
      Stufe.sicher => b.sicher,
      Stufe.gekonnt => b.gekonnt,
      Stufe.geuebt => b.geuebt,
      Stufe.nie => b.nie,
    };

/// A bar of the four steps of a group of cards, with the numbers below
/// when [legende] is set.
class StufenBalken extends StatelessWidget {
  final Bilanz bilanz;
  final bool legende;
  const StufenBalken({super.key, required this.bilanz, this.legende = true});

  @override
  Widget build(BuildContext context) {
    final b = bilanz;
    final theme = Theme.of(context);
    if (b.gesamt == 0) {
      return Text('Keine Karten', style: theme.textTheme.bodySmall);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(5),
          child: SizedBox(
            height: 10,
            child: Row(
              children: [
                for (final s in Stufe.values.reversed)
                  if (_anzahl(b, s) > 0)
                    Expanded(
                      flex: _anzahl(b, s),
                      child: Container(color: stufenFarben[s]),
                    ),
              ],
            ),
          ),
        ),
        if (legende)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Wrap(
              spacing: 12,
              children: [
                for (final s in Stufe.values.reversed)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                          width: 10,
                          height: 10,
                          margin: const EdgeInsets.only(right: 4),
                          decoration: BoxDecoration(
                              color: stufenFarben[s], shape: BoxShape.circle)),
                      Text('${_anzahl(b, s)} ${stufenNamen[s]}',
                          style: theme.textTheme.bodySmall),
                    ],
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
