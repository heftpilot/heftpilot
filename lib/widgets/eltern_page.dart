import 'package:flutter/foundation.dart' show ValueListenable, kIsWeb;
import 'package:flutter/material.dart';
import 'package:heftpilot/utilities/wochenplan.dart';
import 'package:heftpilot/utilities/wortkasten.dart';
import 'package:flutter/services.dart';
import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/main.dart';
import 'package:heftpilot/utilities/belohnungen.dart';
import 'package:heftpilot/utilities/breite.dart';
import 'package:heftpilot/utilities/demo.dart';
import 'package:heftpilot/utilities/elternkonto.dart';
import 'package:heftpilot/utilities/fehlerlog.dart';
import 'package:heftpilot/utilities/zugaenge.dart';
import 'package:heftpilot/widgets/meine_klassen.dart' show klassenText;
import 'package:heftpilot/widgets/meine_klassen_seite.dart';
import 'package:heftpilot/utilities/inhalte.dart';
import 'package:heftpilot/utilities/lernhilfe.dart';
import 'package:heftpilot/utilities/nutzung.dart';
import 'package:heftpilot/utilities/probe.dart';
import 'package:heftpilot/utilities/medien.dart';
import 'package:heftpilot/utilities/meldungen.dart';
import 'package:heftpilot/utilities/reise.dart';
import 'package:heftpilot/utilities/runden.dart';
import 'package:heftpilot/utilities/statistik_laden.dart';
import 'package:heftpilot/utilities/uebungsuhr.dart';
import 'package:heftpilot/utilities/verbinden.dart';
import 'package:heftpilot/utilities/vorlesen.dart';
import 'package:heftpilot/widgets/elternkonto_seite.dart';
import 'package:heftpilot/widgets/faecher_page.dart';
import 'package:heftpilot/widgets/listen_seite.dart';
import 'package:heftpilot/widgets/meldungen_seite.dart';
import 'package:heftpilot/widgets/probe_seite.dart';
import 'package:heftpilot/widgets/problem_melden_page.dart';
import 'package:heftpilot/widgets/qr_scan_seite.dart';
import 'package:heftpilot/widgets/statistik_page.dart';
import 'package:url_launcher/url_launcher.dart';

/// Whether the parents' account opens in a web view in the app; the browser
/// preview has none (replaceable in tests).
bool elternkontoInApp = !kIsWeb;

/// Reads what the child practised (replaceable in tests).
Future<StatistikDaten> Function() elternStatistikLader = StatistikDaten.laden;

/// Parents' area behind a PIN of 4 or 6 digits: learning aid and rewards.
class ElternPage extends StatefulWidget {
  /// A code that came in as a link (`heftpilot://verbinden?…`): handed in
  /// as soon as the PIN was entered.
  final VerbindenCode? verbinden;

  /// A page of the account that came in as a link
  /// (`heftpilot://konto?weiter=…`, relative to the account's start page):
  /// opened as soon as the PIN was entered.
  final String? konto;

  /// A start code of a WhatsApp link (`https://…/konto/start/<code>`, or the
  /// clipboard of the first start): turned into a connect code after the PIN.
  final StartCode? start;
  const ElternPage({super.key, this.verbinden, this.konto, this.start});

  @override
  State<ElternPage> createState() => _ElternPageState();
}

