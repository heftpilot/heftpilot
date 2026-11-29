import 'package:flutter/material.dart';
import 'package:heftpilot/utilities/breite.dart';
import 'package:heftpilot/widgets/einstellungen_seite.dart';
import 'package:heftpilot/widgets/pass_page.dart';
import 'package:heftpilot/widgets/start_seite.dart';

/// The main areas with the bar at the bottom (a rail at the side on a wide
/// screen): Start, Reisepass, Einstellungen. Everything opened from an area
/// lies over the whole screen without the bar, so a child cannot switch
/// areas in the middle of a round.
class Rahmen extends StatefulWidget {
  const Rahmen({super.key});

  /// Back to Start with the bar, nothing left to go back to (after a list
  /// was deleted).
  static void zumStart(BuildContext context) {
    Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
            settings: const RouteSettings(name: rahmenRoute),
            builder: (_) => const Rahmen()),
        (_) => false);
  }

  @override
  State<Rahmen> createState() => _RahmenState();
}

class _RahmenState extends State<Rahmen> {
  int bereich = 0;

  static const _ziele = [
    (Icons.home, 'Start'),
    (Icons.badge_outlined, 'Reisepass'), // readable as a pass, unlike "approval"
    (Icons.settings, 'Einstellungen'),
  ];

  void _waehlen(int i) {
    if (i != bereich) setState(() => bereich = i);
  }

  @override
  Widget build(BuildContext context) {
    // a fresh page on every switch: current numbers, scrolled to the top
    final seite = KeyedSubtree(
      key: ValueKey(bereich),
      child: switch (bereich) {
        1 => const Spalte(text: true, child: PassPage()),
        2 => const Spalte(text: true, child: EinstellungenSeite()),
        _ => const StartSeite(),
      },
    );
    final breit = MediaQuery.sizeOf(context).width >= Breite.rail;
    if (breit) {
      return Scaffold(
        body: Row(
          children: [
            SafeArea(
              child: NavigationRail(
                selectedIndex: bereich,
                labelType: NavigationRailLabelType.all,
                onDestinationSelected: _waehlen,
                destinations: [
                  for (final (symbol, name) in _ziele)
                    NavigationRailDestination(
                        icon: Icon(symbol), label: Text(name)),
                ],
              ),
            ),
            Expanded(child: seite),
          ],
        ),
      );
    }
    return Scaffold(
      body: seite,
      bottomNavigationBar: NavigationBar(
        selectedIndex: bereich,
        onDestinationSelected: _waehlen,
        destinations: [
          for (final (symbol, name) in _ziele)
            NavigationDestination(icon: Icon(symbol), label: name),
        ],
      ),
    );
  }
}
