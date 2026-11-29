import 'package:flutter/material.dart';

/// Asks before a round that is under way is thrown away ("Von vorn" sits
/// next to the speaker button, so a stray tap must not cost the progress).
/// Without anything done yet it just says yes.
Future<bool> vonVornBestaetigen(BuildContext context, {required bool begonnen}) async {
  if (!begonnen) return true;
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Runde von vorn beginnen?'),
      content: const Text('Was du in dieser Runde schon gemacht hast, '
          'wird verworfen.'),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Weiter üben')),
        FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Von vorn')),
      ],
    ),
  );
  return ok == true;
}
