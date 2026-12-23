import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/daten/gliederung.dart';
import 'package:heftpilot/daten/inhalt.dart';
import 'package:heftpilot/daten/listenstand.dart';
import 'package:heftpilot/main.dart';
import 'package:heftpilot/utilities/breite.dart';
import 'package:heftpilot/utilities/darstellung.dart';
import 'package:heftpilot/utilities/demo.dart';
import 'package:heftpilot/utilities/elternkonto.dart';
import 'package:heftpilot/utilities/verbinden.dart';
import 'package:heftpilot/widgets/elternkonto_seite.dart';
import 'package:heftpilot/widgets/einstellungen_seite.dart'
    show webseiteOeffnen;
import 'package:heftpilot/utilities/inhalte.dart';
import 'package:heftpilot/utilities/meldungen.dart';
import 'package:heftpilot/utilities/reise.dart';
import 'package:heftpilot/utilities/runden.dart';
import 'package:heftpilot/utilities/statistik.dart';
import 'package:heftpilot/utilities/statistik_laden.dart';
import 'package:heftpilot/utilities/wochenplan.dart';
import 'package:heftpilot/widgets/wochenplan_seite.dart';
import 'package:heftpilot/widgets/ausgeblendete_hefte_page.dart';
import 'package:heftpilot/widgets/deko.dart';
import 'package:heftpilot/widgets/eltern_page.dart';
import 'package:heftpilot/widgets/fortschritt_seite.dart';
import 'package:heftpilot/widgets/gliederung_ansicht.dart';
import 'package:heftpilot/widgets/heute_dran.dart';
import 'package:heftpilot/widgets/listen_kachel.dart';
import 'package:heftpilot/widgets/listen_seite.dart';
import 'package:heftpilot/widgets/rechnen_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Order for "Los geht's" (answer K7): pinned lists first, then the most
/// recent contents (latest date in the exercise book), lists without a date
/// last; otherwise in the order they were loaded. The start page itself
/// shows the outline ([GliederungAnsicht]).
List<Liste> startReihenfolge(List<Liste> listen, Set<String> favoriten) {
  final nummeriert = [for (var i = 0; i < listen.length; i++) (i, listen[i])];
  nummeriert.sort((a, b) {
    final fa = favoriten.contains(a.$2.schluessel);
    final fb = favoriten.contains(b.$2.schluessel);
    if (fa != fb) return fa ? -1 : 1;
    final da = a.$2.datum, db = b.$2.datum;
    if (da != db) {
      if (da == null) return 1;
      if (db == null) return -1;
      return db.compareTo(da);
    }
    return a.$1.compareTo(b.$1);
  });
  return [for (final (_, l) in nummeriert) l];
}

class StartSeite extends StatefulWidget {
  const StartSeite({super.key});

  @override
  State<StartSeite> createState() => _StartSeiteState();
}

class _StartSeiteState extends State<StartSeite> with WidgetsBindingObserver {
  /// All lists in the order of [startReihenfolge].
  List<Liste>? listen;
  Set<String> favoriten = {};

  List<FachKnoten> faecher = [];
  List<Hervorhebung> hervorgehoben = [];

  /// The weekly plans of the moderators still running.
  List<Hervorhebung> plaene = [];
  String planText = '';
  bool planAlt = false;
  Set<String> neu = {};

  /// No content server entered yet / the demo class is the one entered.
  bool keinZugang = false;

  /// WhatsApp number of the instance (from the server); null = no entry.
  String? whatsappNr;
  bool demoAktiv = false;
  bool demoLaedt = false;

  /// Lines of "Heute dran"; worked out after the page is there.
  List<Vorschlag> vorschlaege = [];

  /// Ids of the open rows of the outline.
  Set<String> offen = {};

  /// Chosen subject tab on a wide screen (null: the one with the open way).
  String? reiterFach;

  /// Ids of the pinned occasions that are folded to one line.
  Set<String> hervorZu = {};
  bool _offenGeladen = false;

  /// Worked out after the page is there, so it appears quickly.
  final Map<int, Listenstand> staende = {};

  List<Paket> neuePakete = [];
  bool laedtPakete = false;

