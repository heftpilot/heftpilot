import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:heftpilot/utilities/demo.dart';
import 'package:heftpilot/utilities/inhalte.dart';
import 'package:heftpilot/utilities/meldungen.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// "Gemeldete Fehler": the cards the child marked with "Hier stimmt was
/// nicht". The parents look at them, delete single ones (say after a look
/// into the exercise book) and pass the rest on to the moderators of the
/// class via the share sheet. Nothing is sent by the app itself.
class MeldungenSeite extends StatefulWidget {
  const MeldungenSeite({super.key});

  @override
  State<MeldungenSeite> createState() => _MeldungenSeiteState();
}

class _MeldungenSeiteState extends State<MeldungenSeite> {
  List<Meldung> meldungen = [];
  bool laedt = true;

  /// Address of the imprint as the server said it; null: only sharing.
  String? adresse;

  /// Page of the account for handing in the file; null: not possible
  /// (demo class, no access).
  Uri? einreichen;

  /// What a mail link takes of the report.
  static const mailZeichen = 3500;

  @override
  void initState() {
    super.initState();
    _laden();
    Inhalte.kontakt().then((a) {
      if (mounted) setState(() => adresse = a);
    });
    Inhalte.zugang().then((z) {
      if (mounted) setState(() => einreichen = Meldungen.einreichAdresse(z));
    });
  }

  Future<void> _laden() async {
    final m = await Meldungen.alle();
    if (mounted) {
      setState(() {
        meldungen = m;
        laedt = false;
      });
    }
  }

  /// Hands over the reports as a file for the account page (one file per
  /// class and 200 reports).
  Future<void> _datei() async {
    final tmp = await getTemporaryDirectory();
    final dateien = <XFile>[];
    var i = 0;
    for (final inhalt in Meldungen.exportDateien(meldungen)) {
      i++;
      final f = File('${tmp.path}/heftpilot-meldungen-$i.json');
      await f.writeAsString(inhalt);
      dateien.add(XFile(f.path, mimeType: 'application/json'));
    }
    await Share.shareXFiles(dateien, subject: 'Heftpilot – gemeldete Fehler');
  }

  /// Opens the page of the account where the parents pick the shared file.
  /// The reports themselves never go into the address.
  Future<void> _einreichen() async {
    final ok = await launchUrl(einreichen!, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Der Browser ließ sich nicht öffnen.')));
    }
  }

  /// The readable text, for chat or mail.
  Future<void> _teilen() async {
    await Share.share(Meldungen.bericht(meldungen),
        subject: 'Heftpilot – gemeldete Fehler');
  }

  /// Opens the mail app with the receiver and the report; the parents read
  /// it and send it themselves.
  Future<void> _mail() async {
    var text = Meldungen.bericht(meldungen);
    if (text.length > mailZeichen) text = text.substring(0, mailZeichen);
    final uri = Uri.parse('mailto:$adresse'
        '?subject=${Uri.encodeComponent('Heftpilot – gemeldete Fehler')}'
        '&body=${Uri.encodeComponent(text)}');
    final ok = await launchUrl(uri);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Keine Mail-App gefunden – bitte „Teilen“ nehmen.')));
    }
  }

  Future<void> _loeschen(Meldung m) async {
    await Meldungen.loeschen(m.kennung);
    await _laden();
  }

  Future<void> _alleLoeschen() async {
    final ja = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Alle Meldungen löschen?'),
        content: const Text('Das lässt sich nicht rückgängig machen.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Abbrechen')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Löschen')),
        ],
      ),
    );
    if (ja != true) return;
    await Meldungen.alleLoeschen();
    await _laden();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Gemeldete Fehler')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Wenn dein Kind meint, dass bei einer Karte etwas nicht '
              'stimmt, steht es hier: die Frage und der Grund, den es '
              'gewählt hat. Es sind keine Namen und keine Antworten des '
              'Kindes darin. Schau bei Bedarf ins Heft; was nicht stimmt, '
              'kannst du löschen. Den Rest gibst du an die Moderatoren der '
              'Klasse weiter: Erst „Als Datei teilen“ (zum Beispiel an dich '
              'selbst oder in deine Ablage), dann „Im Elternkonto '
              'einreichen“ und die Datei dort auswählen.'
              '${adresse == null ? '' : ' „Per Mail senden“ öffnet nur deine '
                  'Mail-App, abgeschickt wird erst dort.'}'
              ' Die App schickt von sich aus nichts.'),
          const SizedBox(height: 12),
          if (!laedt && meldungen.isEmpty)
            const Text('Bisher hat dein Kind nichts gemeldet.'),
          if (meldungen.isNotEmpty)
            Wrap(
              spacing: 12,
              children: [
                if (einreichen != null &&
                    Meldungen.exportDateien(meldungen).isNotEmpty)
                  FilledButton.icon(
                    onPressed: _einreichen,
                    icon: const Icon(Icons.open_in_browser),
                    label: const Text('Im Elternkonto einreichen'),
                  ),
                if (adresse != null)
                  OutlinedButton.icon(
                    onPressed: _mail,
                    icon: const Icon(Icons.mail),
                    label: const Text('Per Mail senden'),
                  ),
                if (Meldungen.exportDateien(meldungen).isNotEmpty)
                  OutlinedButton.icon(
                    onPressed: _datei,
                    icon: const Icon(Icons.ios_share),
                    label: const Text('Als Datei teilen'),
                  ),
                OutlinedButton.icon(
                  onPressed: _teilen,
                  icon: const Icon(Icons.notes),
                  label: const Text('Als Text teilen'),
                ),
                TextButton(
                    onPressed: _alleLoeschen,
                    child: const Text('Alle löschen')),
              ],
            ),
          if (meldungen.any((m) => m.klasse == Demo.klasse))
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text('Meldungen aus der Demo-Klasse werden nicht als '
                  'Datei weitergegeben: In der Demo-Klasse gibt es keine '
                  'Moderatoren.'),
            ),
          const SizedBox(height: 8),
          for (final m in meldungen)
            Card(
              child: ListTile(
                title: Text(m.frage),
                subtitle: Text('${m.grund.text}\n${m.titel} · ${m.datum}'),
                isThreeLine: true,
                trailing: IconButton(
                  tooltip: 'Löschen',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => _loeschen(m),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
