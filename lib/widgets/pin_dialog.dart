import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:heftpilot/utilities/reise.dart';

/// Asks for the parents' PIN in a dialog; true when it was right. On a
/// parents' device ([ElternPin.elternGeraet]) there is no PIN, only the
/// question with [knopf]. Needs a PIN that is set ([ElternPin.gesetzt]),
/// else the caller says so first.
Future<bool> pinBestaetigen(
  BuildContext context, {
  required String titel,
  required String text,
  required String knopf,
}) async {
  final ohnePin = ElternPin.elternGeraet;
  final laenge = ElternPin.laenge;
  final eingabe = TextEditingController();
  String? fehler;
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setDialog) => AlertDialog(
        title: Text(titel),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(text),
            if (!ohnePin) ...[
              const SizedBox(height: 12),
              TextField(
                controller: eingabe,
                autofocus: true,
                obscureText: true,
                maxLength: laenge,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration:
                    InputDecoration(labelText: 'Eltern-PIN', errorText: fehler),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Abbrechen')),
          TextButton(
            onPressed: () async {
              if (ohnePin) {
                Navigator.pop(context, true);
                return;
              }
              final v = await ElternPin.pruefen(eingabe.text);
              if (!context.mounted) return;
              if (v.richtig) {
                Navigator.pop(context, true);
              } else {
                eingabe.clear();
                setDialog(() => fehler = v.warten == null
                    ? 'Falsche PIN'
                    : 'Zu oft falsch – nochmal '
                        '${ElternPin.wartezeitText(v.warten!)}');
              }
            },
            child: Text(knopf),
          ),
        ],
      ),
    ),
  );
  eingabe.dispose();
  return ok == true;
}