  static const _offenKey = 'gliederung_offen';
  static const _hervorZuKey = 'hervorhebung_zu';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Runden.geaendert.addListener(_laden);
    Wochenplan.geaendert.addListener(_laden);
    Inhalte.verbunden.addListener(_laden);
    _laden();
    _neueInhaltePruefen();
  }

  @override
  void dispose() {
    Runden.geaendert.removeListener(_laden);
    Wochenplan.geaendert.removeListener(_laden);
    Inhalte.verbunden.removeListener(_laden);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Back from the background: look for new contents again (at most every
  /// Inhalte.pruefAbstand), so an approval of today shows up without
  /// restarting the app.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _neueInhaltePruefen();
  }

  /// Number of the latest run; an older run that finishes later does not
  /// put its numbers on the page.
  int _ladeNr = 0;

  Future<void> _laden() async {
    final nr = ++_ladeNr;
    final alle = await Ablage.listen();
    final fav = await Ablage.favoriten();
    final baum = gliederungBauen(
      listen: alle,
      fachTitel: await Ablage.faecher(),
      hefte: await Ablage.hefte(),
      themen: await Ablage.themen(),
      ausgeblendet: await Ablage.ausgeblendet(),
    );
    final wa = await Inhalte.whatsappNummer();
    final heute = DateTime.now();
    final alleH = await Ablage.hervorhebungen();
    final aktive = [
      for (final h in alleH)
        if (h.aktivAm(heute)) h
    ];
    // a plan past its end still leads for a week when no plan runs
    final laufend = aktive.any((h) => h.plan);
    final nachfrist = [
      if (!laufend)
        for (final h in alleH)
          if (h.nachfristAm(heute)) h
    ];
    final neuJetzt = await Ablage.neuSchluessel();
    final zugang = await Inhalte.zugang();
    final prefs = await SharedPreferences.getInstance();
    var auf = offen;
    if (!_offenGeladen) {
      // first time: what was open last time, otherwise the way to the newest
      // list; rows with new lists are open at every start
      final gemerkt = prefs.getStringList(_offenKey);
      auf = gemerkt?.toSet() ?? {};
      if (gemerkt == null) {
        final neueste = neuesteListe(alle);
        if (neueste != null) auf.addAll(wegZu(baum, neueste));
      }
      for (final l in alle) {
        if (neuJetzt.contains(l.schluessel)) auf.addAll(wegZu(baum, l));
      }
      hervorZu = (prefs.getStringList(_hervorZuKey) ?? []).toSet();
      _offenGeladen = true;
    }
    if (!mounted || nr != _ladeNr) return;
    setState(() {
      favoriten = fav;
      listen = startReihenfolge(alle, fav);
      faecher = baum;
      hervorgehoben = [
        for (final h in aktive)
          if (!h.plan) h
      ];
      plaene = [
        for (final h in aktive)
          if (h.plan) h,
        ...nachfrist
      ];
      planAlt = !laufend && nachfrist.isNotEmpty;
      neu = neuJetzt;
      keinZugang = zugang == null;
      whatsappNr = wa;
      demoAktiv = Demo.istDemo(zugang);
      offen = auf;
      staende.clear();
    });
    for (final l in alle) {
      final s = await Listenstand.laden(l);
      if (!mounted || nr != _ladeNr) return;
      setState(() => staende[l.nr] = s);
    }
    final daten = await StatistikDaten.laden();
    await Wochenplan.laden();
    if (mounted && nr == _ladeNr) {
      setState(() {
        vorschlaege = daten.vorschlaege;
        planText =
            Wochenplan.zeile(Wochenplan.eintraege(plaene, alle), alt: planAlt);
      });
    }
  }

  Future<void> _neueInhaltePruefen() async {
    // lists of the demo class left over next to a class of its own
    if (await Inhalte.fremdeKlassenEntfernen()) await _laden();
    var neuGefunden = await Inhalte.neueWennFaellig();
    // lists loaded before the outline existed: load them again, quietly
    final nachladen = [
      for (final p in neuGefunden)
        if (await Inhalte.mussNachgeladen(p)) p
    ];
    for (final p in nachladen) {
      try {
        await Inhalte.laden(p);
        neuGefunden = [...neuGefunden]..remove(p);
      } on InhalteFehler {
        break; // offline or the like: next time
      }
    }
    if (!mounted) return;
    setState(() => neuePakete = neuGefunden);
    // the parked classes too (the dot in "Meine Klassen"); a failure here
    // must not disturb the start page
    try {
      await Inhalte.geparkteKlassenPruefen();
    } on Object {
      // storage missing (tests, web) or the like
    }
    if (nachladen.isNotEmpty) await _laden();
    await _darstellungVorschlagen();
    await _rueckmeldungenZeigen();
  }

  bool _zeigtRueckmeldung = false;

  /// What the moderators made of the child's reports, shown once each.
  Future<void> _rueckmeldungenZeigen() async {
    if (_zeigtRueckmeldung || !mounted) return;
    _zeigtRueckmeldung = true;
    try {
      final r = await Meldungen.rueckmeldungenPruefen();
      if (r.isEmpty || !mounted) return;
      await Meldungen.alsGezeigt(r);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Zu deinen Meldungen'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final x in r)
                Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(x.text)),
            ],
          ),
          actions: [
            FilledButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Schön')),
          ],
        ),
      );
    } on Object {
      // storage or network missing: nothing new
    } finally {
      _zeigtRueckmeldung = false;
    }
  }

  /// Once: a class from year 7 on is offered the plain look. Younger
  /// classes keep the playful one without a question.
  bool _fragtDarstellung = false;

  Future<void> _darstellungVorschlagen() async {
    if (Darstellung.entschieden || _fragtDarstellung) return;
    _fragtDarstellung = true;
    try {
      await _darstellungFragen();
    } finally {
      _fragtDarstellung = false;
    }
  }

  Future<void> _darstellungFragen() async {
    final vorschlag = Darstellung.vorschlag(await Inhalte.jahrgang());
    if (vorschlag == null || !mounted) return;
    if (vorschlag == Stil.verspielt) {
      await Darstellung.setzen(Stil.verspielt);
      return;
    }
    final wahl = await showDialog<Stil>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Wie soll Heftpilot aussehen?'),
        content: const Text('Für ältere Schüler gibt es eine sachliche '
            'Darstellung: kompakte Listen, ruhigere Farben, kein Konfetti. '
            'Du kannst es jederzeit in den Einstellungen ändern.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, Stil.verspielt),
              child: const Text('Verspielt lassen')),
          FilledButton(
              onPressed: () => Navigator.pop(context, Stil.sachlich),
              child: const Text('Sachlich')),
        ],
      ),
    );
    await Darstellung.setzen(wahl ?? Stil.verspielt);
    if (mounted) {
      HeftpilotApp.of(context)?.neuZeichnen();
      setState(() {});
    }
  }

  /// Pulled down: new contents now, not only every hour.
  Future<void> _aktualisieren() async {
    String text;
    try {
      final (pakete, listen) = await Inhalte.jetztAktualisieren();
      text = pakete == 0
          ? 'Alles aktuell.'
          : (listen == 1 ? '1 Liste geladen' : '$listen Listen geladen');
      if (pakete > 0) await Reise.laden();
    } on InhalteFehler catch (e) {
      text = e.text;
    }
    if (!mounted) return;
    setState(() => neuePakete = []);
    await _laden();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  /// With a class connected, pulling the page down asks for new contents.
  Widget _ziehen(Widget seite) => keinZugang
      ? seite
      : RefreshIndicator(onRefresh: _aktualisieren, child: seite);

  Future<void> _jetztLaden() async {
    setState(() => laedtPakete = true);
    try {
      final n = await Inhalte.alleNeuenLaden(neuePakete);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(n == 1 ? '1 Liste geladen' : '$n Listen geladen')));
      setState(() => neuePakete = []);
      await Reise.laden();
      await _laden();
    } on InhalteFehler catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.text)));
      }
    } finally {
      if (mounted) setState(() => laedtPakete = false);
    }
  }

  /// "Demo-Klasse ausprobieren": enters the demo access and loads its lists.
  Future<void> _demoLaden() async {
    setState(() => demoLaedt = true);
    try {
      final n = await Inhalte.demoEintragen();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(n == 1
              ? 'Demo-Klasse: 1 Liste geladen'
              : 'Demo-Klasse: $n Listen geladen')));
      await Reise.laden();
      await _laden();
    } on InhalteFehler catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.text)));
      }
    } finally {
      if (mounted) setState(() => demoLaedt = false);
    }
  }

  /// Shown while the demo class is entered.
  Widget _demoHinweis() => Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
        child: Card(
          margin: EdgeInsets.zero,
          child: ListTile(
            dense: true,
            leading: const Icon(Icons.science),
            title: const Text(Demo.hinweis),
            subtitle: const Text('Eine eigene Klasse trägst du im '
                'Eltern-Bereich unter „Meine Klassen“ ein.'),
            // a tap leads there (PIN first)
            onTap: _elternBereich,
          ),
        ),
      );

  /// "Ich habe schon einen Zugang": the account of the website in the web
  /// view, without the parents' PIN (nothing is set up yet, and the page
  /// only shows the account on the website). Mail address and code from the
  /// mail, then the page offers to connect this app.
  Future<void> _zugangVorhanden() async {
    await Navigator.of(context).push(MaterialPageRoute(
        settings: const RouteSettings(name: breitRoute),
        builder: (_) => ElternkontoSeite(
              start: Uri.parse(Elternkonto.standardAdresse),
              onVerbinden: _mitCodeVerbinden,
            )));
    if (mounted) _laden();
  }

  /// A code from the account (link `heftpilot://verbinden…`): connects this
  /// app and loads the contents.
  Future<void> _mitCodeVerbinden(VerbindenCode code) async {
    final meldungen = ScaffoldMessenger.of(context);
    meldungen.showSnackBar(const SnackBar(
        content: Text('Verbinde … die Inhalte werden geladen.'),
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
    if (mounted) await _laden();
  }

  /// The parents' area (behind the PIN), e.g. to connect a class.
  void _elternBereich() =>
      Navigator.of(context).push(textSeite(const ElternPage())).then((_) {
        if (mounted) _laden();
      });

  /// Pins or unpins a list; gives back the pinned ones.
  Future<Set<String>> _favoritUmschalten(Liste l) async {
    final an = !favoriten.contains(l.schluessel);
    await Ablage.favoritSetzen(l.schluessel, an);
    final fav = await Ablage.favoriten();
    if (!mounted) return fav;
    setState(() {
      favoriten = fav;
      listen = startReihenfolge(listen ?? [], fav);
    });
    if (!an) {
      // a stray tap on the star is easy to take back
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
            content: const Text('Nicht mehr oben angeheftet'),
            action: SnackBarAction(
                label: 'Zurück', onPressed: () => _favoritUmschalten(l))));
    }
    return fav;
  }

  Future<void> _umschalten(String id) async {
    setState(() =>
        offen = offen.contains(id) ? ({...offen}..remove(id)) : {...offen, id});
    await (await SharedPreferences.getInstance())
        .setStringList(_offenKey, offen.toList());
  }

  /// Folds a pinned occasion to its title line, or opens it again; the choice
  /// is kept.
  Future<void> _hervorUmschalten(String id) async {
    setState(() => hervorZu = hervorZu.contains(id)
        ? ({...hervorZu}..remove(id))
        : {...hervorZu, id});
    await (await SharedPreferences.getInstance())
        .setStringList(_hervorZuKey, hervorZu.toList());
  }

  Future<void> _heftAusblenden(FachKnoten f, HeftKnoten h) async {
    final nummer = h.heft?.nummer;
    if (nummer == null) return;
    await Ablage.heftAusblenden(f.paket, nummer, true);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('„${h.name}“ ausgeblendet'),
        action: SnackBarAction(
            label: 'Zurück',
            onPressed: () async {
              await Ablage.heftAusblenden(f.paket, nummer, false);
              await _laden();
            })));
    await _laden();
  }

  Future<void> _oeffnen(Widget seite) async {
    await Navigator.of(context).push(seite is ListenSeite
        ? ListenSeite.route(seite.liste)
        : MaterialPageRoute(builder: (_) => seite));
    if (mounted) await _laden(); // stamps may have changed
  }

  /// The list of the plan "Los geht's" takes: of those not practised the
  /// one with the highest value (subject weights, what the child still has to
  /// do, a test near). The plan page marks the same one as "Als Nächstes".
  Future<PlanEintrag?> _planWahl(List<PlanEintrag> eintraege) async {
    // what the child still has to do in each list, and the subjects with a
    // test in the next days
    final alle = listen ?? [];
    final bedarf = <int, double>{};
    for (final x in eintraege) {
      if (x.geuebt) continue;
      final st = staende[x.liste.nr] ?? await Listenstand.laden(x.liste);
      bedarf[x.liste.nr] = Wochenplan.bedarf(st);
    }
    final jetzt = DateTime.now();
    final testPakete = {
      for (final h in hervorgehoben)
        if (h.naheAm(jetzt))
          for (final l in h.listen(alle))
            if (l.paket != null) l.paket!
    };
    return Wochenplan.waehlen(eintraege,
        bedarf: bedarf, testPakete: testPakete);
  }

  /// The plan with the progress per list, for the plan page.
  Future<PlanAnsicht> _planAnsicht() async {
    await Wochenplan.laden();
    final eintraege = Wochenplan.eintraege(plaene, listen ?? []);
    final fortschritt = <int, PlanFortschritt>{};
    for (final x in eintraege) {
      final s = staende[x.liste.nr] ?? await Listenstand.laden(x.liste);
      fortschritt[x.liste.nr] = Wochenplan.fortschritt(s);
    }
    return PlanAnsicht(eintraege, fortschritt, await _planWahl(eintraege));
  }

  /// The page with what the weekly plan holds.
  Future<void> _planAnsehen() async {
    final erste = await _planAnsicht();
    if (erste.eintraege.isEmpty || !mounted) return;
    final bis = plaene.isEmpty ? '' : plaene.first.bis;
    await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => WochenplanSeite(
              eintraege: erste.eintraege,
              alt: planAlt,
              bis: bis,
              fortschritt: erste.fortschritt,
              naechster: erste.naechster,
              // the stands are read again after a list: ticks and numbers
              neuLaden: () async {
                await _laden();
                return _planAnsicht();
              },
              favoriten: favoriten,
              favoritUmschalten: _favoritUmschalten,
              oeffnen: (l) => _listeOeffnen(l),
            )));
    if (mounted) await _laden();
  }

  /// A list is opened: it is no longer "Neu".
  Future<void> _listeOeffnen(Liste l) async {
    if (neu.contains(l.schluessel)) {
      await Ablage.neuLoeschen(l.schluessel);
      neu = {...neu}..remove(l.schluessel);
    }
    await _oeffnen(ListenSeite(liste: l));
  }

  /// "Los geht's" starts a round at once: the first line of "Heute dran"
  /// (an occasion first, then what is due, difficult, new), so it starts
  /// where it matters. Without a line: the first list (in tile order) with a
  /// stamp still to earn, otherwise the first list. Only a list without
  /// cards opens its page instead, because there is no round to start.
  Future<void> _losGehts() async {
    final alle = listen ?? [];
    if (alle.isEmpty) return;
    // an occasion (a test) comes first, then the weekly plan
    final anlass =
        vorschlaege.isNotEmpty && vorschlaege.first.art == VorschlagArt.anlass;
    if (!anlass) {
      await Wochenplan.laden();
      if (!mounted) return;
      final eintraege = Wochenplan.eintraege(plaene, alle);
      final plan = await _planWahl(eintraege);
      if (!mounted) return;
      if (plan != null) {
        final s = staende[plan.liste.nr] ?? await Listenstand.laden(plan.liste);
        if (!mounted) return;
        if (s.karten.isEmpty) {
          await _listeOeffnen(plan.liste);
        } else {
          await rundeDerListe(context, plan.liste);
        }
        if (mounted) await _laden();
        return;
      }
    }
    if (vorschlaege.isNotEmpty) {
      final v = vorschlaege.first;
      if (v.art == VorschlagArt.neu && v.liste != null) {
        await rundeDerListe(context, v.liste!.liste); // a new list: a round
      } else {
        await vorschlagOeffnen(context, v);
      }
      if (mounted) await _laden();
      return;
    }
    var ziel = alle.first;
    Listenstand stand = staende[ziel.nr] ?? await Listenstand.laden(ziel);
    for (final l in alle) {
      final s = staende[l.nr] ?? await Listenstand.laden(l);
      if (s.stempelOffen) {
        ziel = l;
        stand = s;
        break;
      }
    }
    if (!mounted) return;
    if (stand.karten.isEmpty) {
      await _listeOeffnen(ziel);
      return;
    }
    await rundeDerListe(context, ziel);
    if (mounted) await _laden(); // stamps and the new marks may have changed
  }

  Widget _kopf(BuildContext context) {
    final ziel = Reise.naechstesZiel();
    final oben = MediaQuery.paddingOf(context).top;
    if (Darstellung.sachlich) return _kopfSachlich(context, oben);
    if (MediaQuery.sizeOf(context).width >= Breite.rail) {
      return _kopfKompakt(context, oben);
    }
    return HimmelKopf(
      child: Padding(
        padding: EdgeInsets.only(top: oben),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Hallo Pilot! 👋',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 26,
                    fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            Text(
                '${Reise.stempel.length} Stempel im Pass · nächstes Ziel: '
                '${ziel.stadt} ${ziel.flagge}',
                style: const TextStyle(color: Colors.white)),
            const SizedBox(height: 10),
            _tagesziel(Colors.white),
            if ((listen ?? []).isNotEmpty) ...[
              const SizedBox(height: 14),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                    backgroundColor: fliegerOrange,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 12)),
                onPressed: _losGehts,
                icon: const Icon(Icons.flight_takeoff),
                label: const Text("Los geht's",
                    style:
                        TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
              ),
              if (planText.isNotEmpty) ...[
                const SizedBox(height: 6),
                _planZeile(Colors.white),
              ],
            ] else
              // room for the plane and its trail below the text
              const SizedBox(height: 60),
          ],
        ),
      ),
    );
  }

  /// Wide screen: one slim row instead of the sky with cloud and plane.
  /// The line "Wochenplan: 2 von 5 geübt" under the head; a tap opens the
  /// plan page. Empty without a plan.
  Widget _planZeile(Color farbe) => InkWell(
        key: const ValueKey('plan-zeile'),
        onTap: _planAnsehen,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(planText,
                    style: TextStyle(
                        color: farbe,
                        decoration: TextDecoration.underline,
                        decorationColor: farbe)),
              ),
              Icon(Icons.chevron_right, color: farbe, size: 20),
            ],
          ),
        ),
      );

  Widget _kopfKompakt(BuildContext context, double oben) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [himmelOben, himmelUnten],
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(20)),
      ),
      padding: EdgeInsets.fromLTRB(20, oben + 12, 20, 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Hallo Pilot! 👋',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.bold)),
                if (planText.isNotEmpty && (listen ?? []).isNotEmpty)
                  _planZeile(Colors.white),
              ],
            ),
          ),
          _tagesziel(Colors.white, kurz: true),
          if ((listen ?? []).isNotEmpty) ...[
            const SizedBox(width: 16),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                  backgroundColor: fliegerOrange,
                  foregroundColor: Colors.white),
              onPressed: _losGehts,
              icon: const Icon(Icons.flight_takeoff),
              label: const Text("Los geht's",
                  style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ],
      ),
    );
  }

  /// Ring of the daily goal ("heute 2 Runden") and the streak.
  Widget _tagesziel(Color farbe, {bool kurz = false}) {
    final heute = Runden.heute();
    final serie = Runden.serie();
    // a tap opens "Mein Fortschritt"
    return Semantics(
        button: true,
        label: 'Mein Fortschritt: $heute von ${Runden.tagesziel} Runden heute',
        excludeSemantics: true,
        child: InkWell(
            onTap: () => _oeffnen(const FortschrittSeite()),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 40,
                  height: 40,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CircularProgressIndicator(
                        value: Runden.tagesFortschritt(),
                        strokeWidth: 4,
                        color: farbe,
                        backgroundColor: farbe.withValues(alpha: 0.25),
                      ),
                      Text('$heute/${Runden.tagesziel}',
                          style: TextStyle(
                              color: farbe,
                              fontSize: 11,
                              fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
                // the compact header has no room for the words: the ring says it
                if (!kurz) ...[
                  const SizedBox(width: 10),
                  Text(
                      heute >= Runden.tagesziel
                          ? 'Tagesziel geschafft ✅'
                          : 'Runden heute',
                      style: TextStyle(color: farbe)),
                ],
                if (serie >= 2) ...[
                  SizedBox(width: kurz ? 8 : 12),
                  Text(kurz ? '$serie Tage' : '· $serie Tage',
                      style: TextStyle(color: farbe)),
                ],
              ],
            )));
  }

  /// Plain look: a title and the stamp count, no sky.
  Widget _kopfSachlich(BuildContext context, double oben) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(16, oben + 16, 16, 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Heftpilot', style: theme.textTheme.headlineSmall),
                Text('${Reise.stempel.length} Stempel',
                    style: theme.textTheme.bodyMedium),
                const SizedBox(height: 6),
                _tagesziel(theme.colorScheme.primary),
                if (planText.isNotEmpty && (listen ?? []).isNotEmpty)
                  _planZeile(theme.colorScheme.primary),
              ],
            ),
          ),
          if ((listen ?? []).isNotEmpty)
            FilledButton(
                onPressed: _losGehts, child: const Text('Weiterlernen')),
        ],
      ),
    );
  }

  /// A highlighted reason ("Schulaufgabe Englisch – noch 5 Tage") with the
  /// lists to learn for it.
  Widget _hervorhebung(Hervorhebung h, List<Liste> ziele) {
    final rest = h.restText(DateTime.now());
    final zu = hervorZu.contains(h.id);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
      child: Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
            side: const BorderSide(color: fliegerOrange, width: 2),
            borderRadius: BorderRadius.circular(16)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // the title line folds the occasion, as "Heute dran" does
            InkWell(
              onTap: () => _hervorUmschalten(h.id),
              child: Container(
                color: fliegerOrange.withValues(alpha: 0.15),
                padding: const EdgeInsets.fromLTRB(16, 6, 4, 6),
                child: Row(
                  children: [
                    const Text('📌 ', style: TextStyle(fontSize: 20)),
                    Expanded(
                      child: Text(
                          zu
                              ? '${h.anlass} · ${ziele.length} '
                                  '${ziele.length == 1 ? 'Liste' : 'Listen'}'
                              : h.anlass,
                          style: const TextStyle(
                              fontSize: 17, fontWeight: FontWeight.bold)),
                    ),
                    Text(rest,
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    IconButton(
                      tooltip: zu ? 'Aufklappen' : 'Zuklappen',
                      onPressed: () => _hervorUmschalten(h.id),
                      icon: Icon(zu ? Icons.expand_more : Icons.expand_less),
                    ),
                  ],
                ),
              ),
            ),
            if (!zu)
              for (final l in ziele)
                ListenZeile(
                  key: ValueKey('hervor-${h.id}-${l.nr}'),
                  liste: l,
                  stand: staende[l.nr],
                  favorit: favoriten.contains(l.schluessel),
                  neu: neu.contains(l.schluessel),
                  onTap: () => _listeOeffnen(l),
                  onFavorit: () => _favoritUmschalten(l),
                ),
            const SizedBox(height: 4),
          ],
        ),
      ),
    );
  }

  Widget _ueberschrift(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 6),
        child: Text(text, style: Theme.of(context).textTheme.titleMedium),
      );

  Widget _neueInhalte(ThemeData theme) => Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
        child: Card(
          margin: EdgeInsets.zero,
          child: ListTile(
            leading: const Text('📦', style: TextStyle(fontSize: 28)),
            title: const Text('Neue Inhalte',
                style: TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(neuePakete.map((p) => p.titel).join(', ')),
            trailing: laedtPakete
                ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 3))
                : FilledButton(
                    onPressed: _jetztLaden, child: const Text('Jetzt laden')),
          ),
        ),
      );

  /// Key of the arithmetic among the favourites.
  static const rechnenSchluessel = 'app|kopfrechnen';

  bool get _rechnenFavorit => favoriten.contains(rechnenSchluessel);

  Future<void> _rechnenFavoritUmschalten() async {
    await Ablage.favoritSetzen(rechnenSchluessel, !_rechnenFavorit);
    final fav = await Ablage.favoriten();
    if (mounted) setState(() => favoriten = fav);
  }

  /// The arithmetic tile; with [stern] it can be pinned or released (as a
  /// favourite it stands at the top, otherwise in the maths subject).
  ListenKachel _rechnenKachel({bool stern = false}) => ListenKachel(
        titel: 'Kopfrechnen',
        beschreibung: 'Einmaleins, Plus und Minus, Textaufgaben',
        favorit: stern ? _rechnenFavorit : null,
        onFavorit: stern ? _rechnenFavoritUmschalten : null,
        onTap: () => _oeffnen(const RechnenPage()),
      );

  /// The arithmetic as a row in the maths subject of the outline.
  Widget _rechnenZeile() => InkWell(
        onTap: () => _oeffnen(const RechnenPage()),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(28, 4, 4, 4),
          child: Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Kopfrechnen',
                        style: TextStyle(fontWeight: FontWeight.w600)),
                    Text('Einmaleins, Plus und Minus, Textaufgaben',
                        style: TextStyle(fontSize: 12)),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Oben anheften',
                onPressed: _rechnenFavoritUmschalten,
                icon:
                    Icon(Icons.star_border, color: Theme.of(context).hintColor),
              ),
            ],
          ),
        ),
      );

  /// Pinned lists and the arithmetic: tiles when playful, rows when plain.
  List<Widget> _favoriten(List<Liste> alle) {
    final angeheftet = [
      for (final l in alle)
        if (favoriten.contains(l.schluessel)) l
    ];
    // nothing pinned: no favourites section; the arithmetic then stands in
    // the maths subject of the outline
    if (angeheftet.isEmpty && !_rechnenFavorit) return const [];
    if (Darstellung.sachlich) {
      return [
        SliverToBoxAdapter(child: _ueberschrift('Favoriten')),
        SliverList.list(children: [
          for (final l in angeheftet)
            ListenZeile(
              key: ValueKey('fav-${l.nr}'),
              liste: l,
              stand: staende[l.nr],
              favorit: true,
              neu: neu.contains(l.schluessel),
              onTap: () => _listeOeffnen(l),
              onFavorit: () => _favoritUmschalten(l),
            ),
          if (_rechnenFavorit)
            ListTile(
              title: const Text('Kopfrechnen',
                  style: TextStyle(fontWeight: FontWeight.w600)),
              subtitle: const Text('Einmaleins, Plus und Minus, Textaufgaben'),
              trailing: IconButton(
                tooltip: 'Nicht mehr oben',
                onPressed: _rechnenFavoritUmschalten,
                icon: Icon(Icons.star, color: Colors.amber[700]),
              ),
              onTap: () => _oeffnen(const RechnenPage()),
            ),
        ]),
      ];
    }
    return [
      SliverPadding(
        padding: const EdgeInsets.all(14),
        // two tiles on a phone, more on a tablet (not one huge tile)
        sliver: SliverGrid(
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 260,
            childAspectRatio: 1.1,
            mainAxisSpacing: 14,
            crossAxisSpacing: 14,
          ),
          delegate: SliverChildListDelegate([
            if (_rechnenFavorit) _rechnenKachel(stern: true),
            for (final l in angeheftet)
              ListenKachel(
                key: ValueKey(l.nr),
                titel: l.anzeigeTitel,
                beschreibung: l.beschreibung,
                stand: staende[l.nr],
                favorit: true,
                onFavorit: () => _favoritUmschalten(l),
                onTap: () => _listeOeffnen(l),
              ),
          ]),
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final alle = listen;
    final fertig = alle != null && alle.isNotEmpty;
    return LayoutBuilder(builder: (context, c) {
      final links = <Widget>[
        SliverToBoxAdapter(child: _kopf(context)),
        if (neuePakete.isNotEmpty)
          SliverToBoxAdapter(child: _neueInhalte(theme)),
        if (demoAktiv && (alle ?? []).isNotEmpty)
          SliverToBoxAdapter(child: _demoHinweis()),
      ];
      if (!fertig || c.maxWidth < Breite.zweiSpalten) {
        return _ziehen(CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [...links, ..._inhalt(alle)]));
      }
      // wide: pinned and today on the left, the outline of all lists on the
      // right, each scrolling by itself
      final teile = _inhaltTeile(alle, reiter: true);
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
              flex: 5,
              child: _ziehen(CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    ...links,
                    ...teile.$1,
                    const SliverToBoxAdapter(child: SizedBox(height: 24)),
                  ]))),
          Expanded(
              flex: 6,
              child: _ziehen(CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(
                        child: SizedBox(
                            height: MediaQuery.paddingOf(context).top)),
                    ...teile.$2,
                    const SliverToBoxAdapter(child: SizedBox(height: 24)),
                  ]))),
        ],
      );
    });
  }

  /// Everything below the header in one column.
  List<Widget> _inhalt(List<Liste>? alle) {
    if (alle != null && alle.isNotEmpty) {
      final t = _inhaltTeile(alle);
      return [
        ...t.$1,
        ...t.$2,
        const SliverToBoxAdapter(child: SizedBox(height: 24))
      ];
    }
    return [
      if (alle == null)
        const SliverFillRemaining(
            hasScrollBody: false,
            child: Center(child: CircularProgressIndicator()))
      else if (alle.isEmpty)
        SliverFillRemaining(
          hasScrollBody: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(14),
                child: SizedBox(height: 150, child: _rechnenKachel()),
              ),
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // a new installation: look at it first, without an
                        // invitation, before anything says one is needed
                        if (keinZugang) ...[
                          const Text(
                              'Erst mal anschauen? Die Demo-Klasse zeigt, '
                              'wie es geht.',
                              textAlign: TextAlign.center),
                          const SizedBox(height: 12),
                          demoLaedt
                              ? const CircularProgressIndicator()
                              : FilledButton.icon(
                                  key: const ValueKey('start-demo'),
                                  onPressed: _demoLaden,
                                  icon: const Icon(Icons.science),
                                  label: const Text('Demo-Klasse ausprobieren'),
                                ),
                          const SizedBox(height: 4),
                          Text(Demo.hinweis,
                              style: Theme.of(context).textTheme.bodySmall),
                          const SizedBox(height: 28),
                        ],
                        if (!keinZugang && !demoAktiv) ...[
                          // connected, but the class has nothing yet
                          const Text(
                              'Noch keine Inhalte – Heftfotos z. B. per '
                              'WhatsApp schicken.',
                              key: ValueKey('start-leer'),
                              textAlign: TextAlign.center),
                          if (whatsappNr != null) ...[
                            const SizedBox(height: 12),
                            FilledButton.icon(
                              key: const ValueKey('start-whatsapp'),
                              onPressed: () =>
                                  webseiteOeffnen(whatsappAdresse(whatsappNr!)),
                              icon: const Icon(Icons.chat),
                              label: const Text('Fotos per WhatsApp schicken'),
                            ),
                          ],
                        ] else
                          const Text(
                              'Noch keine Listen. Du brauchst eine Einladung – '
                              'sie kommt per Mail von den '
                              'Moderatoren. Danach verbindest du die App im '
                              'Eltern-Bereich.',
                              textAlign: TextAlign.center),
                        // a new installation, the access exists already
                        if (keinZugang && !kIsWeb) ...[
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            key: const ValueKey('start-zugang-vorhanden'),
                            onPressed: _zugangVorhanden,
                            icon: const Icon(Icons.login),
                            label: const Text('Ich habe schon einen Zugang'),
                          ),
                        ],
                        TextButton(
                            onPressed: _elternBereich,
                            child: const Text('Zum Eltern-Bereich')),
                        TextButton(
                            key: const ValueKey('start-webseite'),
                            onPressed: () =>
                                webseiteOeffnen('https://www.heftpilot.de/'),
                            child: const Text(
                                'So funktioniert es (heftpilot.de)')),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        )
    ];
  }

  /// The pinned and today's part, and the outline of all lists.
  (List<Widget>, List<Widget>) _inhaltTeile(List<Liste> alle,
          {bool reiter = false}) =>
      (
        [
          for (final h in hervorgehoben)
            if (h.listen(alle).isNotEmpty)
              SliverToBoxAdapter(child: _hervorhebung(h, h.listen(alle))),
          SliverToBoxAdapter(
            child: HeuteDran(
              vorschlaege: vorschlaege,
              onOeffnen: (v) async {
                await vorschlagOeffnen(context, v);
                if (mounted) await _laden();
              },
            ),
          ),
          ..._favoriten(alle),
        ],
        [
          SliverToBoxAdapter(child: _ueberschrift('Alle Listen')),
          SliverToBoxAdapter(
            child: GliederungAnsicht(
              reiter: reiter,
              gewaehlt: reiterFach ??
                  faecher
                      .where((f) => offen.contains(fachId(f)))
                      .map(fachId)
                      .firstOrNull,
              onWaehlen: (id) => setState(() => reiterFach = id),
              faecher: faecher,
              offen: offen,
              staende: staende,
              favoriten: favoriten,
              neu: neu,
              onUmschalten: _umschalten,
              onOeffnen: _listeOeffnen,
              onFavorit: _favoritUmschalten,
              onHeftAusblenden: _heftAusblenden,
              onAusgeblendetZeigen: () =>
                  _oeffnen(const AusgeblendeteHeftePage()),
              rechnenZeile: _rechnenFavorit ? null : _rechnenZeile(),
            ),
          ),
        ],
      );
}
