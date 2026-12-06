import 'package:flutter/material.dart';
import 'package:heftpilot/utilities/demo.dart';
import 'package:heftpilot/utilities/inhalte.dart';
import 'package:heftpilot/utilities/zugaenge.dart';
import 'package:heftpilot/widgets/meine_klassen.dart' show klassenText;

/// "Meine Klassen", a page under the parents' area: the classes on this
/// device with a radio button each (a tap on the row switches to the class),
/// rename and remove in the menu of the row, and ways to add a class (QR
/// code, demo class). The parents' PIN was entered already.
class MeineKlassenSeite extends StatefulWidget {
  /// The two ways to connect another class (the parents' area owns them):
  /// the account in the app, and the QR code. The list is read again
  /// afterwards.
  final Future<void> Function() onKonto;
  final Future<void> Function() onQr;
  const MeineKlassenSeite(
      {super.key, required this.onKonto, required this.onQr});

  @override
  State<MeineKlassenSeite> createState() => _MeineKlassenSeiteState();
}

class _MeineKlassenSeiteState extends State<MeineKlassenSeite> {
  List<KlassenEintrag> klassen = [];
  String? aktiv;
  bool beschaeftigt = false;

  @override
  void initState() {
    super.initState();
    laden();
  }

  Future<void> laden() async {
    var liste = <KlassenEintrag>[];
    KlassenEintrag? a;
    try {
      liste = await Zugaenge.laden();
      a = await Zugaenge.aktiv();
    } catch (_) {
      // no secure storage (tests, web): no list
    }
    if (mounted) {
      setState(() {
        klassen = liste;
        aktiv = a?.kennung;
      });
    }
  }

  /// Runs [f] with a note in the snack bar; [beschaeftigt] blocks a second
  /// tap meanwhile.
  Future<void> _mitHinweis(String hinweis, Future<String?> Function() f) async {
    if (beschaeftigt) return;
    final meldungen = ScaffoldMessenger.of(context);
    setState(() => beschaeftigt = true);
    meldungen.showSnackBar(SnackBar(
        content: Text(hinweis), duration: const Duration(seconds: 30)));
    String? ergebnis;
    try {
      ergebnis = await f();
    } on InhalteFehler catch (e) {
      ergebnis = e.text;
    }
    meldungen.hideCurrentSnackBar();
    if (ergebnis != null) {
      meldungen.showSnackBar(SnackBar(content: Text(ergebnis)));
    }
    if (mounted) setState(() => beschaeftigt = false);
    await laden();
  }

  Future<void> wechseln(KlassenEintrag e) => _mitHinweis(
          'Klasse wird geladen …', () async {
        try {
          await Inhalte.klasseWechseln(e.kennung);
          return 'Jetzt aktiv: ${klassenText(e)}';
        } on InhalteFehler catch (f) {
          return 'Die Klasse wurde nicht gewechselt: ${f.text}';
        }
      });

