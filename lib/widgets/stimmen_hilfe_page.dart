import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

/// How to install better text-to-speech voices on the phone.
class StimmenHilfePage extends StatelessWidget {
  const StimmenHilfePage({super.key});

  static const _android = [
    "Öffne die Einstellungen des Handys.",
    "Samsung: „Allgemeine Verwaltung“ → „Text-in-Sprache“. "
        "Andere Handys: „System“ → „Sprachen und Eingabe“ → „Sprachausgabe“.",
    "Wähle als bevorzugte Engine „Sprachausgabe von Google“ "
        "(fehlt sie: im Play Store „Speech Services by Google“ installieren).",
    "Tippe auf das Zahnrad neben der Engine → „Sprachdaten installieren“.",
    "Lade „Deutsch (Deutschland)“ und „Englisch (Vereinigtes Königreich)“ "
        "herunter – am besten im WLAN.",
    "Zurück in Heftpilot: Einstellungen → „Deutsche Stimme“ bzw. "
        "„Englische Stimme“ → Stimmen mit ▶ anhören und die schönste wählen.",
  ];

  static const _ios = [
    "Öffne Einstellungen → „Bedienungshilfen“ → „Gesprochene Inhalte“ → "
        "„Stimmen“.",
    "Tippe auf „Deutsch“ und lade eine Stimme mit „(Premium)“ oder "
        "„(Erweitert)“, z. B. „Anna (Premium)“ – am besten im WLAN.",
    "Dasselbe für „Englisch“ → „Englisch (Vereinigtes Königreich)“, "
        "z. B. „Serena (Premium)“.",
    "Heftpilot neu starten, dann in den Einstellungen unter „Deutsche "
        "Stimme“ bzw. „Englische Stimme“ die neue Stimme wählen.",
  ];

  Widget _schritte(BuildContext context, String titel, List<String> schritte) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(titel,
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            for (var i = 0; i < schritte.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(radius: 12, child: Text("${i + 1}")),
                    const SizedBox(width: 10),
                    Expanded(child: Text(schritte[i])),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // own platform first, the other one below for parents with both
    final iosZuerst = !kIsWeb && Platform.isIOS;
    final teile = [
      _schritte(context, "Android (z. B. Samsung)", _android),
      _schritte(context, "iPhone / iPad", _ios),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text("Bessere Stimmen laden")),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          const Padding(
            padding: EdgeInsets.all(8),
            child: Text(
              "Heftpilot liest mit den Stimmen vor, die auf dem Handy "
              "installiert sind. Die vorinstallierten klingen oft blechern – "
              "kostenlose bessere Stimmen lassen sich in wenigen Minuten "
              "nachladen und funktionieren danach auch ohne Internet.",
            ),
          ),
          ...(iosZuerst ? teile.reversed : teile),
          const Padding(
            padding: EdgeInsets.all(8),
            child: Text(
              "Tipp: Stimmen mit dem Zusatz „online“ klingen oft noch "
              "natürlicher, brauchen aber Internet.",
            ),
          ),
        ],
      ),
    );
  }
}