class _ElternPageState extends State<ElternPage> {
  /// Counts the changes of this page; the pages below it listen (a pushed
  /// page is not rebuilt by this State's setState).
  final _aenderung = ValueNotifier<int>(0);

  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    _aenderung.value++;
  }

  @override
  void dispose() {
    _aenderung.dispose();
    super.dispose();
  }

  bool offen = false;
  String? ersteEingabe; // when setting a new PIN: first entry

  /// Length chosen for a new PIN (4 or 6); an existing PIN has its own.
  int neueLaenge = 4;
  String fehler = "";
  final pinController = TextEditingController();

  @override
  void initState() {
    super.initState();
    // a parents' device (loaded at the start of the app): no PIN
    if (ElternPin.elternGeraet) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !offen) geoeffnet();
      });
    }
    Reise.laden().then((_) {
      if (!mounted) return;
      setState(() {});
      // a parents' device: no PIN
      if (ElternPin.elternGeraet && !offen) geoeffnet();
    });
    serverLaden();
  }

  void pinPruefen(String eingabe) async {
    // the PIN asked for has the length of the stored one, a new one the
    // length that was chosen
    final neu = !ElternPin.gesetzt || pinAendern;
    if (eingabe.length != (neu ? neueLaenge : ElternPin.laenge ?? neueLaenge)) {
      return;
    }
    pinController.clear();
    if (neu) {
      // first use: choose the PIN, enter it twice
      if (ersteEingabe == null) {
        setState(() {
          ersteEingabe = eingabe;
          fehler = "";
        });
      } else if (ersteEingabe == eingabe) {
        await ElternPin.setzen(eingabe);
        pinAendern = false;
        if (mounted) geoeffnet();
      } else {
        setState(() {
          ersteEingabe = null;
          fehler = "Die PINs waren verschieden – bitte neu wählen.";
        });
      }
    } else {
      final v = await ElternPin.pruefen(eingabe);
      if (!mounted) return;
      if (v.richtig) {
        geoeffnet();
      } else {
        setState(() => fehler = v.warten == null
            ? "Falsche PIN"
            : "Zu oft falsch – nochmal ${ElternPin.wartezeitText(v.warten!)}");
      }
    }
  }

  /// "PIN vergessen?": a new PIN only together with deleting the
  /// statistics – otherwise the child could reset the PIN and read or clear
  /// the numbers unseen. Lists, progress and stamps stay.
  Future<void> pinVergessen() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("PIN vergessen?"),
        content: const Text("Eine neue PIN gibt es nur zusammen mit dem "
            "Löschen der Statistik (Lernzeit, Nutzung, was geübt wurde). "
            "Listen, Lernstand, Stempel und Belohnungen bleiben."),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text("Abbrechen")),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text("Statistik löschen und neue PIN")),
        ],
      ),
    );
    if (ok != true) return;
    await Ablage.statistikLoeschen();
    await StatistikSeit.neu();
    await ElternPin.entfernen();
    if (mounted) {
      setState(() {
        ersteEingabe = null;
        fehler = "";
      });
    }
  }

  /// The PIN was right: show the area; a code from a link is handed in now.
  void geoeffnet() {
    setState(() => offen = true);
    statistikLaden();
    probeZaehlen();
    belohnungenLaden();
    fehlerAnzahlLaden();
    meldungenAnzahlLaden();
    final code = widget.verbinden;
    if (code != null && !linkErledigt) {
      linkErledigt = true;
      verbindenAusfuehren(code);
    }
    final start = widget.start;
    if (start != null && !linkErledigt) {
      linkErledigt = true;
      startAusfuehren(start);
    }
    final seite = widget.konto;
    if (seite != null && !linkErledigt) {
      linkErledigt = true;
      kontoOeffnen(weiter: seite);
    }
  }

  bool linkErledigt = false;

  /// "PIN ändern": the old PIN stays until the new one was typed twice.
  bool pinAendern = false;

  Widget pinAbfrage() {
    final neu = !ElternPin.gesetzt || pinAendern;
    final laenge = neu ? neueLaenge : ElternPin.laenge ?? neueLaenge;
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        children: [
          const Icon(Icons.lock, size: 48),
          const SizedBox(height: 16),
          Text(
            neu
                ? (ersteEingabe == null
                    ? "${pinAendern ? "Neue " : "Eltern-"}PIN festlegen ($laenge Ziffern)"
                    : "PIN wiederholen")
                : "Eltern-PIN eingeben",
            style: Theme.of(context).textTheme.titleMedium,
          ),
          if (neu && ersteEingabe == null) ...[
            const SizedBox(height: 12),
            // 4 or 6 digits; a longer PIN is harder to guess
            SegmentedButton<int>(
              segments: [
                for (final n in Reise.pinLaengen)
                  ButtonSegment(value: n, label: Text("$n Stellen")),
              ],
              selected: {neueLaenge},
              onSelectionChanged: (wahl) => setState(() {
                neueLaenge = wahl.first;
                pinController.clear();
                fehler = "";
              }),
            ),
          ],
          const SizedBox(height: 16),
          SizedBox(
            width: 230,
            child: TextField(
              controller: pinController,
              autofocus: true,
              obscureText: true,
              maxLength: laenge,
              textAlign: TextAlign.center,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: const TextStyle(fontSize: 28, letterSpacing: 12),
              onChanged: pinPruefen,
            ),
          ),
          Text(fehler, style: const TextStyle(color: Colors.red)),
          if (!neu)
            TextButton(
                onPressed: pinVergessen, child: const Text("PIN vergessen?")),
          if (pinAendern)
            TextButton(
                onPressed: () => setState(() {
                      pinAendern = false;
                      ersteEingabe = null;
                      fehler = "";
                      offen = true;
                    }),
                child: const Text("Abbrechen – die alte PIN bleibt")),
        ],
      ),
    );
  }

  ServerZugang? server;

  /// What the child practised, for the summary at the top; null until read.
  StatistikDaten? statistik;

  int fehlerAnzahl = 0;

  /// Cards the child reported as wrong ("Gemeldete Fehler").
  int meldungenAnzahl = 0;

  /// How far each reward is (by the same order as Reise.belohnungen).
  List<BelohnungsStand> belohnungsStaende = [];

  Future<void> belohnungenLaden() async {
    final s = await Belohnungen.staende();
    if (mounted) setState(() => belohnungsStaende = s);
  }

  Future<void> fehlerAnzahlLaden() async {
    final n = await Fehlerlog.anzahl();
    if (mounted) setState(() => fehlerAnzahl = n);
  }

  Future<void> meldungenAnzahlLaden() async {
    final n = await Meldungen.anzahl();
    if (mounted) setState(() => meldungenAnzahl = n);
  }

  Future<void> statistikLaden() async {
    try {
      final d = await elternStatistikLader();
      if (mounted) setState(() => statistik = d);
    } on Exception {
      // the summary is a nicety: the page works without it
    }
  }

  /// The classes on this device ("Meine Klassen").
  List<KlassenEintrag> klassen = [];

  /// The access the account opens with (see [Elternkonto.kontoZugang]).
  ServerZugang? get kontoZugang =>
      Elternkonto.kontoZugang(server, [for (final e in klassen) e.zugang]);

  /// WhatsApp number of the instance for the active class (null: none).
  String? whatsappNr;

  Future<void> serverLaden() async {
    final z = await Inhalte.zugang();
    var liste = <KlassenEintrag>[];
    try {
      liste = await Zugaenge.laden();
    } catch (_) {
      // no secure storage (tests, web): the single access above
    }
    final wa = await Inhalte.whatsappNummer();
    if (mounted) {
      setState(() {
        server = z;
        klassen = liste;
        whatsappNr = wa;
      });
    }
  }

  /// Address, user and password of the content server (class folder).
  Future<void> serverBearbeiten() async {
    final adresse = TextEditingController(text: server?.adresse ?? "https://");
    final benutzer = TextEditingController(text: server?.benutzer ?? "");
    final passwort = TextEditingController(text: server?.passwort ?? "");
    String? meldung;
    var pruefe = false;
    final ergebnis = await showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialog) => AlertDialog(
          title: const Text("Inhalte-Server"),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: adresse,
                  keyboardType: TextInputType.url,
                  autocorrect: false,
                  decoration: const InputDecoration(
                      labelText: "Adresse der Klasse",
                      hintText: "https://www.heftpilot.de/<klasse>/"),
                ),
                TextField(
                  controller: benutzer,
                  autocorrect: false,
                  decoration: const InputDecoration(labelText: "Benutzer"),
                ),
                TextField(
                  controller: passwort,
                  obscureText: true,
                  autocorrect: false,
                  decoration: const InputDecoration(labelText: "Passwort"),
                ),
                if (meldung != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(meldung!),
                  ),
              ],
            ),
          ),
          actions: [
            if (server != null)
              TextButton(
                onPressed: () => Navigator.pop(context, "entfernen"),
                child: const Text("Abmelden"),
              ),
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text("Abbrechen")),
            FilledButton(
              onPressed: pruefe
                  ? null
                  : () async {
                      final falsch = Inhalte.adressePruefen(adresse.text);
                      if (falsch != null) {
                        setDialog(() => meldung = falsch);
                        return;
                      }
                      final alt = server;
                      await Inhalte.zugangSetzen(ServerZugang(
                          adresse.text.trim(),
                          benutzer.text.trim(),
                          passwort.text));
                      setDialog(() {
                        pruefe = true;
                        meldung = "Verbindung wird geprüft …";
                      });
                      try {
                        await Inhalte.katalog();
                        await Inhalte.vorigeKlasseEntfernen(
                            alt,
                            ServerZugang(adresse.text.trim(),
                                benutzer.text.trim(), passwort.text));
                        await Inhalte.fremdeKlassenEntfernen();
                        if (context.mounted) {
                          Navigator.pop(context,
                              "Verbunden. Die Listen lädst du auf der Startseite unter „Neue Inhalte“.");
                        }
                      } on InhalteFehler catch (f) {
                        await Inhalte.zugangSetzen(alt);
                        setDialog(() {
                          pruefe = false;
                          meldung = "${f.text} Nicht gespeichert.";
                        });
                      }
                    },
              child: const Text("Prüfen und speichern"),
            ),
          ],
        ),
      ),
    );
    if (ergebnis == "entfernen") {
      final klasse = server?.klasse ?? "";
      final ok = mounted &&
          await showDialog<bool>(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text("Von der Klasse abmelden?"),
                  content: Text("Der Zugang und die Listen der Klasse "
                      "${klasse.isEmpty ? "" : "„$klasse“ "}werden vom Gerät "
                      "entfernt. Was dein Kind schon geübt hat (Lernstand, "
                      "Stempel, Sterne), bleibt."),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text("Abbrechen")),
                    FilledButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text("Abmelden")),
                  ],
                ),
              ) ==
              true;
      if (ok) await Inhalte.klasseAbmelden();
    }
    await serverLaden();
    if (ergebnis != null && ergebnis != "entfernen" && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(ergebnis)));
    }
  }

  /// A start code: asks the server for a connect code, then connects.
  Future<void> startAusfuehren(StartCode start) async {
    final meldungen = ScaffoldMessenger.of(context);
    VerbindenCode code;
    try {
      code = await Inhalte.startEinloesen(start);
    } on InhalteFehler catch (e) {
      meldungen.showSnackBar(SnackBar(
          content: Text(e.text), duration: const Duration(seconds: 8)));
      return;
    }
    if (!mounted) return;
    await verbindenAusfuehren(code);
  }

  /// Hands a code in and enters the access it brings. The code is valid
  /// once, so nothing is sent a second time by itself.
  Future<void> verbindenAusfuehren(VerbindenCode code) async {
    final meldungen = ScaffoldMessenger.of(context);
    await serverLaden();
    meldungen.showSnackBar(const SnackBar(
        content: Text("Verbinde … die Inhalte werden geladen."),
        duration: Duration(seconds: 30)));
    String text;
    try {
      text = (await Inhalte.verbinden(code)).text;
    } on InhalteFehler catch (e) {
      text = e.text;
    }
    meldungen.hideCurrentSnackBar();
    meldungen.showSnackBar(
        SnackBar(content: Text(text), duration: const Duration(seconds: 8)));
    await serverLaden();
  }

  /// Scans the QR code of the account on heftpilot.de.
  ///
  /// No dialog of our own before the camera: a tap opens the scan page at
  /// once, and the system asks for the camera there (Apple 5.1.1(iv)). What
  /// the camera does is said in the menu item.
  Future<void> qrVerbinden() async {
    final ergebnis = await Navigator.of(context)
        .push<Object>(textSeite(const QrScanSeite()));
    if (!mounted) return;
    if (ergebnis is VerbindenCode) {
      await verbindenAusfuehren(ergebnis);
    } else if (ergebnis is QrVonHand) {
      await serverBearbeiten();
    }
  }

  /// Parents' account on the content server. In the app in a web view
  /// (upload pages of the exercise book, read entries, the QR code); without
  /// a class the account on heftpilot.de, where the QR code comes from. The
  /// browser preview opens it in the browser (a new tab).
  Widget elternkonto() {
    final konto =
        kontoZugang == null ? null : Inhalte.kontoAdresse(kontoZugang!.adresse);
    if (!elternkontoInApp) {
      return ListTile(
        leading: const Icon(Icons.manage_accounts),
        title: const Text("Elternkonto im Browser"),
        subtitle: Text(konto == null
            ? "Erst den Inhalte-Server einrichten"
            : "Hefteinträge lesen, Mails zu neuen Inhalten – "
                "Anmeldung per Link an deine Mailadresse"),
        trailing: const Icon(Icons.open_in_new),
        enabled: konto != null,
        onTap: konto == null
            ? null
            : () async {
                final ok = await launchUrl(Uri.parse(konto),
                    mode: LaunchMode.externalApplication);
                if (!ok && mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content:
                          Text("Browser lässt sich nicht öffnen: $konto")));
                }
              },
      );
    }
    return ListTile(
      leading: const Icon(Icons.manage_accounts),
      title: const Text("Heftseiten pflegen"),
      subtitle: const Text("Hochladen, abschreiben und freigeben "
          "(Moderatoren), Einträge lesen – dazu dein Konto und der QR-Code, "
          "Anmeldung mit dem Code aus der Mail"),
      trailing: const Icon(Icons.chevron_right),
      onTap: kontoOeffnen,
    );
  }

  /// The account in the web view, on its start page or on [weiter] (relative
  /// to it; from a link of a mail).
  Future<void> kontoOeffnen({String? weiter}) async {
    // from a link the area opens at once, before the access was read
    if (server == null) await serverLaden();
    if (!mounted) return;
    final konto =
        kontoZugang == null ? null : Inhalte.kontoAdresse(kontoZugang!.adresse);
    if (weiter != null && konto == null) {
      // a link without a class on this device: the account would not know us
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text("Die App ist noch mit keiner Klasse verbunden.")));
      }
      return;
    }
    // set before: after the account the app tells what is new
    final vorher = {for (final l in await Ablage.listen()) l.schluessel};
    if (!mounted) return;
    var eigeneMeldung = false;
    await Navigator.of(context).push(MaterialPageRoute(
        settings: const RouteSettings(name: breitRoute),
        builder: (_) => ElternkontoSeite(
              start: Uri.parse(konto ?? Elternkonto.standardAdresse),
              zugang: kontoZugang,
              weiter: weiter,
              onVerbinden: (code) {
                eigeneMeldung = true; // connecting brings its own message
                verbindenAusfuehren(code);
              },
            )));
    await probeZaehlen(); // drafts may have come from the account
    if (!eigeneMeldung) await nachKonto(vorher);
  }

  /// Drafts on the device (for the entry "Entwürfe ausprobieren").
  int probeAnzahl = 0;

  Future<void> probeZaehlen() async {
    final n = (await Probe.eintraege()).length;
    if (mounted && n != probeAnzahl) setState(() => probeAnzahl = n);
  }

  /// Back from the account: asks the server for new contents at once (an
  /// entry approved there is no longer waited for until the next hour) and
  /// says what came in, with a way to open it. A device without a class
  /// or with the demo class says why nothing of its own appears.
  Future<void> nachKonto(Set<String> vorher) async {
    final meldungen = ScaffoldMessenger.of(context);
    await serverLaden();
    final z = server;
    if (z == null || !mounted) return;
    if (Demo.istDemo(z)) {
      meldungen.showSnackBar(const SnackBar(
          duration: Duration(seconds: 8),
          content: Text("Diese App ist mit der Demo-Klasse verbunden. Was du "
              "im Konto für deine Klasse freigibst, erscheint hier erst, "
              "wenn du die App mit deiner Klasse verbindest.")));
      return;
    }
    try {
      final (pakete, _) = await Inhalte.jetztAktualisieren();
      if (pakete > 0) await Reise.laden();
    } on InhalteFehler {
      return; // offline: the start page asks again later
    }
    // the start page works out its lists again
    Wochenplan.geaendert.value++;
    final neu = [
      for (final l in await Ablage.listen())
        if (!vorher.contains(l.schluessel)) l
    ];
    if (neu.isEmpty || !mounted) return;
    final erste = neu.first;
    meldungen
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
          duration: const Duration(seconds: 12),
          content: Text(neu.length == 1
              ? "Neu: ${erste.titel}"
              : "Neu: ${erste.titel} und ${neu.length - 1} weitere"),
          action: SnackBarAction(
              label: "Öffnen",
              onPressed: () {
                if (mounted) {
                  Navigator.of(context).push(ListenSeite.route(erste));
                }
              })));
  }

  Future<void> belohnungBearbeiten({Belohnung? alt}) async {
    var art = alt?.art ?? BelohnungsArt.stempel;
    final wert = TextEditingController(text: alt?.wert.toString() ?? "");
    final wochen = TextEditingController(text: alt?.wochen.toString() ?? "1");
    final text = TextEditingController(text: alt?.text ?? "");
    String wertName(String a) => switch (a) {
          BelohnungsArt.lernzeit => "Minuten Lernzeit je Woche",
          BelohnungsArt.karten => "Wie viele Karten neu sicher?",
          BelohnungsArt.serie => "Wie viele Tage hintereinander?",
          _ => "Ab wie vielen Stempeln?",
        };
    final ergebnis = await showDialog<Belohnung>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialog) => AlertDialog(
          title: Text(alt == null ? "Neue Belohnung" : "Belohnung ändern"),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text("Wofür?"),
                const SizedBox(height: 4),
                RadioGroup<String>(
                  groupValue: art,
                  onChanged: (v) => setDialog(() => art = v ?? art),
                  child: Column(
                    children: [
                      for (final a in BelohnungsArt.alle)
                        RadioListTile<String>(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          value: a,
                          title: Text(BelohnungsArt.namen[a]!),
                        ),
                    ],
                  ),
                ),
                TextField(
                  controller: wert,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(labelText: wertName(art)),
                ),
                if (art == BelohnungsArt.lernzeit)
                  TextField(
                    controller: wochen,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                        labelText: "Wie viele Wochen hintereinander?"),
                  ),
                if (art == BelohnungsArt.karten ||
                    art == BelohnungsArt.serie ||
                    art == BelohnungsArt.lernzeit)
                  const Padding(
                    padding: EdgeInsets.only(top: 6),
                    child: Text("Gezählt wird ab heute.",
                        style: TextStyle(fontSize: 12)),
                  ),
                TextField(
                  controller: text,
                  decoration: const InputDecoration(
                      labelText: "Belohnung",
                      hintText: "z. B. Kino mit Papa 🎬"),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text("Abbrechen")),
            FilledButton(
              onPressed: () {
                final n = int.tryParse(wert.text);
                final w = int.tryParse(wochen.text) ?? 1;
                if (n == null || n < 1 || w < 1 || text.text.trim().isEmpty) {
                  return;
                }
                // a changed rule starts counting anew today
                final gleich = alt != null &&
                    alt.art == art &&
                    alt.wert == n &&
                    (art != BelohnungsArt.lernzeit || alt.wochen == w);
                Navigator.pop(
                    context,
                    Belohnung.regel(art, n, text.text.trim(),
                        wochen: art == BelohnungsArt.lernzeit ? w : 1,
                        seit: gleich ? alt.seit : tagText(Nutzung.jetzt()),
                        eingeloest: gleich && alt.eingeloest));
              },
              child: const Text("Speichern"),
            ),
          ],
        ),
      ),
    );
    if (ergebnis == null) return;
    final liste = [...Reise.belohnungen];
    if (alt != null) liste.remove(alt);
    liste.add(ergebnis);
    await Reise.belohnungenSetzen(liste);
    await belohnungenLaden();
  }

  /// The rule of a reward in short, for the list.
  String regelText(Belohnung b) => switch (b.art) {
        BelohnungsArt.lernzeit => b.wochen == 1
            ? "${b.wert} Minuten Lernzeit in einer Woche"
            : "${b.wochen} Wochen hintereinander je ${b.wert} Minuten",
        BelohnungsArt.karten => "${b.wert} Karten neu sicher",
        BelohnungsArt.serie => "${b.wert} Tage hintereinander das Tagesziel",
        _ => "ab ${b.wert} Stempeln",
      };

  /// Minus and plus around a small number (1 to 5).
  Widget _zaehler(int wert, Future<void> Function(int) setzen) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: const Icon(Icons.remove_circle_outline),
            onPressed: wert <= 1
                ? null
                : () async {
                    await setzen(wert - 1);
                    if (mounted) setState(() {});
                  },
          ),
          IconButton(
            icon: const Icon(Icons.add_circle_outline),
            onPressed: wert >= 5
                ? null
                : () async {
                    await setzen(wert + 1);
                    if (mounted) setState(() {});
                  },
          ),
        ],
      );

  /// Enters the demo class (example contents) or takes it away again.
  Future<void> demoUmschalten() async {
    final meldungen = ScaffoldMessenger.of(context);
    if (Demo.istDemo(server)) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text("Demo-Klasse entfernen?"),
          content: const Text("Die Beispiellisten werden vom Gerät entfernt "
              "und der Zugang gelöscht. Was dein Kind schon geübt hat "
              "(Lernstand, Stempel, Sterne), bleibt."),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text("Abbrechen")),
            FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text("Entfernen")),
          ],
        ),
      );
      if (ok != true) return;
      await Inhalte.demoEntfernen();
      await serverLaden();
      meldungen
          .showSnackBar(const SnackBar(content: Text("Demo-Klasse entfernt")));
      return;
    }
    meldungen.showSnackBar(
        const SnackBar(content: Text("Demo-Klasse wird geladen …")));
    try {
      final n = await Inhalte.demoEintragen();
      await serverLaden();
      meldungen.hideCurrentSnackBar();
      meldungen.showSnackBar(
          SnackBar(content: Text("Demo-Klasse: $n Listen geladen")));
    } on InhalteFehler catch (e) {
      meldungen.hideCurrentSnackBar();
      meldungen.showSnackBar(SnackBar(content: Text(e.text)));
    }
  }

  /// The child's week and cards at a glance; a tap opens the statistics.
  Widget fortschrittKarte() {
    final d = statistik;
    String n(int zahl, String eins, String viele) =>
        "$zahl ${zahl == 1 ? eins : viele}";
    String? zusammen;
    if (d != null) {
      final w = d.wochenListe.first;
      final b = d.bilanz;
      zusammen = "Diese Woche: ${n(w.tage, "Übungstag", "Übungstage")} · "
          "${w.minuten} Min. · ${n(w.runden, "Runde", "Runden")}\n"
          "${b.sicher} von ${b.gesamt} Karten sicher · ${b.faellig} fällig · "
          "${b.schwierig} schwierig";
    }
    return ListTile(
      leading: const Icon(Icons.bar_chart),
      title: const Text("Was wurde geübt"),
      subtitle: Text(
          zusammen ?? "Wochen, Fächer, Hefte, Themen und schwierige Karten"),
      isThreeLine: zusammen != null,
      trailing: const Icon(Icons.chevron_right),
      onTap: () async {
        await Navigator.of(context).push(textSeite(const StatistikPage()));
        if (mounted) setState(() {}); // numbers after "Statistik löschen"
        statistikLaden();
      },
    );
  }

  /// The tile to "Meine Klassen": the active class and how many there are.
  Widget meineKlassenKachel() {
    final aktiv = server == null ? null : KlassenEintrag.kennungVon(server!);
    final jetzt = [
      for (final e in klassen)
        if (e.kennung == aktiv) e
    ];
    final anzahl = klassen.length;
    // parked classes with new contents (found by the hourly check)
    final mitNeuem = [
      for (final e in klassen)
        if (e.neu && e.kennung != aktiv) e
    ];
    return ListTile(
      key: const ValueKey("eltern-meine-klassen"),
      leading: mitNeuem.isEmpty
          ? const Icon(Icons.school)
          : const Badge(
              key: ValueKey("eltern-meine-klassen-neu"),
              child: Icon(Icons.school)),
      title: const Text("Meine Klassen"),
      subtitle: Text(
          "${jetzt.isEmpty ? "" : "Jetzt aktiv: ${klassenText(jetzt.first)} · "}"
          "$anzahl ${anzahl == 1 ? "Klasse" : "Klassen"} – wechseln, "
          "hinzufügen, entfernen"
          "${mitNeuem.isEmpty ? "" : "\nNeues in ${mitNeuem.map(klassenText).join(", ")}"}"),
      isThreeLine: mitNeuem.isNotEmpty,
      trailing: const Icon(Icons.chevron_right),
      onTap: () async {
        await Navigator.of(context).push(textSeite(
            MeineKlassenSeite(onKonto: kontoOeffnen, onQr: qrVerbinden)));
        await serverLaden();
      },
    );
  }

  /// Class and contents: connecting, server, demo, subjects, account.
  List<Widget> klasseAbschnitt() {
    final theme = Theme.of(context);
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: Text("Klasse und Inhalte", style: theme.textTheme.titleMedium),
      ),
      ListTile(
        leading: const Icon(Icons.qr_code_scanner),
        title: const Text("Mit QR-Code verbinden"),
        subtitle: const Text(
            "Statt Adresse, Benutzer und Passwort einzutippen: den Code unter "
            "„App verbinden“ im Elternkonto scannen – die Kamera liest nur "
            "den Code, kein Bild wird gespeichert oder gesendet"),
        onTap: qrVerbinden,
      ),
      if (whatsappNr != null)
        ListTile(
          key: const ValueKey('eltern-whatsapp'),
          leading: const Icon(Icons.chat),
          title: const Text("Fotos per WhatsApp schicken"),
          subtitle: const Text(
              "Öffnet den Chat mit Heftpilot; dort Fotos aus dem Heft schicken"),
          onTap: () => launchUrl(Uri.parse(whatsappAdresse(whatsappNr!)),
              mode: LaunchMode.externalApplication),
        ),
      ListTile(
        leading: const Icon(Icons.dns),
        title: const Text("Inhalte-Server von Hand eingeben"),
        subtitle: Text(server == null
            ? "nicht eingerichtet"
            : "${server!.adresse}\nBenutzer: ${server!.benutzer}"),
        isThreeLine: server != null,
        trailing: const Icon(Icons.edit),
        onTap: serverBearbeiten,
      ),
      // with a class the demo class is part of "Meine Klassen"
      if (klassen.isEmpty)
        ListTile(
          leading: const Icon(Icons.science),
          title: const Text("Demo-Klasse"),
          subtitle: Text(Demo.istDemo(server)
              ? "${Demo.hinweis} – eingetragen, tippen zum Entfernen"
              : "${Demo.hinweis} – tippen zum Eintragen"),
          onTap: demoUmschalten,
        ),
      ListTile(
        leading: const Icon(Icons.school),
        title: const Text("Fächer"),
        subtitle: const Text("Welche Fächer der Klasse auf dem Gerät sind"),
        enabled: server != null,
        onTap: server == null
            ? null
            : () => Navigator.of(context).push(textSeite(const FaecherPage())),
      ),
      const Divider(),
    ];
  }

  /// A line of the main page that opens a page of its own; [kinder] builds
  /// the page (read again whenever this page calls setState).
  Widget untermenue({
    required String schluessel,
    required IconData icon,
    required String titel,
    required String info,
    bool dreizeilig = false,
    required List<Widget> Function(BuildContext) kinder,
    VoidCallback? danach,
  }) {
    return ListTile(
      key: ValueKey(schluessel),
      leading: Icon(icon),
      title: Text(titel),
      subtitle: Text(info),
      isThreeLine: dreizeilig,
      trailing: const Icon(Icons.chevron_right),
      onTap: () async {
        await Navigator.of(context).push(textSeite(
            _Unterseite(titel: titel, aenderung: _aenderung, kinder: kinder)));
        danach?.call();
      },
    );
  }

  List<Widget> fortschrittSeite(BuildContext context) => [
        fortschrittKarte(),
        ListTile(
          leading: const Icon(Icons.insights),
          title: Text("Runden insgesamt: ${Runden.rundenGesamt}"),
          subtitle: Text("an ${Runden.tageMitRunde} Tagen · "
              "heute ${Runden.heute()} · "
              "Serie ${Runden.serie()} Tage (ein freier Tag pro Woche zählt "
              "nicht als Pause). Bleibt auf diesem Gerät."),
        ),
        const Divider(),
        ListTile(
          leading: const Icon(Icons.approval),
          title: Text("Reisepass: ${Reise.stempel.length} Stempel"),
          subtitle: Text(Reise.stempel.isEmpty
              ? "Noch keine Kapitel geschafft"
              : "Zuletzt: ${Reise.stempel.last.stadt} – ${Reise.stempel.last.kapitel}"),
        ),
      ];

  List<Widget> belohnungenSeite(BuildContext context) => [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Text(
              "Für Stempel, Lernzeit je Woche, Karten neu sicher oder eine "
              "Serie von Tagen mit dem Tagesziel gibt es eine Belohnung von "
              "euch. Die App zeigt sie an und das Kind sieht sein Ziel; ihr "
              "hakt sie ab, wenn sie eingelöst ist."),
        ),
        for (final (i, b) in Reise.belohnungen.indexed)
          Builder(builder: (context) {
            final st = i < belohnungsStaende.length &&
                    identical(belohnungsStaende[i].belohnung, b)
                ? belohnungsStaende[i]
                : null;
            final erreicht = st?.erreicht ?? false;
            return CheckboxListTile(
              value: b.eingeloest,
              secondary: Text(
                  switch (b.art) {
                    BelohnungsArt.lernzeit => "⏱️",
                    BelohnungsArt.karten => "✅",
                    BelohnungsArt.serie => "🔥",
                    _ => "🛂",
                  },
                  style: const TextStyle(fontSize: 24)),
              title: Text(b.text),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(regelText(b)),
                  if (st != null) ...[
                    const SizedBox(height: 4),
                    LinearProgressIndicator(
                        value: st.anteil,
                        minHeight: 6,
                        borderRadius: BorderRadius.circular(3)),
                    const SizedBox(height: 2),
                    Text(erreicht
                        ? (b.eingeloest
                            ? "eingelöst"
                            : "erreicht – noch einlösen")
                        : st.noch),
                  ],
                ],
              ),
              onChanged: erreicht
                  ? (wert) async {
                      final liste = [...Reise.belohnungen];
                      liste[liste.indexOf(b)] =
                          b.eingeloestSetzen(wert ?? false);
                      await Reise.belohnungenSetzen(liste);
                      await belohnungenLaden();
                    }
                  : null,
            );
          }),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TextButton.icon(
              icon: const Icon(Icons.add),
              label: const Text("Belohnung hinzufügen"),
              onPressed: () => belohnungBearbeiten(),
            ),
            if (Reise.belohnungen.isNotEmpty)
              PopupMenuButton<Belohnung>(
                tooltip: "Ändern oder löschen",
                icon: const Icon(Icons.edit),
                itemBuilder: (context) => [
                  for (final b in Reise.belohnungen)
                    PopupMenuItem(value: b, child: Text(b.text)),
                ],
                onSelected: (b) async {
                  final aktion = await showDialog<String>(
                    context: context,
                    builder: (context) => SimpleDialog(
                      title: Text(b.text),
                      children: [
                        SimpleDialogOption(
                            onPressed: () => Navigator.pop(context, "aendern"),
                            child: const Text("Ändern")),
                        SimpleDialogOption(
                            onPressed: () => Navigator.pop(context, "loeschen"),
                            child: const Text("Löschen")),
                      ],
                    ),
                  );
                  if (aktion == "aendern") {
                    belohnungBearbeiten(alt: b);
                  } else if (aktion == "loeschen") {
                    await Reise.belohnungenSetzen(
                        [...Reise.belohnungen]..remove(b));
                    await belohnungenLaden();
                  }
                },
              ),
          ],
        ),
      ];

  List<Widget> uebenSeite(BuildContext context) => [
        ListTile(
          leading: const Icon(Icons.flag),
          title: const Text("Tagesziel"),
          subtitle: Text("${Runden.tagesziel} Runden am Tag"),
          trailing:
              _zaehler(Runden.tagesziel, (n) => Runden.tageszielSetzen(n)),
        ),
        ListTile(
          leading: const Icon(Icons.event_note),
          title: const Text("Eigener Wochenplan"),
          subtitle: Text(Wochenplan.eigen.isEmpty
              ? "Listen in fester Reihenfolge, mit denen „Los geht's“ "
                  "beginnt – nach dem Plan der Klasse"
              : "${Wochenplan.eigen.length} Listen"),
          onTap: _planWaehlen,
        ),
        ListTile(
          leading: const Icon(Icons.timer_outlined),
          title: const Text("Länge einer Runde"),
          subtitle: Text(Wortkasten.rundenGroesse <= Runden.kurzeRunde
              ? "Kurz: ${Runden.kurzeRunde} Karten, etwa 2 Minuten"
              : "Normal: ${Runden.langeRunde} Karten, etwa 5 Minuten"),
          trailing: SegmentedButton<int>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: Runden.kurzeRunde, label: Text("Kurz")),
              ButtonSegment(value: Runden.langeRunde, label: Text("Normal")),
            ],
            selected: {
              Wortkasten.rundenGroesse <= Runden.kurzeRunde
                  ? Runden.kurzeRunde
                  : Runden.langeRunde
            },
            onSelectionChanged: (w) async {
              await Runden.rundeSetzen(w.first);
              if (mounted) setState(() {});
            },
          ),
        ),
        SwitchListTile(
          title: const Text("Spiel nach einer Runde"),
          subtitle: const Text(
              "Kurze Stadt-Erkundung nach einer geschafften Runde: drei "
              "Fragen, auf Wunsch noch drei, jederzeit zu beenden. In der "
              "sachlichen Darstellung ist es zunächst aus."),
          secondary: const Icon(Icons.public),
          value: Runden.spielAn,
          onChanged: (wert) async {
            await Runden.spielSetzen(wert);
            if (mounted) setState(() {});
          },
        ),
        SwitchListTile(
          title: const Text("Lernhilfe"),
          subtitle: const Text(
              "Eine Bedeutung reicht, kleine Schreibfehler zählen als richtig, "
              "gut lesbare Schrift, Karten werden vorgelesen"),
          secondary: const Icon(Icons.auto_stories),
          value: Lernhilfe.aktiv,
          onChanged: (value) async {
            await Lernhilfe.setzen(value);
            await Vorlesen.tempoLaden(); // picks up the reading switches
            if (mounted) setState(() {});
            if (mounted) HeftpilotApp.of(this.context)?.neuZeichnen();
          },
        ),
        SwitchListTile(
          title: const Text("YouTube-Videos erlauben"),
          subtitle: const Text(
              "Nur Videos, die in den Listen stehen – in einem geschlossenen "
              "Fenster ohne Links und ohne weitere Vorschläge"),
          secondary: const Icon(Icons.smart_display),
          value: Medien.youtubeErlaubt,
          onChanged: (value) async {
            await Medien.youtubeSetzen(value);
            if (mounted) setState(() {});
          },
        ),
      ];

  List<Widget> hilfeSicherheitSeite(BuildContext context) => [
        SwitchListTile(
          title: const Text("Fehler melden"),
          subtitle: const Text(
              "Nach einer Antwort kann dein Kind „Hier stimmt was nicht“ "
              "antippen, wenn eine Karte nicht zum Heft passt. Die Meldung "
              "bleibt auf dem Gerät, bis du sie weitergibst."),
          secondary: const Icon(Icons.flag_outlined),
          value: Meldungen.an,
          onChanged: (wert) async {
            await Meldungen.setzen(wert);
            if (mounted) setState(() {});
          },
        ),
        SwitchListTile(
          title: const Text("Versteckte KI-Fehler"),
          subtitle: const Text(
              "In manchen Übungen baut die KI absichtlich Fehler ein. Ihr "
              "Kind lernt, sie mit dem Heft zu vergleichen."),
          secondary: const Icon(Icons.psychology_alt_outlined),
          value: Meldungen.kiAn,
          onChanged: (wert) async {
            await Meldungen.kiSetzen(wert);
            if (mounted) setState(() {});
          },
        ),
        ListTile(
          leading: const Icon(Icons.outlined_flag),
          title: Text("Gemeldete Fehler ($meldungenAnzahl)"),
          subtitle: Text(meldungenAnzahl == 0
              ? "Bisher hat dein Kind nichts gemeldet"
              : "$meldungenAnzahl gemeldet – ansehen, löschen, weitergeben"),
          trailing: const Icon(Icons.chevron_right),
          onTap: () async {
            await Navigator.of(context).push(textSeite(const MeldungenSeite()));
            meldungenAnzahlLaden();
          },
        ),
        const Divider(),
        ListTile(
          leading: const Icon(Icons.bug_report),
          title: const Text("Problem melden"),
          subtitle: Text(fehlerAnzahl == 0
              ? "Bisher hat die App keinen Fehler gemerkt – hier kannst du "
                  "trotzdem etwas melden"
              : "$fehlerAnzahl gemerkt – ansehen und teilen"),
          trailing: const Icon(Icons.chevron_right),
          onTap: () async {
            await Navigator.of(context)
                .push(textSeite(const ProblemMeldenPage()));
            fehlerAnzahlLaden();
          },
        ),
        const Divider(),
        ListTile(
          leading: const Icon(Icons.password),
          title: const Text("PIN ändern"),
          onTap: () => setState(() {
            Navigator.pop(context); // the page of this list first
            // the old PIN is replaced only when the new one is confirmed
            pinAendern = true;
            offen = false;
            ersteEingabe = null;
            fehler = "";
          }),
        ),
      ];

  String belohnungenInfo() {
    final n = Reise.belohnungen.length;
    if (n == 0) return "Noch keine – für Stempel, Lernzeit, Karten oder Serien";
    final offen = [
      for (final s in belohnungsStaende)
        if (s.erreicht && !s.belohnung.eingeloest) s
    ].length;
    return "$n ${n == 1 ? "Belohnung" : "Belohnungen"}"
        "${offen > 0 ? " · $offen noch einzulösen" : ""}";
  }

  String fortschrittInfo() {
    final d = statistik;
    if (d == null) return "Wochen, Fächer, Hefte, Themen, Runden, Reisepass";
    final w = d.wochenListe.first;
    final b = d.bilanz;
    return "Diese Woche: ${w.tage} ${w.tage == 1 ? "Übungstag" : "Übungstage"}"
        " · ${b.sicher} von ${b.gesamt} Karten sicher";
  }

  Widget inhalt() {
    // set up first: without a class there is nothing to see in the statistics
    final ohneKlasse = server == null;
    return ListView(
      padding: const EdgeInsets.all(8),
      children: [
        // the account first, right after the PIN: the main way to add content
        Card(
          color: Theme.of(context).colorScheme.primaryContainer,
          margin: const EdgeInsets.fromLTRB(8, 8, 8, 4),
          clipBehavior: Clip.antiAlias,
          child: elternkonto(),
        ),
        if (probeAnzahl > 0)
          ListTile(
            leading: const Icon(Icons.science),
            title: const Text("Entwürfe ausprobieren"),
            subtitle: Text(probeAnzahl == 1
                ? "1 Entwurf auf diesem Gerät – nur hier sichtbar"
                : "$probeAnzahl Entwürfe auf diesem Gerät – nur hier sichtbar"),
            trailing: const Icon(Icons.chevron_right),
            onTap: () async {
              await Navigator.of(context)
                  .push(textSeite(ProbeSeite(zugang: server)));
              await probeZaehlen();
            },
          ),
        if (klassen.isNotEmpty) meineKlassenKachel(),
        if (ohneKlasse) ...klasseAbschnitt(),
        untermenue(
          schluessel: "eltern-fortschritt",
          icon: Icons.bar_chart,
          titel: "Fortschritt",
          info: fortschrittInfo(),
          kinder: fortschrittSeite,
          danach: statistikLaden,
        ),
        untermenue(
          schluessel: "eltern-belohnungen",
          icon: Icons.emoji_events,
          titel: "Belohnungen",
          info: belohnungenInfo(),
          kinder: belohnungenSeite,
        ),
        untermenue(
          schluessel: "eltern-ueben",
          icon: Icons.flag,
          titel: "Üben",
          info: "${Runden.tagesziel} Runden am Tag · Runde "
              "${Wortkasten.rundenGroesse <= Runden.kurzeRunde ? "kurz" : "normal"}"
              " · Lernhilfe ${Lernhilfe.aktiv ? "an" : "aus"}",
          kinder: uebenSeite,
        ),
        if (!ohneKlasse)
          untermenue(
            schluessel: "eltern-inhalte",
            icon: Icons.dns,
            titel: "Inhalte und Fächer",
            info: "QR-Code, Server von Hand, Fächer der Klasse",
            kinder: (context) => klasseAbschnitt(),
          ),
        untermenue(
          schluessel: "eltern-hilfe",
          icon: Icons.bug_report,
          titel: "Hilfe und Sicherheit",
          info: fehlerAnzahl == 0
              ? "Fehler melden, Versteckte KI-Fehler, Problem melden, PIN ändern"
              : "Fehler melden, Versteckte KI-Fehler, Problem melden ($fehlerAnzahl gemerkt), PIN ändern",
          kinder: hilfeSicherheitSeite,
          danach: () {
            fehlerAnzahlLaden();
            meldungenAnzahlLaden();
          },
        ),
      ],
    );
  }

  /// The parents tick the lists of their own weekly plan; the order of
  /// ticking is the order of the plan.
  Future<void> _planWaehlen() async {
    final alle = await Ablage.listen();
    if (!mounted) return;
    final auswahl = [...Wochenplan.eigen];
    final ergebnis = await showDialog<List<String>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialog) => AlertDialog(
          title: const Text("Eigener Wochenplan"),
          content: SizedBox(
            width: 400,
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final l in alle)
                  CheckboxListTile(
                    dense: true,
                    value: auswahl.contains(l.schluessel),
                    title: Text(l.anzeigeTitel),
                    secondary: auswahl.contains(l.schluessel)
                        ? Text("${auswahl.indexOf(l.schluessel) + 1}.")
                        : null,
                    onChanged: (an) => setDialog(() {
                      if (an ?? false) {
                        auswahl.add(l.schluessel);
                      } else {
                        auswahl.remove(l.schluessel);
                      }
                    }),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context, <String>[]),
                child: const Text("Plan leeren")),
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text("Abbrechen")),
            FilledButton(
                onPressed: () => Navigator.pop(context, auswahl),
                child: const Text("Speichern")),
          ],
        ),
      ),
    );
    if (ergebnis == null) return;
    await Wochenplan.eigenSetzen(ergebnis);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Eltern-Bereich")),
      body: offen ? inhalt() : pinAbfrage(),
    );
  }
}

/// A page below the parents' area ("Fortschritt", "Üben" …): its list is built
/// again whenever the parents' area changes.
class _Unterseite extends StatelessWidget {
  final String titel;
  final ValueListenable<int> aenderung;
  final List<Widget> Function(BuildContext) kinder;
  const _Unterseite(
      {required this.titel, required this.aenderung, required this.kinder});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(titel)),
        body: ValueListenableBuilder<int>(
          valueListenable: aenderung,
          builder: (context, _, __) => ListView(
              padding: const EdgeInsets.all(8), children: kinder(context)),
        ),
      );
}