  /// Name given on this device; empty goes back to the name of the server.
  Future<void> umbenennen(KlassenEintrag e) async {
    final eingabe = TextEditingController(text: e.eigenerName);
    final neu = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Klasse umbenennen'),
        content: TextField(
          controller: eingabe,
          autofocus: true,
          maxLength: 40,
          decoration: InputDecoration(
              labelText: 'Name auf diesem Gerät',
              hintText: e.name.isEmpty ? e.zugang.klasse : e.name),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Abbrechen')),
          FilledButton(
              onPressed: () => Navigator.pop(context, eingabe.text.trim()),
              child: const Text('Speichern')),
        ],
      ),
    );
    if (neu == null) return;
    await Zugaenge.aendern(e.kennung, (x) => x.kopie(eigenerName: neu));
    await laden();
  }

  /// Takes a class off the device: its access, its cached packages and, when
  /// it is the active one, its lists (another class takes over).
  Future<void> entfernen(KlassenEintrag e) async {
    final ok = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text('Klasse „${klassenText(e)}“ entfernen?'),
            content: const Text('Der Zugang und die gemerkten Listen der '
                'Klasse werden vom Gerät entfernt. Was dein Kind schon geübt '
                'hat (Lernstand, Stempel, Sterne), bleibt.'),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Abbrechen')),
              FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Entfernen')),
            ],
          ),
        ) ==
        true;
    if (!ok || !mounted) return;
    await _mitHinweis('Wird entfernt …', () async {
      if (aktiv == e.kennung) {
        await Inhalte.klasseAbmelden();
      } else {
        await Zugaenge.entfernen(e.kennung);
        await Inhalte.paketCacheLoeschen(e.zugang.klasse);
      }
      return null;
    });
  }

  /// "Klasse hinzufügen": the account in the app (no QR code needed on the
  /// same phone) or the QR code.
  Future<void> hinzufuegen() async {
    final weg = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Klasse hinzufügen'),
        children: [
          SimpleDialogOption(
            key: const ValueKey('klasse-hinzufuegen-konto'),
            onPressed: () => Navigator.pop(context, 'konto'),
            child: const ListTile(
                leading: Icon(Icons.manage_accounts),
                title: Text('Elternkonto in der App öffnen'),
                subtitle: Text('Anmelden und „Diese App verbinden“ wählen')),
          ),
          SimpleDialogOption(
            key: const ValueKey('klasse-hinzufuegen-qr'),
            onPressed: () => Navigator.pop(context, 'qr'),
            child: const ListTile(
                leading: Icon(Icons.qr_code_scanner),
                title: Text('QR-Code scannen'),
                subtitle: Text('Der Code steht im Elternkonto auf der Website')),
          ),
        ],
      ),
    );
    if (weg == 'konto') await widget.onKonto();
    if (weg == 'qr') await widget.onQr();
    await laden();
  }

  Future<void> demoEintragen() => _mitHinweis('Demo-Klasse wird geladen …',
      () async => 'Demo-Klasse: ${await Inhalte.demoEintragen()} Listen geladen');

  @override
  Widget build(BuildContext context) {
    final hatDemo = klassen.any((e) => Demo.istDemo(e.zugang));
    return Scaffold(
      appBar: AppBar(title: const Text('Meine Klassen')),
      body: ListView(
        padding: const EdgeInsets.all(8),
        children: [
          for (final e in klassen)
            ListTile(
              key: ValueKey('klasse-${e.kennung}'),
              leading: Icon(e.kennung == aktiv
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked),
              title: Row(children: [
                Flexible(child: Text(klassenText(e))),
                if (e.neu && e.kennung != aktiv)
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: Icon(Icons.circle,
                        key: ValueKey('klasse-neu-${e.kennung}'),
                        size: 12,
                        color: Theme.of(context).colorScheme.tertiary),
                  ),
              ]),
              subtitle: Text([
                e.kennung == aktiv ? 'aktiv' : 'zum Wechseln antippen',
                if (e.neu && e.kennung != aktiv)
                  'Neues – wird beim Wechseln geladen',
                if (e.gesperrtSeit != null) 'Zugang gilt nicht mehr',
                if (e.geraet.isNotEmpty) 'Gerät: ${e.geraet}',
              ].join(' · ')),
              onTap: e.kennung == aktiv ? null : () => wechseln(e),
              trailing: PopupMenuButton<String>(
                onSelected: (w) async {
                  if (w == 'name') await umbenennen(e);
                  if (w == 'entfernen') await entfernen(e);
                },
                itemBuilder: (context) => const [
                  PopupMenuItem(value: 'name', child: Text('Umbenennen')),
                  PopupMenuItem(value: 'entfernen', child: Text('Entfernen')),
                ],
              ),
            ),
          const Divider(),
          ListTile(
            key: const ValueKey('klasse-hinzufuegen'),
            leading: const Icon(Icons.qr_code_scanner),
            title: const Text('Klasse hinzufügen'),
            subtitle: const Text('Über dein Elternkonto in der App oder mit QR-Code'),
            onTap: hinzufuegen,
          ),
          if (!hatDemo)
            ListTile(
              key: const ValueKey('klasse-demo'),
              leading: const Icon(Icons.science),
              title: const Text('Demo-Klasse'),
              subtitle: const Text('${Demo.hinweis} – tippen zum Hinzufügen; '
                  'deine Klassen bleiben gemerkt'),
              onTap: demoEintragen,
            ),
        ],
      ),
    );
  }
}
