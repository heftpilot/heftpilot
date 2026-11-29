import 'package:flutter/material.dart';
import 'package:heftpilot/widgets/karte_aendern_seite.dart';
import 'package:heftpilot/widgets/pin_dialog.dart';
import 'package:heftpilot/widgets/probe_stift.dart';
import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/daten/inhalt.dart';
import 'package:heftpilot/daten/listenstand.dart';
import 'package:heftpilot/rahmen.dart';
import 'package:heftpilot/utilities/breite.dart';
import 'package:heftpilot/utilities/pruefung.dart';
import 'package:heftpilot/utilities/reise.dart';
import 'package:heftpilot/utilities/runden.dart';
import 'package:heftpilot/utilities/vorlesen.dart';
import 'package:heftpilot/utilities/wortkasten.dart';
import 'package:heftpilot/vorschau/vorschau.dart';
import 'package:heftpilot/widgets/karteikarten_seite.dart';
import 'package:heftpilot/widgets/karten_uebersicht.dart';
import 'package:heftpilot/widgets/medien_anzeige.dart';
import 'package:heftpilot/widgets/pruefen_page.dart';
import 'package:heftpilot/widgets/schreiben_seite.dart';
import 'package:heftpilot/widgets/teil_karte.dart';

/// Answers that cannot be typed letter by letter.
bool langeAntwort(String a) => a.length > 60 || a.contains('\n');

/// One list: how far the child is, and which exercise to start.
class ListenSeite extends StatefulWidget {
  final Liste liste;
  const ListenSeite({super.key, required this.liste});

  /// The route to a list: not put into a column by the page transition, the
  /// page does that itself (two columns on a tablet in landscape).
  static MaterialPageRoute<void> route(Liste liste) => MaterialPageRoute(
      settings: const RouteSettings(name: breitRoute),
      builder: (_) => ListenSeite(liste: liste));

  @override
  State<ListenSeite> createState() => _ListenSeiteState();
}

class _ListenSeiteState extends State<ListenSeite> with ProbeAbbau<ListenSeite> {
  @override
  Liste? get probeListe => widget.liste;

  Listenstand? stand;
  bool langeAntworten = false;
  List<Karte> auswahlKarten = [];
  List<Karte> lueckenKarten = [];
  List<Erklaervideo> erklaervideos = [];

  Liste get liste => widget.liste;

  @override
  void initState() {
    super.initState();
    Vorlesen.sprachenAusTitel(liste.titel);
    Runden.geaendert.addListener(_neuZeichnen);
    _laden();
  }

