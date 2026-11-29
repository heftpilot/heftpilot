import 'package:flutter/material.dart';
import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/utilities/inhalte.dart';

/// Parents' area: which subjects of the class are on this device. Only the
/// chosen ones are loaded; a subject switched off is removed with its lists
/// (learning progress, stamps and stars stay, so switching it on again
/// loses nothing).
class FaecherPage extends StatefulWidget {
  const FaecherPage({super.key});

  @override
  State<FaecherPage> createState() => _FaecherPageState();
}

class _FaecherPageState extends State<FaecherPage> {
  List<Paket>? pakete;
  Set<String> abgewaehlt = {};
  String? fehler;
  final Set<String> arbeitet = {};

  @override
  void initState() {
    super.initState();
    _laden();
  }

  Future<void> _laden() async {
    setState(() {
      fehler = null;
      pakete = null;
    });
    try {
      final k = await Inhalte.katalogLesen();
      final ab = await Inhalte.abgewaehlt();
      if (mounted) {
        setState(() {
          pakete = k.pakete;
          abgewaehlt = ab;
        });
      }
    } on InhalteFehler catch (e) {
      if (mounted) setState(() => fehler = e.text);
    }
  }

  Future<void> _umschalten(Paket p, bool an) async {
    if (!an) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('${p.titel} abwählen?'),
          content: const Text('Das Fach wird mit seinen Listen von diesem '
              'Gerät entfernt und nicht mehr geladen. Lernstand, Stempel und '
              'Sterne bleiben erhalten.'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Abbrechen')),
            FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Abwählen')),
          ],
        ),
      );
      if (ok != true) return;
    }
    setState(() => arbeitet.add(p.id));
    try {
      await Inhalte.abwaehlen(p.id, !an);
      if (an) {
        await Inhalte.laden(p);
      } else {
        await Ablage.paketEntfernen(p.id);
        await Inhalte.paketVergessen(p.id);
      }
      abgewaehlt = await Inhalte.abgewaehlt();
    } on InhalteFehler catch (e) {
      // loading failed: the subject stays on, the next check loads it
      abgewaehlt = await Inhalte.abgewaehlt();
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.text)));
      }
    } finally {
      if (mounted) setState(() => arbeitet.remove(p.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final liste = pakete;
    return Scaffold(
      appBar: AppBar(title: const Text('Fächer')),
      body: fehler != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.cloud_off, size: 48),
                    const SizedBox(height: 12),
                    Text(fehler!, textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    FilledButton(
                        onPressed: _laden, child: const Text('Noch einmal')),
                  ],
                ),
              ),
            )
          : liste == null
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  children: [
                    const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('Nur die Fächer mit Haken werden geladen '
                          'und angezeigt.'),
                    ),
                    for (final p in liste)
                      CheckboxListTile(
                        title: Text(p.titel),
                        subtitle: p.inhalt.isEmpty
                            ? null
                            : Text(p.inhalt.join(' · '),
                                maxLines: 2, overflow: TextOverflow.ellipsis),
                        value: !abgewaehlt.contains(p.id),
                        secondary: arbeitet.contains(p.id)
                            ? const SizedBox(
                                width: 24,
                                height: 24,
                                child:
                                    CircularProgressIndicator(strokeWidth: 3))
                            : null,
                        onChanged: arbeitet.isNotEmpty
                            ? null
                            : (an) => _umschalten(p, an ?? true),
                      ),
                  ],
                ),
    );
  }
}
