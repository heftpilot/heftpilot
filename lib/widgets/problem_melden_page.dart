import 'package:flutter/material.dart';
import 'package:heftpilot/utilities/fehlerlog.dart';
import 'package:heftpilot/utilities/inhalte.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// "Problem melden": shows what would be sent and hands it to the share
/// sheet, where the parents choose how and to whom. Nothing is sent by the
/// app itself.
class ProblemMeldenPage extends StatefulWidget {
  const ProblemMeldenPage({super.key});

  @override
  State<ProblemMeldenPage> createState() => _ProblemMeldenPageState();
}

class _ProblemMeldenPageState extends State<ProblemMeldenPage> {
  final notiz = TextEditingController();
  String bericht = '';
  bool laedt = true;

  /// Address of the imprint as the server said it; null: only sharing.
  String? adresse;

  /// What a mail link takes of the log.
  static const mailLog = 3500;

  @override
  void initState() {
    super.initState();
    _laden();
    Inhalte.kontakt().then((a) {
      if (mounted) setState(() => adresse = a);
    });
  }

  Future<void> _laden() async {
    final b = await Fehlerlog.bericht(notiz: notiz.text);
    if (mounted) {
      setState(() {
        bericht = b;
        laedt = false;
      });
    }
  }

  Future<void> _teilen() async {
    final text = await Fehlerlog.bericht(notiz: notiz.text);
    await Share.share(text, subject: 'Heftpilot – Problembericht');
  }

  /// Opens the mail app with the receiver, the subject and a shortened
  /// report; the parents read it and send it themselves.
  Future<void> _mail() async {
    final text = await Fehlerlog.bericht(notiz: notiz.text, maxLog: mailLog);
    final uri = Uri.parse('mailto:$adresse'
        '?subject=${Uri.encodeComponent('Heftpilot – Problembericht')}'
        '&body=${Uri.encodeComponent(text)}');
    final ok = await launchUrl(uri);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Keine Mail-App gefunden – bitte „Bericht teilen“ '
              'nehmen.')));
    }
  }

  Future<void> _loeschen() async {
    await Fehlerlog.loeschen();
    await _laden();
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Log gelöscht')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Problem melden')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Wenn etwas nicht klappt oder die App abgestürzt ist: '
              'Hier steht, was die App sich dazu gemerkt hat. Es sind keine '
              'Lerninhalte und keine Namen darin. Das Teilen-Fenster lässt '
              'dich wählen, wie und an wen der Bericht geht.'
              '${adresse == null ? '' : ' „Per Mail senden“ öffnet nur deine '
                  'Mail-App, abgeschickt wird erst dort.'}'
              ' Die App schickt von sich aus nichts.'),
          const SizedBox(height: 12),
          TextField(
            controller: notiz,
            maxLines: 3,
            onChanged: (_) => _laden(),
            decoration: const InputDecoration(
              labelText: 'Was ist passiert? (freiwillig)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            children: [
              if (adresse != null)
                FilledButton.icon(
                  onPressed: laedt ? null : _mail,
                  icon: const Icon(Icons.mail),
                  label: const Text('Per Mail senden'),
                ),
              OutlinedButton.icon(
                onPressed: laedt ? null : _teilen,
                icon: const Icon(Icons.ios_share),
                label: const Text('Bericht teilen'),
              ),
              TextButton(
                  onPressed: _loeschen, child: const Text('Log löschen')),
            ],
          ),
          const SizedBox(height: 16),
          Text('So sieht der Bericht aus:',
              style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 4),
          SelectableText(bericht,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
        ],
      ),
    );
  }
}
