import 'package:flutter/material.dart';
import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/daten/gliederung.dart';

/// Exercise books hidden in this app, to bring them back. Hiding only
/// changes what the start page shows; the lists are still loaded.
class AusgeblendeteHeftePage extends StatefulWidget {
  const AusgeblendeteHeftePage({super.key});

  @override
  State<AusgeblendeteHeftePage> createState() => _AusgeblendeteHeftePageState();
}

class _AusgeblendeteHeftePageState extends State<AusgeblendeteHeftePage> {
  List<(Heft, String)>? hefte;

  @override
  void initState() {
    super.initState();
    _laden();
  }

  Future<void> _laden() async {
    // from what is hidden, not from the exercise books the catalogue knows:
    // one that is no longer in the catalogue must be shown again as well
    final aus = await Ablage.ausgeblendet();
    final faecher = await Ablage.faecher();
    final bekannt = {
      for (final h in await Ablage.hefte())
        heftSchluessel(h.paket, h.nummer): h
    };
    final liste = <(Heft, String)>[];
    for (final k in aus) {
      final i = k.lastIndexOf('|');
      final nummer = i < 0 ? null : int.tryParse(k.substring(i + 1));
      if (nummer == null) continue;
      final paket = k.substring(0, i);
      liste.add((
        bekannt[k] ?? Heft(paket, nummer, '', 'datum'),
        faecher[paket] ?? fachNameAusId(paket)
      ));
    }
    liste.sort((a, b) => a.$2 != b.$2
        ? a.$2.compareTo(b.$2)
        : a.$1.nummer.compareTo(b.$1.nummer));
    if (!mounted) return;
    setState(() => hefte = liste);
  }

  @override
  Widget build(BuildContext context) {
    final liste = hefte;
    return Scaffold(
      appBar: AppBar(title: const Text('Ausgeblendete Hefte')),
      body: liste == null
          ? const Center(child: CircularProgressIndicator())
          : liste.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                        'Es ist kein Heft ausgeblendet. Ein Heft blendest du '
                        'auf der Startseite im Menü (⋮) neben dem Heft aus.',
                        textAlign: TextAlign.center),
                  ),
                )
              : ListView(
                  children: [
                    for (final (h, fach) in liste)
                      ListTile(
                        title: Text(h.anzeige),
                        subtitle: Text(fach),
                        trailing: TextButton(
                          onPressed: () async {
                            await Ablage.heftAusblenden(h.paket, h.nummer, false);
                            await _laden();
                          },
                          child: const Text('Einblenden'),
                        ),
                      ),
                  ],
                ),
    );
  }
}
