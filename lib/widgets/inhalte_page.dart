import 'package:flutter/material.dart';
import 'package:heftpilot/utilities/inhalte.dart';

/// Packages on the content server: load new ones, update changed ones.
/// The child may do this itself – only what was uploaded to the own server
/// is offered.
class InhaltePage extends StatefulWidget {
  const InhaltePage({super.key});

  @override
  State<InhaltePage> createState() => _InhaltePageState();
}

class _InhaltePageState extends State<InhaltePage> {
  List<Paket>? pakete;
  final Map<String, String?> installiert = {};
  String? fehler;
  final Set<String> laedt = {};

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
      final ab = await Inhalte.abgewaehlt(); // switched off in "Fächer"
      final liste = [
        for (final p in await Inhalte.katalog())
          if (!ab.contains(p.id)) p
      ];
      for (final p in liste) {
        installiert[p.id] = await Inhalte.installierteVersion(p);
      }
      if (mounted) setState(() => pakete = liste);
    } on InhalteFehler catch (e) {
      if (mounted) setState(() => fehler = e.text);
    }
  }

  Future<void> _paketLaden(Paket p) async {
    setState(() => laedt.add(p.id));
    try {
      final n = await Inhalte.laden(p);
      installiert[p.id] = p.version;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text("${p.titel}: $n Listen geladen")));
      }
    } on InhalteFehler catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.text)));
      }
    } finally {
      if (mounted) setState(() => laedt.remove(p.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final liste = pakete;
    final neue =
        liste?.where((p) => installiert[p.id] != p.version).toList() ?? [];
    return Scaffold(
      appBar: AppBar(
        title: const Text("Inhalte"),
        actions: [
          IconButton(
            tooltip: "Neu prüfen",
            icon: const Icon(Icons.refresh),
            onPressed: _laden,
          ),
        ],
      ),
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
                    const Text(
                        "Adresse, Benutzer und Passwort stehen im Eltern-Bereich.",
                        textAlign: TextAlign.center),
                  ],
                ),
              ),
            )
          : liste == null
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.all(12),
                  children: [
                    if (neue.length > 1)
                      FilledButton.icon(
                        onPressed: laedt.isNotEmpty
                            ? null
                            : () async {
                                for (final p in neue) {
                                  await _paketLaden(p);
                                }
                              },
                        icon: const Icon(Icons.download),
                        label: Text("Alles Neue laden (${neue.length})"),
                      ),
                    if (liste.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                            "Noch keine Inhalte – Heftfotos z. B. per WhatsApp schicken.",
                            textAlign: TextAlign.center),
                      ),
                    for (final p in liste)
                      Card(
                        child: ListTile(
                          title: Text(p.titel,
                              style:
                                  const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text([
                            if (p.inhalt.isNotEmpty) p.inhalt.join(" · "),
                            "Stand ${p.stand}",
                            installiert[p.id] == null
                                ? "nicht auf dem Gerät"
                                : (installiert[p.id] == p.version
                                    ? "aktuell"
                                    : "neue Version"),
                          ].join("\n")),
                          isThreeLine: true,
                          trailing: laedt.contains(p.id)
                              ? const SizedBox(
                                  width: 24,
                                  height: 24,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 3))
                              : installiert[p.id] == p.version
                                  ? const Icon(Icons.check_circle,
                                      color: Colors.green)
                                  : FilledButton(
                                      onPressed: () => _paketLaden(p),
                                      child: Text(installiert[p.id] == null
                                          ? "Laden"
                                          : "Aktualisieren"),
                                    ),
                        ),
                      ),
                    const Padding(
                      padding: EdgeInsets.all(12),
                      child: Text(
                        "Beim Aktualisieren bleiben Lernstand und Stempel erhalten.",
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                ),
    );
  }
}
