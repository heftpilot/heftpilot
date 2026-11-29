import 'dart:async';

import 'package:flutter/material.dart';
import 'package:heftpilot/daten/inhalt.dart';
import 'package:heftpilot/utilities/wochenplan.dart';

/// The plan as the page shows it.
class PlanAnsicht {
  final List<PlanEintrag> eintraege;
  final Map<int, PlanFortschritt> fortschritt;

  /// The list "Los geht's" starts; null: the first one not practised.
  final PlanEintrag? naechster;
  const PlanAnsicht(this.eintraege, this.fortschritt, [this.naechster]);
}

/// What the weekly plan holds: the lists in their order, ticked once
/// practised, the next one marked. A tap opens the list.
class WochenplanSeite extends StatefulWidget {
  final List<PlanEintrag> eintraege;

  /// The plan has run out; it still leads for a few days.
  final bool alt;

  /// The end of the plan (`JJJJ-MM-TT`), shown as a date; may be empty.
  final String bis;

  /// How far the child is per list (key: number of the list); lists
  /// missing here show no progress.
  final Map<int, PlanFortschritt> fortschritt;

  /// Pinned lists (the star), as on the tiles; null without stars.
  final Set<String>? favoriten;

  /// Pins or unpins a list; gives back the pinned ones.
  final Future<Set<String>> Function(Liste)? favoritUmschalten;

  /// The list "Los geht's" starts; null: the first one not practised.
  final PlanEintrag? naechster;

  /// Works the plan out again; called when the page comes back from a list
  /// so ticks and numbers are current.
  final Future<PlanAnsicht> Function()? neuLaden;

  final FutureOr<void> Function(Liste) oeffnen;

  const WochenplanSeite({
    super.key,
    required this.eintraege,
    required this.alt,
    required this.bis,
    required this.oeffnen,
    this.fortschritt = const {},
    this.naechster,
    this.neuLaden,
    this.favoriten,
    this.favoritUmschalten,
  });

  @override
  State<WochenplanSeite> createState() => _WochenplanSeiteState();
}

class _WochenplanSeiteState extends State<WochenplanSeite> {
  late Set<String> _fav = {...?widget.favoriten};

  late List<PlanEintrag> eintraege = widget.eintraege;
  late Map<int, PlanFortschritt> fortschritt = widget.fortschritt;
  late PlanEintrag? _naechster = widget.naechster;
  bool get alt => widget.alt;
  String get bis => widget.bis;

  Future<void> _oeffnen(Liste l) async {
    await widget.oeffnen(l);
    final neu = await widget.neuLaden?.call();
    if (neu == null || !mounted) return;
    setState(() {
      eintraege = neu.eintraege;
      fortschritt = neu.fortschritt;
      _naechster = neu.naechster;
    });
  }

  String _datum() {
    final d = DateTime.tryParse(bis);
    if (d == null) return '';
    return '${d.day}.${d.month}.';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final naechster = _naechster != null &&
            eintraege.any((e) => e.liste.nr == _naechster!.liste.nr && !e.geuebt)
        ? _naechster
        : Wochenplan.naechster(eintraege);
    final datum = _datum();
    final begonnen = eintraege
        .where((e) => !e.geuebt && (fortschritt[e.liste.nr]?.begonnen ?? false))
        .length;
    final geschafft = eintraege.where((e) => e.geuebt).length;
    return Scaffold(
      appBar: AppBar(title: Text(alt ? 'Plan der letzten Woche' : 'Wochenplan')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
        children: [
          Text(Wochenplan.zeile(eintraege, alt: alt),
              style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
              [
                if (datum.isNotEmpty) alt ? 'Lief bis $datum' : 'Bis $datum',
                'Gezählt wird eine Runde mit mindestens 75 % richtig.',
              ].join(' · '),
              style: theme.textTheme.bodySmall),
          const SizedBox(height: 10),
          LinearProgressIndicator(
            value: eintraege.isEmpty ? 0 : geschafft / eintraege.length,
            minHeight: 8,
            borderRadius: BorderRadius.circular(4),
          ),
          if (begonnen > 0) ...[
            const SizedBox(height: 4),
            Text('Begonnen: $begonnen', style: theme.textTheme.bodySmall),
          ],
          const SizedBox(height: 10),
          for (final e in eintraege)
            _zeile(context, e, naechster),
        ],
      ),
    );
  }

  Widget _zeile(BuildContext context, PlanEintrag e, PlanEintrag? naechster) {
    final theme = Theme.of(context);
    final f = fortschritt[e.liste.nr];
    final dran = naechster != null && e.liste.nr == naechster.liste.nr;
    final angefangen = !e.geuebt && (f?.begonnen ?? false);
    final teile = [
      e.vonEltern ? 'Eltern' : 'Klasse',
      if (dran) 'Als Nächstes',
      if (angefangen)
        'Begonnen: ${f!.geuebt} von ${f.gesamt} Karten geübt, ${f.sicher} sicher',
    ];
    return Card(
      key: ValueKey('plan-${e.liste.schluessel}'),
      child: ListTile(
        leading: Icon(
          e.geuebt
              ? Icons.check_circle
              : angefangen
                  ? Icons.timelapse
                  : Icons.radio_button_unchecked,
          color: e.geuebt
              ? Colors.green
              : angefangen
                  ? Colors.orange
                  : null,
        ),
        title: Text(e.liste.anzeigeTitel),
        subtitle: Text(teile.join(' · ')),
        trailing: widget.favoritUmschalten == null
            ? const Icon(Icons.chevron_right)
            : IconButton(
                tooltip: _fav.contains(e.liste.schluessel)
                    ? 'Nicht mehr oben'
                    : 'Oben anheften',
                onPressed: () async {
                  final neu = await widget.favoritUmschalten!(e.liste);
                  if (mounted) setState(() => _fav = {...neu});
                },
                icon: Icon(
                    _fav.contains(e.liste.schluessel)
                        ? Icons.star
                        : Icons.star_border,
                    color: _fav.contains(e.liste.schluessel)
                        ? Colors.amber[700]
                        : theme.hintColor),
              ),
        onTap: () => _oeffnen(e.liste),
      ),
    );
  }
}
