import 'package:flutter/material.dart';
import 'package:heftpilot/daten/inhalt.dart';
import 'package:heftpilot/utilities/probe.dart';
import 'package:heftpilot/widgets/karte_aendern_seite.dart';

/// The pencil in the bar of an exercise: changes the card on top. Only for a
/// draft being tried out; elsewhere it is nothing.
class ProbeStift extends StatelessWidget {
  final Liste? liste;
  final Karte? karte;
  const ProbeStift({super.key, required this.liste, required this.karte});

  @override
  Widget build(BuildContext context) {
    final l = liste;
    final k = karte;
    if (l == null || !l.istProbe || k == null) return const SizedBox.shrink();
    return IconButton(
      key: const ValueKey('probe-stift'),
      tooltip: 'Karte ändern',
      icon: const Icon(Icons.edit),
      onPressed: () => KarteAendernSeite.oeffnen(context, l, k),
    );
  }
}

/// A page that shows cards of a draft goes away when a card of the draft was
/// changed: it holds the old cards, the area with the drafts has the new ones.
mixin ProbeAbbau<T extends StatefulWidget> on State<T> {
  Liste? get probeListe;

  bool get _probe => probeListe?.istProbe == true;

  @override
  void initState() {
    super.initState();
    if (_probe) Probe.geaendert.addListener(_probeAbbau);
  }

  @override
  void dispose() {
    Probe.geaendert.removeListener(_probeAbbau);
    super.dispose();
  }

  void _probeAbbau() {
    if (!mounted) return;
    final route = ModalRoute.of(context);
    if (route != null && route.isActive) {
      Navigator.of(context).removeRoute(route);
    }
  }
}
