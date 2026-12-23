import 'package:flutter/material.dart';
import 'package:heftpilot/daten/inhalt.dart';
import 'package:heftpilot/utilities/darstellung.dart';
import 'package:heftpilot/utilities/meldungen.dart';
import 'package:heftpilot/widgets/beleg_zeile.dart';

/// "Hier stimmt was nicht": shown after the answer, next to "Weiter". The
/// child picks one of a few fixed reasons; the report stays on the device
/// until the parents pass it on. It is no answer: learning progress, stamps
/// and repeats stay as they are. Hidden when the parents switched it off,
/// for lists with `meldeknopf: aus`, for cards that are not stored and for
/// drafts being tried out.
///
/// On a card with a deliberately wrong answer ([Karte.kiFehler]) it looks and
/// works the same, but stores nothing: [onKiErkannt] tells the page, which
/// shows the solution ([KiAufloesung]).
class MeldeKnopf extends StatefulWidget {
  final Karte karte;
  final VoidCallback? onKiErkannt;
  const MeldeKnopf({super.key, required this.karte, this.onKiErkannt});

  /// The four fixed reasons in a bottom sheet; null when dismissed.
  static Future<MeldeGrund?> grundWaehlen(BuildContext context) =>
      showModalBottomSheet<MeldeGrund>(
        context: context,
        showDragHandle: true,
        builder: (context) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text('Was stimmt nicht?',
                    style: Theme.of(context).textTheme.titleMedium),
              ),
              for (final g in MeldeGrund.values)
                ListTile(
                  title: Text(g.text),
                  onTap: () => Navigator.pop(context, g),
                ),
            ],
          ),
        ),
      );

  @override
  State<MeldeKnopf> createState() => _MeldeKnopfState();
}

class _MeldeKnopfState extends State<MeldeKnopf> {
  MeldeOrt? ort;
  bool gemeldet = false;
  bool get _ki => widget.karte.kiAktiv;

  @override
  void initState() {
    super.initState();
    _laden();
  }

  Future<void> _laden() async {
    if (!Meldungen.an) return;
    final o = await Meldungen.ort(widget.karte);
    final schon =
        !_ki && o != null && await Meldungen.schonGemeldet(widget.karte, o);
    if (mounted) {
      setState(() {
        ort = o;
        gemeldet = schon;
      });
    }
  }

  Future<void> _melden() async {
    final o = ort;
    if (o == null) return;
    final grund = await MeldeKnopf.grundWaehlen(context);
    if (grund == null || !mounted) return;
    if (_ki) {
      // found the deliberate mistake: nothing is stored
      setState(() => gemeldet = true);
      widget.onKiErkannt?.call();
      return;
    }
    await Meldungen.melden(widget.karte, o, grund);
    if (!mounted) return;
    setState(() => gemeldet = true);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(
          content: Text('Danke, gut aufgepasst! '
              'Deine Eltern geben das an die Klasse weiter.')));
  }

  @override
  Widget build(BuildContext context) {
    final o = ort;
    if (!Meldungen.an || o == null || !(o.meldeknopf || _ki)) {
      return const SizedBox.shrink();
    }
    return Align(
      alignment: Alignment.centerRight,
      child: TextButton.icon(
        onPressed: gemeldet ? null : _melden,
        icon: Icon(gemeldet ? Icons.check : Icons.flag_outlined),
        label: Text(gemeldet ? 'Gemeldet' : 'Hier stimmt was nicht'),
      ),
    );
  }
}

/// What happens on a card with a deliberately wrong answer: the texts, the
/// panel and the note before "Weiter".
class KiHinweis {
  static const _erkanntText =
      'Gut erkannt! Diesen Fehler hat die KI absichtlich '
      'eingebaut. Merke dir: Eine KI macht nicht immer alles richtig – '
      'vergleiche mit deinem Heft.';

  static String get erkannt =>
      Darstellung.text('⭐ $_erkanntText', _erkanntText);

  static const selbstRichtig =
      'Richtig – und du hast gemerkt, dass die KI sich geirrt hat!';

  static String achtung(KiFehler k) => 'Achtung: Hier hatte die KI '
      'absichtlich einen Fehler versteckt. Richtig ist: ${k.richtig}'
      '${k.heftstelle.trim().isEmpty ? '' : ' (${k.heftstelle.trim()})'}. '
      'Die KI macht nicht immer alles richtig.';

  /// Before "Weiter" on a card whose mistake was neither reported nor
  /// answered: said once, no deduction.
  static Future<void> achtungZeigen(BuildContext context, Karte k) async {
    final ki = k.kiFehler;
    if (ki == null) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(achtung(ki)),
        actions: [
          FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Weiter')),
        ],
      ),
    );
  }

  /// Once, when the parents switched the hidden errors on: before the first
  /// practice after that.
  static Future<void> einmalSagen(BuildContext context) async {
    if (!await Meldungen.kiHinweisFaellig() || !context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        content: const Text(Meldungen.kiHinweisText),
        actions: [
          FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Verstanden')),
        ],
      ),
    );
  }
}

/// The panel under the answer: "Gut erkannt!" or "Richtig – du hast
/// gemerkt …", and the solution with reason and place in the book. Below it
/// a link for a real mistake besides the built-in one: it makes an ordinary
/// report of the card.
class KiAufloesung extends StatefulWidget {
  final Karte karte;

  /// The child tapped "Hier stimmt was nicht" (otherwise: it typed the
  /// right answer itself).
  final bool erkannt;
  const KiAufloesung({super.key, required this.karte, required this.erkannt});

  @override
  State<KiAufloesung> createState() => _KiAufloesungState();
}

class _KiAufloesungState extends State<KiAufloesung> {
  bool gemeldet = false;

  Future<void> _melden() async {
    final o = await Meldungen.ort(widget.karte);
    if (o == null || !mounted) return;
    final grund = await MeldeKnopf.grundWaehlen(context);
    if (grund == null || !mounted) return;
    await Meldungen.melden(widget.karte, o, grund);
    if (!mounted) return;
    setState(() => gemeldet = true);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(
          content: Text('Danke, gut aufgepasst! '
              'Deine Eltern geben das an die Klasse weiter.')));
  }

  @override
  Widget build(BuildContext context) {
    final ki = widget.karte.kiFehler;
    if (ki == null) return const SizedBox.shrink();
    return Card(
      color: Theme.of(context).colorScheme.tertiaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.erkannt ? KiHinweis.erkannt : KiHinweis.selbstRichtig,
                style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            Text(ki.aufloesung),
            BelegText(karte: widget.karte),
            if (Meldungen.an)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: gemeldet ? null : _melden,
                  child: Text(gemeldet
                      ? 'Gemeldet ✓'
                      : 'Stimmt sonst noch etwas nicht? ⚑'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
