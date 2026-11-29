import 'package:flutter/material.dart';

/// Several answers side by side as small chips, wrapping. Display only: no
/// adding, no deleting. The same answer appears once, in its order; a text
/// too long is cut at the chip edge. As high as needed; above [maxHoehe]
/// the chips scroll. No answer: no area at all.
class AntwortChips extends StatelessWidget {
  final List<String> antworten;

  /// Tap on a chip (writing: read it out); null: chips cannot be tapped.
  final void Function(String antwort)? onTap;
  final double maxHoehe;

  const AntwortChips(this.antworten,
      {super.key, this.onTap, this.maxHoehe = 130});

  /// Without duplicates, order kept.
  static List<String> einmal(List<String> antworten) =>
      antworten.toSet().toList();

  @override
  Widget build(BuildContext context) {
    final liste = einmal(antworten);
    if (liste.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(builder: (context, c) {
      Widget chip(String a) {
        final text = Text(a, maxLines: 1, overflow: TextOverflow.ellipsis);
        return ConstrainedBox(
          constraints: BoxConstraints(maxWidth: c.maxWidth),
          child: onTap == null
              ? Chip(label: text, visualDensity: VisualDensity.compact)
              : ActionChip(
                  label: text,
                  visualDensity: VisualDensity.compact,
                  onPressed: () => onTap!(a)),
        );
      }

      return ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHoehe),
        child: SingleChildScrollView(
          child: Wrap(
            spacing: 5,
            runSpacing: 5,
            alignment: WrapAlignment.center,
            children: [for (final a in liste) chip(a)],
          ),
        ),
      );
    });
  }
}
