import 'package:flutter/material.dart';
import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/daten/inhalt.dart';
import 'package:heftpilot/utilities/breite.dart';
import 'package:heftpilot/utilities/inhalte.dart';
import 'package:heftpilot/utilities/probe.dart';
import 'package:heftpilot/widgets/elternkonto_seite.dart';
import 'package:heftpilot/widgets/listen_seite.dart';

/// The drafts a moderator tries out before approving them (parents' area,
/// behind the PIN). The children never see them: the lists are kept apart
/// from the class's and count in no statistic.
class ProbeSeite extends StatefulWidget {
  /// The app's access: with it a draft's page in the account opens signed in.
  final ServerZugang? zugang;
  const ProbeSeite({super.key, this.zugang});

  @override
  State<ProbeSeite> createState() => _ProbeSeiteState();
}

class _ProbeSeiteState extends State<ProbeSeite> {
  List<ProbeEintrag>? eintraege;
  List<Liste> listen = [];
  String? hinweis;

  @override
  void initState() {
    super.initState();
    _laden();
    _aufraeumen();
  }

  Future<void> _laden() async {
    final e = await Probe.eintraege();
    final l = await Ablage.probeListen();
    if (mounted) {
      setState(() {
        eintraege = e;
        listen = l;
      });
    }
  }

  /// Asks the server what became of the drafts (approved, rejected,
  /// changed) and shows what went away because it was approved.
  Future<void> _aufraeumen() async {
    final fertig = await Probe.aufraeumen();
    if (!mounted) return;
    if (fertig.isNotEmpty) {
      setState(() => hinweis = fertig.length == 1
          ? '„${fertig.first}“ ist freigegeben und steht jetzt bei den '
              'Listen der Klasse.'
          : '${fertig.length} Entwürfe sind freigegeben und stehen jetzt '
              'bei den Listen der Klasse.');
    }
    await _laden();
  }

  bool get zugangOk =>
      widget.zugang != null &&
      Inhalte.kontoAdresse(widget.zugang!.adresse) != null;

  /// The draft's page in the account (with "Freigeben"); signs in by itself.
  Future<void> _zumEntwurf(ProbeEintrag e) async {
    final z = widget.zugang;
    final konto = z == null ? null : Inhalte.kontoAdresse(z.adresse);
    if (z == null || konto == null) return;
    await Navigator.of(context).push(MaterialPageRoute(
        settings: const RouteSettings(name: breitRoute),
        builder: (_) => ElternkontoSeite(
            start: Uri.parse(konto),
            zugang: z,
            weiter: 'entwuerfe/${Uri.encodeComponent(e.entwurf)}')));
    if (mounted) _aufraeumen();
  }

  List<Liste> _listenVon(ProbeEintrag e) => [
        for (final l in listen)
          if (l.paket?.startsWith('${Liste.probePraefix}${e.entwurf}.') ?? false)
            l
      ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final alle = eintraege;
    return Scaffold(
      appBar: AppBar(title: const Text('Entwürfe ausprobieren')),
      body: alle == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(12),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Text(
                        'Hier probierst du Entwürfe aus, bevor du sie im Konto '
                        'freigibst. Die Kinder sehen sie nicht, und sie zählen '
                        'nicht für ihren Tag. Was du übst, bleibt für '
                        'dieselben Karten erhalten, auch nach der Freigabe. '
                        'Freigegebene und verworfene Entwürfe verschwinden hier '
                        'von selbst.',
                        style: theme.textTheme.bodyMedium),
                  ),
                ),
                if (hinweis != null)
                  Card(
                    color: theme.colorScheme.secondaryContainer,
                    child: ListTile(
                        leading: const Icon(Icons.check_circle),
                        title: Text(hinweis!)),
                  ),
                if (alle.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                        'Noch kein Entwurf auf diesem Gerät. Im Konto beim '
                        'Entwurf „In dieser App ausprobieren“ antippen.',
                        textAlign: TextAlign.center),
                  ),
                for (final e in alle) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 14, 8, 2),
                    child: Row(children: [
                      Expanded(
                          child: Text(e.titel,
                              style: theme.textTheme.titleMedium)),
                      IconButton(
                        tooltip: 'Vom Gerät entfernen',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () async {
                          await Probe.entfernen(e.entwurf);
                          await _laden();
                        },
                      ),
                    ]),
                  ),
                  if (zugangOk)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        icon: const Icon(Icons.fact_check),
                        label: const Text('Zum Entwurf (freigeben)'),
                        onPressed: () => _zumEntwurf(e),
                      ),
                    ),
                  for (final l in _listenVon(e))
                    Card(
                      child: ListTile(
                        leading: const Icon(Icons.science),
                        title: Text(l.anzeigeTitel),
                        subtitle: Text('Entwurf${e.pfad.isEmpty ? '' : ' · ${e.pfad}'}'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () async {
                          await Navigator.of(context)
                              .push(ListenSeite.route(l));
                          if (mounted) _laden();
                        },
                      ),
                    ),
                ],
              ],
            ),
    );
  }
}
