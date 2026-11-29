
import 'package:flutter/material.dart';
import 'package:heftpilot/widgets/pin_dialog.dart';
import 'package:heftpilot/utilities/reise.dart';
import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/main.dart';
import 'package:heftpilot/utilities/breite.dart';
import 'package:heftpilot/utilities/darstellung.dart';
import 'package:heftpilot/utilities/design.dart';
import 'package:heftpilot/utilities/vorlesen.dart';
import 'package:heftpilot/widgets/ausgeblendete_hefte_page.dart';
import 'package:heftpilot/widgets/eltern_page.dart';
import 'package:heftpilot/widgets/inhalte_page.dart';
import 'package:heftpilot/widgets/stimmen_hilfe_page.dart';
import 'package:url_launcher/url_launcher.dart';

/// A voice that needs the internet.
bool onlineStimme(Map<String, String> v) {
  final name = (v['name'] ?? '').toLowerCase();
  return name.contains('network') ||
      name.contains('online') ||
      ['1', 'true'].contains((v['network_required'] ?? '').toLowerCase());
}

/// Label of the reading speed (0.5 = normal speed of the system).
String tempoName(double wert) {
  if (wert < 0.3) return 'sehr langsam';
  if (wert < 0.45) return 'langsam';
  if (wert < 0.55) return 'normal';
  return 'schnell';
}

const datenschutzAdresse = 'https://www.heftpilot.de/datenschutz.html';
const impressumAdresse = 'https://www.heftpilot.de/impressum.html';

/// A page of the website in the system browser (in the browser preview a
/// new tab), not inside the app.
Future<void> webseiteOeffnen(String adresse) => launchUrl(Uri.parse(adresse),
    mode: LaunchMode.externalApplication, webOnlyWindowName: '_blank');

/// Settings: contents, parents' area, design, reading aloud, import.
class EinstellungenSeite extends StatefulWidget {
  const EinstellungenSeite({super.key});

  @override
  State<EinstellungenSeite> createState() => _EinstellungenSeiteState();
}

class _EinstellungenSeiteState extends State<EinstellungenSeite> {
  List<String> sprachen = ['de'];
  late double tempo = Vorlesen.aktuellesTempo;

  static const _einzug = EdgeInsets.only(left: 72, right: 24);
  static const _probe = {
    'de': ('Hallo! Heute üben wir zusammen Vokabeln.', 'de-DE'),
    'en': ('Hello! Nice to meet you.', 'en-GB'),
  };

  @override
  void initState() {
    super.initState();
    _sprachenLaden();
  }

  Future<void> _sprachenLaden() async {
    final titel = [for (final l in await Ablage.listen()) l.titel];
    if (mounted) setState(() => sprachen = Vorlesen.sprachenIn(titel));
  }

  Future<void> _oeffnen(Widget seite) async {
    await Navigator.of(context).push(textSeite(seite));
    if (mounted) setState(() => tempo = Vorlesen.aktuellesTempo);
  }

  Widget _abschnitt(String titel) => Padding(
        padding: const EdgeInsets.only(top: 24, bottom: 4),
        child: Text(titel,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium),
      );

