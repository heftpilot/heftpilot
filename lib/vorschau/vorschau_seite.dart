import 'package:flutter/material.dart';
import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/daten/inhalt.dart';
import 'package:heftpilot/utilities/inhalte.dart';
import 'package:heftpilot/vorschau/vorschau.dart';
import 'package:heftpilot/widgets/listen_seite.dart';
import 'package:url_launcher/url_launcher.dart';

/// The slim band above every page of the preview.
class VorschauBand extends StatelessWidget {
  final Widget child;
  const VorschauBand({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final farben = Theme.of(context).colorScheme;
    return Column(
      children: [
        Material(
          color: farben.secondary,
          child: SafeArea(
            bottom: false,
            child: SizedBox(
              width: double.infinity,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text('Vorschau – nichts wird gespeichert',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: farben.onSecondary,
                        fontWeight: FontWeight.bold)),
              ),
            ),
          ),
        ),
        Expanded(
          // the band takes the top inset, the pages below must not again
          child: MediaQuery.removePadding(
              context: context, removeTop: true, child: child),
        ),
      ],
    );
  }
}

/// First page of the preview: loads the package of the preview and opens
/// the entry straight away; back from it, all lists of the package. No
/// navigation bar, no parents' area.
class VorschauSeite extends StatefulWidget {
  final Vorschau vorschau;
  const VorschauSeite({super.key, required this.vorschau});

  @override
  State<VorschauSeite> createState() => _VorschauSeiteState();
}

class _VorschauSeiteState extends State<VorschauSeite> {
  List<Liste>? listen;
  InhalteFehler? fehler;

  @override
  void initState() {
    super.initState();
    if (widget.vorschau.gueltig) _laden();
  }

  Future<void> _laden() async {
    setState(() {
      listen = null;
      fehler = null;
    });
    try {
      final v = await Inhalte.vorschauLaden(widget.vorschau.basis,
          eintrag: widget.vorschau.eintrag);
      final alle = await Ablage.listen();
      if (!mounted) return;
      setState(() => listen = alle);
      final ziel = eintragListe(alle, v.eintrag);
      if (ziel != null) await Navigator.of(context).push(ListenSeite.route(ziel));
    } on InhalteFehler catch (f) {
      if (mounted) setState(() => fehler = f);
    } on Exception catch (e) {
      if (mounted) setState(() => fehler = InhalteFehler('$e'));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Heftpilot')),
      body: !widget.vorschau.gueltig
          ? const _Hinweis(
              text: 'Diese Adresse ist keine Vorschau von Heftpilot.')
          : fehler != null
              ? _Fehler(fehler!, nochmal: _laden)
              : listen == null
                  ? const Center(child: CircularProgressIndicator())
                  : listen!.isEmpty
                      ? const _Hinweis(text: 'In dieser Vorschau gibt es keine Listen.')
                      : ListView(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          children: [
                            for (final l in listen!)
                              ListTile(
                                leading: const Icon(Icons.style),
                                title: Text(l.anzeigeTitel),
                                subtitle: l.datum == null ? null : Text(l.datum!),
                                trailing: const Icon(Icons.chevron_right),
                                onTap: () => Navigator.of(context)
                                    .push(ListenSeite.route(l)),
                              ),
                          ],
                        ),
    );
  }
}

/// The list that holds the entry (its document; for vocabulary a page of
/// the subject's list); null when there is none or no entry was asked for.
Liste? eintragListe(List<Liste> listen, String? eintrag) {
  if (eintrag == null) return null;
  for (final l in listen) {
    if (l.dokumente.contains(eintrag)) return l;
  }
  return null;
}

class _Hinweis extends StatelessWidget {
  final String text;
  const _Hinweis({required this.text});

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(text, textAlign: TextAlign.center),
        ),
      );
}

/// What the server said: not logged in (with the way to the login), the
/// draft still has errors (listed), or another problem (try again).
class _Fehler extends StatelessWidget {
  final InhalteFehler fehler;
  final VoidCallback nochmal;
  const _Fehler(this.fehler, {required this.nochmal});

  @override
  Widget build(BuildContext context) {
    final f = fehler;
    final vf = f is VorschauFehler ? f : null;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Icon(vf?.anmelden ?? false ? Icons.lock : Icons.error_outline, size: 48),
        const SizedBox(height: 12),
        Text(f.text,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        if (vf != null && vf.fehler.isNotEmpty) ...[
          const SizedBox(height: 12),
          for (final z in vf.fehler)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text('• $z'),
            ),
        ],
        const SizedBox(height: 20),
        if (vf?.anmelden ?? false)
          FilledButton.icon(
            icon: const Icon(Icons.login),
            label: const Text('Anmelden'),
            onPressed: () => launchUrl(Uri.base.resolve(Vorschau.anmelden),
                // the whole page, also when the preview is in an iframe
                webOnlyWindowName: '_top'),
          )
        else if (vf?.status != 404 && vf?.status != 409)
          OutlinedButton.icon(
            icon: const Icon(Icons.refresh),
            label: const Text('Nochmal laden'),
            onPressed: nochmal,
          ),
      ],
    );
  }
}