  /// A result page worked out the stamps: show the new numbers.
  void _neuZeichnen() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    Runden.geaendert.removeListener(_neuZeichnen);
    super.dispose();
  }

  Future<void> _laden() async {
    final s = await Listenstand.laden(liste);
    final lang = s.karten.any((k) => k.antworten.any(langeAntwort));
    final auswahl = <Karte>[];
    final luecken = <Karte>[];
    if (!istVokabelliste(liste.titel)) {
      final alle = [for (final k in s.karten) (k, k.antwortText)];
      for (final k in s.karten) {
        if (k.mehrfach) {
          if (mehrfachFuer(k, alle) != null) auswahl.add(k);
          continue; // no gaps, not written
        }
        if (auswahlFuer(k, k.antwortText, alle) != null) auswahl.add(k);
        if (lueckenFuer(k.antwortText, k.luecken) != null) luecken.add(k);
      }
    }
    if (!mounted) return;
    setState(() {
      stand = s;
      langeAntworten = lang;
      auswahlKarten = auswahl;
      lueckenKarten = luecken;
      erklaervideos = ErklaervideoFeld.ausKarten(s.karten);
    });
  }

  /// Multiple-choice cards are not written (several answers at once).
  List<Karte> _schreibbar(List<Karte> karten) =>
      [for (final k in karten) if (!k.mehrfach) k];

  /// Opens an exercise; afterwards numbers, bar and stamp text are worked
  /// out again (also after a part, answer K6).
  Future<void> _ueben(Widget seite) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => seite));
    if (mounted) setState(() {});
  }

  Future<void> _loeschen() async {
    final laenge = ElternPin.laenge;
    if (!ElternPin.gesetzt || laenge == null) {
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Liste löschen?'),
          content: const Text('Löschen geht nur mit der Eltern-PIN. '
              'Legt sie zuerst im Eltern-Bereich an (Einstellungen).'),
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
        titel: 'Liste löschen?',
        text: '„${liste.anzeigeTitel}“ wird mit allen Wörtern gelöscht.',
        knopf: 'Löschen');
    if (!ok) return;
    await Ablage.listeLoeschen(liste.nr);
    if (mounted) Rahmen.zumStart(context);
  }

  Widget _gruppe(String titel, {String? zusatz}) => Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 8),
        child: Text.rich(TextSpan(children: [
          TextSpan(
              text: titel,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          if (zusatz != null) TextSpan(text: zusatz),
        ])),
      );

  Widget _knopf(String text, IconData symbol, VoidCallback aktion) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          onPressed: aktion,
          icon: Icon(symbol),
          label: Text(text, style: const TextStyle(fontSize: 17)),
        ),
      );

  Widget _ueberschrift(String text) => Padding(
        padding: const EdgeInsets.only(top: 24, bottom: 6),
        child: Text(text, style: const TextStyle(fontSize: 20)),
      );

  /// The way to the stamp in words, for the child.
  String _stempelText(Listenstand s) {
    final ziel = Reise.naechstesZiel();
    String karten(int k) => k == 1 ? '1 Karte' : '$k Karten';
    // one short clause: some cards only need one more correct day
    String rest(List<Karte> k) {
      final m = Wortkasten.bisMorgen(k);
      return m > 0 ? ' Bei $m reicht ein anderer Tag.' : '';
    }

    if (s.seitenStempel) {
      if (s.seiten.isEmpty) {
        return 'Für einen Stempel braucht eine Heftseite mindestens 3 Karten.';
      }
      final seite = s.naechsteSeite;
      final geschafft =
          '${s.seitenMitStempel} von ${s.seiten.length} Heftseiten mit Stempel.';
      if (seite == null) return '✅ $geschafft';
      final k = Wortkasten.stempelFehlt(seite.karten, Reise.schwelle);
      return '📄 $geschafft Noch ${karten(k)} bis zum Stempel aus '
          '${ziel.stadt} ${ziel.flagge} für „${seite.name}“ ✈️'
          '${rest(seite.karten)}';
    }
    if (s.karten.length < Reise.mindestWoerter) {
      return 'Für einen Stempel braucht die Liste mindestens 3 Karten.';
    }
    if (s.geschafft) return '✅ Stempel für diese Liste geschafft!';
    final k = Wortkasten.stempelFehlt(s.karten, Reise.schwelle);
    return 'Noch ${karten(k)} bis zum Stempel aus ${ziel.stadt} '
        '${ziel.flagge} ✈️${rest(s.karten)}';
  }

  List<Widget> _fortschritt(Listenstand s) {
    final n = s.karten.length;
    final sicher = Wortkasten.sicherAnzahl(s.karten);
    return [
      const SizedBox(height: 16),
      Text('$sicher von $n Karten sicher',
          style: const TextStyle(fontWeight: FontWeight.bold)),
      const SizedBox(height: 6),
      LinearProgressIndicator(
        value: sicher / n,
        minHeight: 8,
        borderRadius: BorderRadius.circular(4),
      ),
      const SizedBox(height: 8),
      Text(_stempelText(s)),
    ];
  }

  List<Widget> _uebungen(Listenstand s) {
    if (s.karten.isEmpty) return const []; // answer K10
    final abfragen = [
      if (auswahlKarten.isNotEmpty)
        _knopf('Antwort wählen (${auswahlKarten.length} Karten)',
            Icons.checklist,
            () => _ueben(PruefenPage(
                art: PruefArt.auswahl,
                karten: auswahlKarten,
                alle: s.karten,
                stand: s))),
      if (lueckenKarten.isNotEmpty)
        _knopf('Wort einsetzen (${lueckenKarten.length} Karten)',
            Icons.edit_note,
            () => _ueben(PruefenPage(
                art: PruefArt.luecke,
                karten: lueckenKarten,
                alle: s.karten,
                stand: s))),
      if (!langeAntworten && _schreibbar(s.karten).isNotEmpty)
        _knopf('Schreiben', Icons.edit,
            () => _ueben(SchreibenSeite(karten: _schreibbar(s.karten), stand: s))),
    ];
    return [
      if (erklaervideos.isNotEmpty) ...[
        _gruppe('Zuerst ansehen'),
        ErklaervideoFeld(erklaervideos),
      ],
      _gruppe('Lernen'),
      _knopf('Karteikarten', Icons.style,
          () => _ueben(KarteikartenSeite(karten: s.karten, stand: s))),
      if (abfragen.isNotEmpty) ...[
        _gruppe('Prüfen', zusatz: ' · zählt für den Stempel'),
        ...abfragen,
      ],
    ];
  }

  /// A card of the overview; in a draft being tried out it can be changed.
  Widget _karte(Karte k) => KartenUebersicht(k,
      onAendern: liste.istProbe ? _karteAendern : null);

  /// "Add a card" below the cards of a draft being tried out; else nothing.
  Widget _kartePlus() => !liste.istProbe
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(top: 8),
          child: OutlinedButton.icon(
            key: const ValueKey('karte-hinzufuegen'),
            onPressed: () => KarteAendernSeite.hinzufuegen(context, liste),
            icon: const Icon(Icons.add),
            label: const Text('Karte hinzufügen'),
          ),
        );

  /// Is the card changed, this page goes away (see `ProbeAbbau`): it shows
  /// the old lists, so back to the area with the drafts.
  Future<void> _karteAendern(Karte k) =>
      KarteAendernSeite.oeffnen(context, liste, k);

  @override
  Widget build(BuildContext context) {
    final s = stand;
    const rand = EdgeInsets.fromLTRB(10, 12, 10, 24);
    final links = [
      if (liste.istProbe)
        Card(
          color: Theme.of(context).colorScheme.tertiaryContainer,
          child: const ListTile(
            dense: true,
            leading: Icon(Icons.science),
            title: Text('Entwurf – noch nicht für die Klasse'),
            subtitle: Text('Zum Ausprobieren. Stempel und Runden zählen '
                'nicht; was du übst, bleibt für dieselben Karten erhalten.'),
          ),
        ),
      Text(liste.anzeigeTitel,
          textAlign: TextAlign.center, style: const TextStyle(fontSize: 25)),
      const SizedBox(height: 6),
      Text(liste.beschreibung),
      if (s == null)
        const Padding(
          padding: EdgeInsets.all(32),
          child: Center(child: CircularProgressIndicator()),
        )
      else ...[
        if (s.karten.isNotEmpty) ..._fortschritt(s),
        ..._uebungen(s),
        for (final blatt in liste.arbeitsblaetter)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48)),
              onPressed: () async {
                await arbeitsblattOeffnen(context, blatt);
                if (mounted) setState(() {});
              },
              child: Text(blatt.titel.isEmpty
                  ? '📄 Arbeitsblatt ansehen'
                  : '📄 Arbeitsblatt: ${blatt.titel}'),
            ),
          ),
        if (s.teile.isNotEmpty) ...[
          _ueberschrift('Teile (z. B. Heftseiten):'),
          for (final t in s.teile)
            TeilKarte(
              stand: s,
              teil: t,
              schreibenMoeglich:
                  !langeAntworten && _schreibbar(t.karten).isNotEmpty,
              onKarteikarten: () => _ueben(
                  KarteikartenSeite(karten: t.karten, stand: s, teil: t)),
              onSchreiben: () => _ueben(SchreibenSeite(
                  karten: _schreibbar(t.karten), stand: s, teil: t)),
            ),
        ],
      ],
    ];
    final karten = [
      if (s != null) ...[
        _ueberschrift('Alle Karten:'),
        for (final k in s.karten) _karte(k),
        _kartePlus(),
      ],
    ];
    // on a phone the cards sit folded away: they do nothing there but make the
    // page long
    final kartenEingeklappt = [
      if (s != null && s.karten.isNotEmpty)
        ExpansionTile(
          key: const ValueKey('alle-karten'),
          title: Text('Alle Karten ansehen (${s.karten.length})'),
          shape: const Border(),
          collapsedShape: const Border(),
          tilePadding: EdgeInsets.zero,
          children: [for (final k in s.karten) _karte(k), _kartePlus()],
        ),
    ];
    final zwei = Breite.zweiSpaltig(context);
    final seite = Scaffold(
      appBar: AppBar(
        title: const Text('Heftpilot'),
        actions: [
          // the preview keeps nothing, so there is nothing to delete
          if (Vorschau.aktuell == null)
            IconButton(
              tooltip: 'Liste löschen',
              icon: const Icon(Icons.delete),
              onPressed: _loeschen,
            ),
        ],
      ),
      // tablet in landscape: what to do on the left, the cards on the right
      body: zwei
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: ListView(padding: rand, children: links)),
                const VerticalDivider(width: 1),
                Expanded(child: ListView(padding: rand, children: karten)),
              ],
            )
          : ListView(padding: rand, children: [...links, ...kartenEingeklappt]),
    );
    return zwei ? seite : Spalte(child: seite);
  }
}