  Future<void> _designWaehlen() async {
    final app = HeftpilotApp.of(context);
    final wahl = await showModalBottomSheet<ThemeMode>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (modus, symbol) in const [
              (ThemeMode.light, Icons.light_mode),
              (ThemeMode.dark, Icons.dark_mode),
              (ThemeMode.system, Icons.settings),
            ])
              ListTile(
                leading: Icon(symbol),
                title: Text(Design.name(modus)),
                onTap: () => Navigator.pop(context, modus),
              ),
          ],
        ),
      ),
    );
    if (wahl != null) await app?.designSetzen(wahl);
    if (mounted) setState(() {});
  }

  Future<void> _darstellungWaehlen() async {
    final wahl = await showModalBottomSheet<Stil>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (stil, symbol, text) in const [
              (Stil.verspielt, Icons.flight, 'Kacheln, Himmel, Konfetti'),
              (Stil.sachlich, Icons.view_list, 'Kompakte Listen, ruhige Farben'),
            ])
              ListTile(
                leading: Icon(symbol),
                title: Text(Darstellung.name(stil)),
                subtitle: Text(text),
                selected: stil == Darstellung.stil,
                onTap: () => Navigator.pop(context, stil),
              ),
          ],
        ),
      ),
    );
    if (wahl == null) return;
    await Darstellung.setzen(wahl);
    if (mounted) HeftpilotApp.of(context)?.neuZeichnen();
    if (mounted) setState(() {});
  }

  Future<void> _stimmeWaehlen(String sprache) async {
    final titel = sprache == 'de' ? 'Deutsche Stimme' : 'Englische Stimme';
    final (probeText, locale) = _probe[sprache]!;
    final stimmen = await Vorlesen.stimmenFuer(sprache);
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        builder: (context, scroll) => ListView(
          controller: scroll,
          children: [
            ListTile(
              title: Text(titel,
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: const Text('▶ zum Probehören, Name antippen zum '
                  'Auswählen. „online“-Stimmen klingen meist natürlicher, '
                  'brauchen aber Internet.'),
            ),
            ListTile(
              leading: const Icon(Icons.help_outline),
              title: const Text('Keine schöne Stimme dabei? So lädst du bessere'),
              onTap: () => Navigator.of(context)
                  .push(textSeite(const StimmenHilfePage())),
            ),
            ListTile(
              title: const Text('Standard des Handys'),
              onTap: () async {
                await Vorlesen.stimmeSetzen(sprache, null);
                if (context.mounted) Navigator.pop(context);
              },
            ),
            for (final v in stimmen)
              ListTile(
                title: Text(v['name'] ?? ''),
                subtitle: Text(
                    '${v['locale'] ?? ''}${onlineStimme(v) ? ' · online' : ''}'),
                trailing: IconButton(
                  tooltip: 'Probe hören',
                  icon: const Icon(Icons.play_arrow),
                  onPressed: () => Vorlesen().probe(probeText, locale, v),
                ),
                onTap: () async {
                  await Vorlesen.stimmeSetzen(sprache, v);
                  if (context.mounted) Navigator.pop(context);
                },
              ),
          ],
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  /// Kind or parents' device. To parents' only with the PIN (else a child
  /// could do it); back to the child's device needs nothing.
  Future<void> _geraetWechseln() async {
    if (ElternPin.elternGeraet) {
      await ElternPin.geraetSetzen(false);
      if (mounted) setState(() {});
      return;
    }
    if (!ElternPin.gesetzt) {
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Eltern-Gerät'),
          content: const Text('Dafür braucht es zuerst eine Eltern-PIN. '
              'Lege sie im Eltern-Bereich an.'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('OK')),
          ],
        ),
      );
      return;
    }
    final ok = await pinBestaetigen(context,
        titel: 'Eltern-Gerät',
        text: 'Auf einem Eltern-Gerät fragt die App nicht mehr nach der PIN. '
            'Das ist für dein eigenes Handy gedacht, nicht für das der Kinder.',
        knopf: 'Als Eltern-Gerät');
    if (!ok) return;
    await ElternPin.geraetSetzen(true);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final design = HeftpilotApp.of(context)?.design ?? ThemeMode.system;
    final autoAn = Vorlesen.autoAn;
    final fremd = [for (final s in sprachen) if (s != 'de') s];
    return Scaffold(
      appBar: AppBar(title: const Text('Einstellungen')),
      body: ListView(
        children: [
          _abschnitt('Optionen'),
          ListTile(
            leading: const Icon(Icons.cloud_download),
            title: const Text('Inhalte vom Server'),
            subtitle: const Text('Neue Listen laden und aktualisieren'),
            onTap: () async {
              await _oeffnen(const InhaltePage());
              await _sprachenLaden();
            },
          ),
          ListTile(
            leading: const Icon(Icons.family_restroom),
            title: const Text('Eltern-Bereich'),
            subtitle: const Text('Heftseiten pflegen (Zugriff auf den '
                'Server), Klasse verbinden, Fortschritt, Belohnungen – mit PIN'),
            onTap: () => _oeffnen(const ElternPage()),
          ),
          ListTile(
            leading: const Icon(Icons.phone_android),
            title: const Text('Dieses Gerät'),
            subtitle: Text(ElternPin.elternGeraet
                ? 'Eltern-Gerät – ohne PIN im Eltern-Bereich'
                : 'Kind-Gerät – der Eltern-Bereich fragt nach der PIN'),
            onTap: _geraetWechseln,
          ),
          ListTile(
            leading: const Icon(Icons.palette),
            title: const Text('Design'),
            subtitle: Text(Design.name(design)),
            onTap: _designWaehlen,
          ),
          ListTile(
            leading: const Icon(Icons.dashboard_customize),
            title: const Text('Darstellung'),
            subtitle: Text(Darstellung.name(Darstellung.stil)),
            onTap: _darstellungWaehlen,
          ),
          ListTile(
            leading: const Icon(Icons.visibility_off),
            title: const Text('Ausgeblendete Hefte'),
            subtitle: const Text('Hefte, die auf der Startseite fehlen'),
            onTap: () => _oeffnen(const AusgeblendeteHeftePage()),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.record_voice_over),
            title: const Text('Automatisch vorlesen'),
            subtitle: const Text(
                'Aus: nichts wird von selbst vorgelesen, 🔊 geht weiter'),
            value: autoAn,
            onChanged: (wert) async {
              await Vorlesen.autoAnSetzen(wert);
              setState(() {});
            },
          ),
          for (final (seite, titel, untertitel) in const [
            (Seite.vorne, 'Vorderseite (Frage)', 'Frage beim Erscheinen der Karte'),
            (Seite.hinten, 'Rückseite (Antwort)',
                'Antwort beim Umdrehen der Karteikarte'),
          ])
            SwitchListTile(
              contentPadding: _einzug,
              title: Text(titel),
              subtitle: Text(untertitel),
              value: autoAn && (Vorlesen.autoSeite[seite] ?? true),
              onChanged: autoAn
                  ? (wert) async {
                      await Vorlesen.autoSeiteSetzen(seite, wert);
                      setState(() {});
                    }
                  : null,
            ),
          for (final s in [...fremd..sort(), 'de'])
            SwitchListTile(
              contentPadding: _einzug,
              title: Text('${Vorlesen.sprachNamen[s]} automatisch vorlesen'),
              subtitle: Text(s == 'de'
                  ? 'Deutsche Wörter, Antworten und Lernkarten der Sachfächer'
                  : '${Vorlesen.sprachNamen[s]}e Wörter'),
              value: autoAn && Vorlesen.autoSprache(s),
              onChanged: autoAn
                  ? (wert) async {
                      await Vorlesen.autoSetzen(s, wert);
                      setState(() {});
                    }
                  : null,
            ),
          ListTile(
            leading: const Icon(Icons.speed),
            title: const Text('Vorlese-Tempo'),
            subtitle: Slider(
              min: 0.2,
              max: 0.7,
              divisions: 10,
              value: tempo.clamp(0.2, 0.7),
              label: tempoName(tempo),
              onChanged: (wert) => setState(() => tempo = wert),
              onChangeEnd: (wert) async {
                await Vorlesen.tempoSetzen(wert);
                await Vorlesen().sprechen('Hello, how are you?', sprache: 'en-GB');
              },
            ),
            trailing: IconButton(
              tooltip: 'Probe hören',
              icon: const Icon(Icons.play_arrow),
              onPressed: () =>
                  Vorlesen().sprechen('Hello, how are you?', sprache: 'en-GB'),
            ),
          ),
          for (final s in const ['de', 'en'])
            ListTile(
              leading: const Icon(Icons.chat_bubble_outline),
              title: Text(s == 'de' ? 'Deutsche Stimme' : 'Englische Stimme'),
              subtitle: Text(Vorlesen.stimmen[s]?['name'] ?? 'Standard des Handys'),
              onTap: () => _stimmeWaehlen(s),
            ),
          ListTile(
            leading: const Icon(Icons.download_for_offline),
            title: const Text('Bessere Stimmen laden'),
            subtitle: const Text('Anleitung für Android und iPhone'),
            onTap: () => _oeffnen(const StimmenHilfePage()),
          ),
          _abschnitt('Über Heftpilot'),
          const ListTile(
            leading: Icon(Icons.code),
            title: Text('Eigener Quelltext'),
            subtitle: Text('Apache-2.0 – © 2026 Michael Steigemann'),
          ),
          ListTile(
            leading: const Icon(Icons.history_edu),
            title: const Text('Ursprung: QuizFlow'),
            subtitle: const Text('Heftpilot ist aus QuizFlow (GPL-3.0, '
                'github.com/douxxtech/QuizFlow) entstanden und wurde als '
                'eigene Arbeit neu geschrieben.'),
            onTap: () => launchUrl(Uri.parse('https://github.com/douxxtech/QuizFlow'),
                mode: LaunchMode.externalApplication),
          ),
          ListTile(
            leading: const Icon(Icons.description),
            title: const Text('Lizenzen'),
            subtitle: const Text('Verwendete Pakete und die Schrift Andika'),
            onTap: () => showLicensePage(
              context: context,
              applicationName: 'Heftpilot',
              applicationLegalese: '© 2026 Michael Steigemann – Apache-2.0',
            ),
          ),
          // asked for by the stores: the privacy policy within the app
          ListTile(
            leading: const Icon(Icons.privacy_tip_outlined),
            title: const Text('Datenschutz'),
            subtitle: const Text('www.heftpilot.de/datenschutz.html'),
            onTap: () => webseiteOeffnen(datenschutzAdresse),
          ),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: const Text('Impressum'),
            subtitle: const Text('www.heftpilot.de/impressum.html'),
            onTap: () => webseiteOeffnen(impressumAdresse),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}
