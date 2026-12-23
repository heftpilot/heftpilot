import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show ValueNotifier, kIsWeb;
import 'package:heftpilot/utilities/wochenplan.dart';
import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/daten/gliederung.dart';
import 'package:heftpilot/utilities/demo.dart';
import 'package:heftpilot/utilities/medien.dart';
import 'package:heftpilot/utilities/verbinden.dart';
import 'package:heftpilot/utilities/zugaenge.dart';
import 'package:heftpilot/daten/paket_zip.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Content server: a class folder like `https://www.heftpilot.de/<klasse>/` with
/// `katalog.json` and `pakete/*.zip`, protected by user and password.
/// Address and login are set in the parents' area; the password is kept in
/// the secure storage of the device (iOS keychain, Android keystore).

class ServerZugang {
  final String adresse;
  final String benutzer;
  final String passwort;
  const ServerZugang(this.adresse, this.benutzer, this.passwort);

  /// Always ends with "/" so relative paths can be appended.
  String get basis => adresse.endsWith('/') ? adresse : '$adresse/';

  /// Class folder: the last part of the address (`…/2026-27-5c/` →
  /// `2026-27-5c`). Part of the keys of learning progress and stamps, so
  /// several classes on one device do not mix.
  String get klasse =>
      Uri.tryParse(adresse.trim())
          ?.pathSegments
          .where((t) => t.isNotEmpty)
          .lastOrNull ??
      '';

  Map<String, String> get kopf => {
        'Authorization':
            'Basic ${base64Encode(utf8.encode('$benutzer:$passwort'))}',
      };
}

class Paket {
  final String id;
  final String titel;
  final String version;
  final String stand;
  final String datei;
  final int groesse;
  final String sha256;
  final List<String> inhalt;

  /// Exercise books and topics (catalogue format 2); empty for older ones.
  final List<Heft> hefte;
  final List<Thema> themen;

  /// Format of the catalogue the package came with (1 when it has none).
  final int format;

  const Paket({
    required this.id,
    required this.titel,
    required this.version,
    required this.stand,
    required this.datei,
    required this.groesse,
    required this.sha256,
    required this.inhalt,
    this.hefte = const [],
    this.themen = const [],
    this.format = 1,
  });

  PaketGliederung get gliederung => PaketGliederung(titel, hefte, themen);

  factory Paket.fromJson(Map<String, dynamic> j, {int format = 1}) {
    final id = j['id'] as String;
    return Paket(
      id: id,
      titel: fachAnzeigeName(j['titel'] as String? ?? id),
      version: j['version'] as String,
      stand: j['stand'] as String? ?? '',
      datei: j['datei'] as String,
      groesse: j['groesse'] as int? ?? 0,
      sha256: j['sha256'] as String? ?? '',
      inhalt: ((j['inhalt'] as List?) ?? []).cast<String>(),
      format: format,
      hefte: [
        for (final h in (j['hefte'] as List?) ?? const [])
          if (h is Map)
            Heft(id, (h['nummer'] as num).toInt(), h['name'] as String? ?? '',
                h['ordnung'] as String? ?? 'datum'),
      ],
      themen: [
        for (final t in (j['themen'] as List?) ?? const [])
          if (t is Map)
            Thema(
                id,
                '${t['id']}',
                (t['heft'] as num?)?.toInt() ?? 0,
                '${t['nummer'] ?? ''}',
                t['name'] as String? ?? '',
                t['anzeige'] as String? ?? t['name'] as String? ?? ''),
      ],
    );
  }
}

/// The catalogue of a class: its packages (one per subject) and the
/// highlights.
class Katalog {
  final int format;
  final int? jahrgang;
  final List<Hervorhebung> hervorgehoben;
  final List<Paket> pakete;

  /// Address for problem reports (the one of the imprint); null when the
  /// server does not say or it does not look like a mail address.
  final String? kontakt;

  /// Name of the class as the server shows it, until when a test class
  /// is valid (ISO date) and where the contents come from; all null for
  /// catalogues built before the server said so.
  final String? anzeige;
  final String? gueltigBis;
  final String? quelltext;
  const Katalog(this.format, this.jahrgang, this.hervorgehoben, this.pakete,
      {this.kontakt, this.anzeige, this.gueltigBis, this.quelltext});

  factory Katalog.fromJson(Map<String, dynamic> j) {
    final format = (j['format'] as num?)?.toInt() ?? 1;
    return Katalog(
      format,
      (j['jahrgang'] as num?)?.toInt(),
      [
        for (final h in (j['hervorgehoben'] as List?) ?? const [])
          if (h is Map)
            Hervorhebung(
              '${h['id']}',
              h['anlass'] as String? ?? '',
              h['bis'] as String? ?? '',
              ((h['themen'] as List?) ?? const []).map((e) => '$e').toList(),
              ((h['dokumente'] as List?) ?? const []).map((e) => '$e').toList(),
              {
                for (final e in ((h['gewichte'] as Map?) ?? const {}).entries)
                  '${e.key}': (e.value as num?)?.toInt() ?? 1
              },
            ),
      ],
      [
        for (final p in (j['pakete'] as List?) ?? const [])
          Paket.fromJson(Map<String, dynamic>.from(p as Map), format: format),
      ],
      kontakt: Inhalte.mailAdresse(j['kontakt']),
      anzeige: _text(j['anzeige']),
      gueltigBis: _text(j['gueltig_bis']),
      quelltext: _text(j['quelltext']),
    );
  }

  static String? _text(Object? o) =>
      o is String && o.trim().isNotEmpty ? o.trim() : null;
}

/// Problems the parents' area and the start page explain in plain words.
class InhalteFehler implements Exception {
  final String text;
  const InhalteFehler(this.text);
  @override
  String toString() => text;
}

/// An answer of the preview server that is no content: 401 (not logged in),
/// 404, 409 (the draft still has errors, listed in [fehler]).
class VorschauFehler extends InhalteFehler {
  final int status;
  final List<String> fehler;
  const VorschauFehler(super.text,
      {required this.status, this.fehler = const []});

  /// Not logged in: the page offers the login of the account.
  bool get anmelden => status == 401;
}

/// What the preview loaded: the catalogue (one package) and the entry to
/// open, from the address or else from the catalogue.
class VorschauInhalt {
  final Katalog katalog;
  final String? eintrag;
  final int anzahl;
  const VorschauInhalt(this.katalog, this.eintrag, this.anzahl);
}

/// Result of connecting with a code.
class Verbunden {
  final String klasse;
  final String geraet;

  /// Lists loaded.
  final int anzahl;

  /// Why the contents could not be loaded (the access is entered anyway).
  final String? ladefehler;
  const Verbunden(this.klasse, this.geraet, this.anzahl, this.ladefehler);

  String get text {
    final wer = geraet.isEmpty ? 'Verbunden' : 'Verbunden als $geraet';
    final wo = klasse.isEmpty ? '' : ' (Klasse $klasse)';
    return ladefehler == null
        ? '$wer$wo – $anzahl Listen geladen.'
        : '$wer$wo. Die Inhalte konnten noch nicht geladen werden: '
            '$ladefehler Unter „Inhalte“ später nochmal versuchen.';
  }
}

class Inhalte {
  /// Replaceable in tests (package:http/testing.dart MockClient).
  static http.Client client = http.Client();

  /// Replaceable in tests (secure storage needs a device).
  static ServerZugang? Function()? zugangFuerTests;

  /// The access of the active class (see `zugaenge.dart`: the list of the
  /// classes on this device, one of them active); null without a class.
  static Future<ServerZugang?> zugang() async {
    if (zugangFuerTests != null) return zugangFuerTests!();
    return (await Zugaenge.aktiv())?.zugang;
  }

  /// Replaceable in tests (secure storage needs a device): called instead of
  /// writing the access.
  static Future<void> Function(ServerZugang?)? zugangSetzenFuerTests;

  /// Sets the access of the active class: another class replaces the active
  /// entry, the same class renews it, null takes the active entry out.
  /// Entries of other classes stay.
  static Future<void> zugangSetzen(ServerZugang? z) async {
    if (zugangSetzenFuerTests != null) {
      await zugangSetzenFuerTests!(z);
      return;
    }
    await Zugaenge.aktivenErsetzen(z);
  }

  // ------------------------------------------------------------ demo class

  /// Enters the access to the demo class and loads its contents, as if the
  /// parents had typed it in ("Eltern-Bereich → Inhalte-Server"). Only when
  /// no class of their own is entered: it would replace that access.
  /// Returns the number of lists loaded. If loading fails (offline), the
  /// access is taken back and the error is thrown, so the button can be
  /// tried again.
  static Future<int> demoEintragen() async {
    if (!_einzelzugang) {
      // the demo class is an entry like the others: added, or switched to
      final r = await _eintragenUndAktivieren(Demo.zugang);
      if (r.fehler != null) {
        // a new entry that could not be provided is taken back, so the
        // button can be tried again
        if (!r.erneuert) await Zugaenge.entfernen(r.kennung);
        throw r.fehler!;
      }
      return r.anzahl;
    }
    final vorher = await zugang();
    if (vorher != null && !Demo.istDemo(vorher)) {
      throw const InhalteFehler('Es ist schon eine eigene Klasse eingetragen. '
          'Die Demo-Klasse würde sie ersetzen.');
    }
    await zugangSetzen(Demo.zugang);
    try {
      final katalog = await katalogLesen();
      final ab = await abgewaehlt();
      var anzahl = 0;
      for (final p in katalog.pakete) {
        if (!ab.contains(p.id)) anzahl += await laden(p);
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('inhalte_neu', []);
      return anzahl;
    } catch (_) {
      if (vorher == null) await zugangSetzen(null);
      rethrow;
    }
  }

  /// Tests with [zugangFuerTests] / [zugangSetzenFuerTests] have one access
  /// and no list of classes (the secure storage needs a device).
  static bool get _einzelzugang =>
      zugangFuerTests != null || zugangSetzenFuerTests != null;

  /// Adds the class to the list of accesses and makes it the active one:
  /// as the first class, or the same class again, its contents are loaded
  /// in place; as another class, [klasseWechseln] provides it first and then
  /// swaps (the class before is parked). A failure is in `fehler`; the entry
  /// stays (`erneuert` tells whether it was there before).
  static Future<
          ({String kennung, bool erneuert, int anzahl, InhalteFehler? fehler})>
      _eintragenUndAktivieren(ServerZugang z, {String geraet = ''}) async {
    final vorher = await Zugaenge.aktiv();
    final r = await Zugaenge.hinzufuegen(z,
        geraet: geraet, aktivSetzen: vorher == null);
    final kennung = r.eintrag.kennung;
    var anzahl = 0;
    try {
      if (vorher == null || vorher.kennung == kennung) {
        if (vorher == null) await fremdeKlassenEntfernen();
        final katalog = await katalogLesen();
        final ab = await abgewaehlt();
        for (final p in katalog.pakete) {
          if (!ab.contains(p.id)) anzahl += await laden(p);
        }
        final prefs = await SharedPreferences.getInstance();
        await prefs.setStringList('inhalte_neu', []);
      } else {
        await klasseWechseln(kennung);
        anzahl = (await Ablage.listen()).length;
      }
    } on InhalteFehler catch (f) {
      return (kennung: kennung, erneuert: r.erneuert, anzahl: 0, fehler: f);
    }
    return (
      kennung: kennung,
      erneuert: r.erneuert,
      anzahl: anzahl,
      fehler: null
    );
  }

  /// Takes the demo class away again: its access and its lists. Classes of
  /// their own and what the child achieved (progress, stamps, stars) stay.
  static Future<void> demoEntfernen() async {
    if (!Demo.istDemo(await zugang())) return;
    await klasseAbmelden();
  }

  /// Signs the device off from its class: the access and everything that
  /// came from the class (lists, outline, highlights). Lists imported by
  /// hand and what the child achieved (progress, stamps, stars) stay.
  static Future<void> klasseAbmelden() async {
    if (_einzelzugang) {
      final z = await zugang();
      await zugangSetzen(null);
      if (z != null) await klasseDatenEntfernen(z.klasse);
      await Ablage.hervorhebungenErsetzen(const []);
      return;
    }
    final jetzt = await Zugaenge.aktiv();
    if (jetzt == null) return;
    final andere = [
      for (final e in await Zugaenge.laden())
        if (e.kennung != jetzt.kennung) e
    ];
    if (andere.isNotEmpty) {
      // another class takes over (provided first); if that is not possible
      // now, the entry goes anyway and the next one is loaded from the
      // start page
      try {
        await klasseWechseln(andere.first.kennung);
      } on InhalteFehler {
        await klasseDatenEntfernen(jetzt.zugang.klasse);
        await Ablage.hervorhebungenErsetzen(const []);
      }
    } else {
      await klasseDatenEntfernen(jetzt.zugang.klasse);
      await Ablage.hervorhebungenErsetzen(const []);
    }
    await Zugaenge.entfernen(jetzt.kennung);
    await paketCacheLoeschen(jetzt.zugang.klasse);
  }

  /// Deletes the cached ZIPs of a class (it was taken out).
  static Future<void> paketCacheLoeschen(String klasse) async {
    final ordner = (await paketDatei(klasse, 'x')).parent;
    if (await ordner.exists()) await ordner.delete(recursive: true);
  }

  /// The lists of the demo class and what the app remembers of its packages
  /// (versions: otherwise a package of the same name in the class of its own
  /// counts as "already loaded"). Also asks the server again at the next
  /// start. Progress, stamps and stars stay.
  static Future<void> demoDatenEntfernen() => klasseDatenEntfernen(Demo.klasse);

  /// The lists of a class and what the app remembers of its packages.
  static Future<void> klasseDatenEntfernen(String klasse) async {
    final prefs = await SharedPreferences.getInstance();
    final weg = await Ablage.klasseEntfernen(klasse);
    for (final p in weg) {
      await paketVergessen(p);
    }
    final ab = (prefs.getStringList('faecher_abgewaehlt') ?? [])
        .where((p) => !weg.contains(p))
        .toList();
    await prefs.setStringList('faecher_abgewaehlt', ab);
    await prefs.setStringList('inhalte_neu', []);
    await prefs.remove('inhalte_geprueft');
  }

  /// The device moved to another class: the lists of the one before go.
  /// Same class (a new access to it): nothing to remove.
  static Future<void> vorigeKlasseEntfernen(
      ServerZugang? vorher, ServerZugang neu) async {
    if (vorher == null ||
        vorher.klasse.isEmpty ||
        vorher.klasse == neu.klasse) {
      return;
    }
    await klasseDatenEntfernen(vorher.klasse);
  }

  /// Lists of another class than the one entered are still on the device
  /// (left over from earlier switches): removes them. Lists imported by hand
  /// (no class) stay; with no access at all nothing is touched. True if
  /// there were any.
  static Future<bool> fremdeKlassenEntfernen() async {
    final z = await zugang();
    if (z == null) return false;
    final fremd = {
      for (final l in await Ablage.listen())
        if (l.klasse.isNotEmpty && l.klasse != z.klasse) l.klasse
    };
    for (final k in fremd) {
      await klasseDatenEntfernen(k);
    }
    return fremd.isNotEmpty;
  }

  // ------------------------------------------------- connect with a code

  /// Hands the code in (once, never sent again by itself), enters the access
  /// of this device the server answers with and loads the contents. The
  /// access stays even if loading fails afterwards: the code is used up, the
  /// access is good, and the contents can be loaded from "Inhalte" later
  /// ([Verbunden.ladefehler] says why not).
  /// A start code of a WhatsApp link: asks the server for a connect code of
  /// its own (it answers with a redirect to `heftpilot://verbinden?…`; the
  /// redirect is read, not followed). The start code is used up by this; if
  /// it is expired or used, the server shows no redirect.
  static Future<VerbindenCode> startEinloesen(StartCode start) async {
    const abgelaufen = InhalteFehler('Der Link ist abgelaufen oder schon '
        'benutzt. Schreib im WhatsApp-Chat von Heftpilot das Wort APP, dann '
        'kommt ein neuer.');
    final anfrage = http.Request('GET', start.appAdresse)
      ..followRedirects = false;
    final http.StreamedResponse antwort;
    try {
      antwort = await client.send(anfrage).timeout(const Duration(seconds: 30));
    } on SocketException {
      throw await _keineVerbindung(start.appAdresse);
    } on http.ClientException {
      throw await _keineVerbindung(start.appAdresse);
    } on Exception {
      throw const InhalteFehler('Der Server antwortet nicht. Bitte später '
          'nochmal versuchen.');
    }
    await antwort.stream.drain<void>();
    final ziel = antwort.headers['location'];
    final uri = ziel == null ? null : Uri.tryParse(ziel);
    final code = uri == null ? null : verbindenAusLink(uri);
    if (code == null || code.server.host != start.server.host) throw abgelaufen;
    return code;
  }

  /// Counts the connections made (by code, link or QR): the start page
  /// listens and draws itself again, also when the parents' area was opened
  /// from a link and not from the start page.
  static final ValueNotifier<int> verbunden = ValueNotifier(0);

  static Future<Verbunden> verbinden(VerbindenCode v) async {
    // the code is used up by the first try: refuse before, not after
    if (!_einzelzugang &&
        (await Zugaenge.laden()).length >= Zugaenge.hoechstens) {
      throw const InhalteFehler('Mehr als ${Zugaenge.hoechstens} Klassen gehen '
          'nicht. Bitte erst eine entfernen.');
    }
    final http.Response antwort;
    // the access of the class active now proves that the same person
    // connects another class (then no mail code is needed for the website)
    final aktiv =
        _einzelzugang ? await zugang() : (await Zugaenge.aktiv())?.zugang;
    final bisher = aktiv != null &&
            !Demo.istDemo(aktiv) &&
            Uri.tryParse(aktiv.adresse.trim())?.host == v.server.host
        ? {
            'klasse': aktiv.klasse,
            'benutzer': aktiv.benutzer,
            'passwort': aktiv.passwort,
          }
        : null;
    try {
      antwort = await client
          .post(v.adresse,
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode(
                  {'code': v.code, if (bisher != null) 'bisher': bisher}))
          .timeout(const Duration(seconds: 30));
    } on SocketException {
      throw await _keineVerbindung(v.adresse);
    } on http.ClientException {
      throw await _keineVerbindung(v.adresse);
    } on Exception {
      throw const InhalteFehler('Der Server antwortet nicht. Falls der Code '
          'nicht mehr geht, zeigt das Konto einen neuen.');
    }
    Object? json;
    try {
      json = jsonDecode(utf8.decode(antwort.bodyBytes));
    } catch (_) {
      json = null;
    }
    if (antwort.statusCode == 400 || antwort.statusCode == 410) {
      final fehler = json is Map ? json['fehler'] : null;
      throw InhalteFehler(fehler is String && fehler.isNotEmpty
          ? fehler
          : 'Der Code ist ungültig oder abgelaufen.');
    }
    if (antwort.statusCode != 200) {
      throw InhalteFehler('Fehler vom Server (${antwort.statusCode}).');
    }
    final a = VerbundenAntwort.ausJson(json);
    final adresse = a == null ? null : Uri.tryParse(a.server.trim());
    // the access must come from the server the code was handed in to
    if (a == null ||
        adressePruefen(a.server) != null ||
        adresse!.host != v.server.host) {
      throw const InhalteFehler('Die Antwort des Servers passt nicht.');
    }
    final neu = ServerZugang(a.server.trim(), a.benutzer, a.passwort);
    if (!_einzelzugang) {
      final r = await _eintragenUndAktivieren(neu, geraet: a.geraet);
      await ichMerken(neu);
      verbunden.value++;
      return Verbunden(a.klasse, a.geraet, r.anzahl, r.fehler?.text);
    }
    final vorher = await zugang();
    await zugangSetzen(neu);
    // another class than before (the demo class too): its lists go, the
    // new class' own come
    await vorigeKlasseEntfernen(vorher, neu);
    await fremdeKlassenEntfernen();
    var anzahl = 0;
    String? ladefehler;
    try {
      final katalog = await katalogLesen();
      final ab = await abgewaehlt();
      for (final p in katalog.pakete) {
        if (!ab.contains(p.id)) anzahl += await laden(p);
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('inhalte_neu', []);
    } on InhalteFehler catch (f) {
      ladefehler = f.text;
    }
    return Verbunden(a.klasse, a.geraet, anzahl, ladefehler);
  }

  /// Only https: iOS refuses plain http, and the password must not travel
  /// unencrypted.
  static String? adressePruefen(String adresse) {
    final uri = Uri.tryParse(adresse.trim());
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      return 'Die Adresse muss mit https:// beginnen.';
    }
    return null;
  }

  /// Parents' account page next to the class folders: drop the class folder,
  /// append `konto/` (`…/heftpilot/<klasse>/` → `…/heftpilot/konto/`).
  /// Null if the address is no https address with a class folder.
  static String? kontoAdresse(String adresse) {
    if (adressePruefen(adresse) != null) return null;
    final uri = Uri.parse(adresse.trim());
    final teile = uri.pathSegments.where((t) => t.isNotEmpty).toList();
    if (teile.isEmpty) return null;
    return uri.replace(
        pathSegments: [...teile.sublist(0, teile.length - 1), 'konto', ''],
        query: null,
        fragment: null).toString();
  }

  /// Whether a host name can be resolved (DNS only, nothing is fetched).
  /// Replaceable in tests.
  static Future<bool> Function(String host) aufloesbar = (host) async {
    if (kIsWeb) return true; // the browser cannot look up names
    try {
      final a = await InternetAddress.lookup(host)
          .timeout(const Duration(seconds: 10));
      return a.isNotEmpty;
    } on Exception {
      return false;
    }
  };

  /// Why the server cannot be reached: the server itself, a wrong address,
  /// or no internet at all (e.g. flight mode).
  static Future<InhalteFehler> _keineVerbindung(Uri adresse) async {
    if (await aufloesbar(adresse.host)) {
      return const InhalteFehler('Der Inhalte-Server antwortet nicht.');
    }
    if (await aufloesbar('example.com')) {
      return InhalteFehler(
          'Die Adresse „${adresse.host}“ gibt es nicht – bitte prüfen.');
    }
    return const InhalteFehler('Keine Verbindung zum Internet – ist WLAN an '
        'und der Flugmodus aus?');
  }

  /// First entry of an access: user or password typed wrong.
  static const zugangFalsch = 'Benutzer oder Passwort stimmen nicht.';

  /// An access that worked before is refused (401).
  static const zugangVorbei = 'Dieser Zugang gilt nicht mehr. Die Inhalte '
      'bleiben, neue kommen nicht. Bitte die Eltern fragen, ob sie das Handy '
      'neu verbinden (Einstellungen → Eltern-Bereich → Mit QR-Code '
      'verbinden).';

  static Future<http.Response> _holen(ServerZugang z, String pfad) async {
    final http.Response antwort;
    final adresse = Uri.parse(z.basis + pfad);
    try {
      antwort = await client
          .get(adresse, headers: z.kopf)
          .timeout(const Duration(seconds: 60));
    } on SocketException {
      throw await _keineVerbindung(adresse);
    } on http.ClientException {
      throw await _keineVerbindung(adresse);
    } on Exception {
      throw const InhalteFehler('Der Inhalte-Server antwortet nicht.');
    }
    if (antwort.statusCode == 401) {
      // Nothing is removed here: the lists and the progress stay. A device
      // that has loaded contents with this access before had its access
      // taken away on the server (family removed, account deleted); one
      // that has not just got the first entry wrong.
      final schonGeladen =
          (await Ablage.listen()).any((l) => l.klasse == z.klasse);
      if (schonGeladen) await _sperreMerken(z, true);
      throw InhalteFehler(schonGeladen ? zugangVorbei : zugangFalsch);
    }
    if (antwort.statusCode == 404) {
      throw const InhalteFehler('Unter dieser Adresse gibt es keine Inhalte.');
    }
    if (antwort.statusCode != 200) {
      throw InhalteFehler('Fehler vom Server (${antwort.statusCode}).');
    }
    await _sperreMerken(z, false);
    return antwort;
  }

  /// Remembers in the entry of the class that the server refuses its access
  /// (401 for one that worked) or accepts it again; only a change is
  /// written.
  static Future<void> _sperreMerken(ServerZugang z, bool gesperrt) async {
    if (_einzelzugang) return;
    try {
      await Zugaenge.aendern(KlassenEintrag.kennungVon(z), (e) {
        if (gesperrt) {
          return e.gesperrtSeit == null
              ? e.kopie(gesperrtSeit: DateTime.now())
              : e;
        }
        return e.gesperrtSeit == null ? e : e.kopie(entsperren: true);
      });
    } catch (_) {
      // the storage is a nicety here: the error text is what counts
    }
  }

  /// The catalogue as the server has it. Every successful fetch also takes
  /// over what the app keeps of it (see [abgleichen]).
  static Future<Katalog> katalogLesen() async {
    final z = await zugang();
    if (z == null) {
      throw const InhalteFehler('Kein Inhalte-Server eingerichtet.');
    }
    final katalog = await _katalogHolen(z);
    await abgleichen(katalog);
    await _nameMerken(z, katalog);
    await ichMerken(z);
    return katalog;
  }

  /// What the server knows about this person in this class
  /// (`<klasse>/ich.json`, same access as the catalogue): the own name of
  /// the class (taken over only while the device has none) and the WhatsApp
  /// number of the instance (kept per class; none = no WhatsApp entry).
  /// Older servers answer 404, an access that is refused 401: ignored, and
  /// a failure never disturbs the sync.
  static Future<void> ichMerken(ServerZugang z) async {
    if (_einzelzugang) return;
    try {
      final antwort = await client
          .get(Uri.parse('${z.basis}ich.json'), headers: z.kopf)
          .timeout(const Duration(seconds: 20));
      if (antwort.statusCode != 200) return;
      final j = jsonDecode(utf8.decode(antwort.bodyBytes));
      if (j is! Map) return;
      final name = j['eigener_name'];
      if (name is String && name.trim().isNotEmpty) {
        final neu = name.trim().length > 40
            ? name.trim().substring(0, 40)
            : name.trim();
        await Zugaenge.aendern(
            KlassenEintrag.kennungVon(z),
            (e) =>
                e.eigenerName.trim().isEmpty ? e.kopie(eigenerName: neu) : e);
      }
      final prefs = await SharedPreferences.getInstance();
      final nummer = j['whatsapp'];
      final schluessel = whatsappSchluessel(z);
      if (nummer is String && RegExp(r'^\d{8,15}$').hasMatch(nummer)) {
        await prefs.setString(schluessel, nummer);
      } else {
        await prefs.remove(schluessel);
      }
    } catch (_) {
      // a nicety: nothing here may break the sync
    }
  }

  static String whatsappSchluessel(ServerZugang z) =>
      'whatsapp_${KlassenEintrag.kennungVon(z)}';

  /// The WhatsApp number of the instance for the active class; null while
  /// the server gives none.
  static Future<String?> whatsappNummer() async {
    final z = await zugang();
    if (z == null || Demo.istDemo(z)) return null;
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(whatsappSchluessel(z));
  }

  /// The name the server gives the class goes into its entry (shown on the
  /// start page and in the list of classes).
  static Future<void> _nameMerken(ServerZugang z, Katalog k) async {
    if (_einzelzugang || k.anzeige == null) return;
    await Zugaenge.aendern(KlassenEintrag.kennungVon(z),
        (e) => e.name == k.anzeige ? e : e.kopie(name: k.anzeige));
  }

  /// The catalogue of any class with its access; nothing is taken over.
  static Future<Katalog> _katalogHolen(ServerZugang z) async {
    final antwort = await _holen(z, 'katalog.json');
    try {
      return Katalog.fromJson(
          jsonDecode(utf8.decode(antwort.bodyBytes)) as Map<String, dynamic>);
    } catch (_) {
      // also a TypeError from a field of the wrong type (an Error, not an
      // Exception)
      throw const InhalteFehler('Der Katalog des Servers ist nicht lesbar.');
    }
  }

  static Future<List<Paket>> katalog() async => (await katalogLesen()).pakete;

  // ---------------------------------------------------- chosen subjects

  /// Packages the parents switched off (nothing is loaded for them).
  static Future<Set<String>> abgewaehlt() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList('faecher_abgewaehlt') ?? []).toSet();
  }

  static Future<void> abwaehlen(String paket, bool ab) async {
    final prefs = await SharedPreferences.getInstance();
    final menge = (prefs.getStringList('faecher_abgewaehlt') ?? []).toSet();
    ab ? menge.add(paket) : menge.remove(paket);
    await prefs.setStringList('faecher_abgewaehlt', menge.toList());
  }

  /// A mail address as the server may send it: one @, no spaces or angle
  /// brackets (nothing that could add header lines to a mailto: link).
  /// Null for anything else.
  static String? mailAdresse(Object? wert) {
    if (wert is! String) return null;
    final a = wert.trim();
    if (a.length > 120) return null;
    return RegExp(r'^[^\s@<>"%,;?&]+@[^\s@<>"%,;?&]+\.[^\s@<>"%,;?&]+$')
            .hasMatch(a)
        ? a
        : null;
  }

  /// Where problem reports go, as the catalogue said last time.
  static Future<String?> kontakt() async =>
      mailAdresse((await SharedPreferences.getInstance()).getString('kontakt'));

  /// `meldungen.json` of the class: what the moderators made of the reports
  /// (next to `katalog.json`, same access, not part of a package). null for
  /// anything but a readable answer: 404, no connection, a broken file all
  /// mean "nothing new". Never changes the state of the access.
  static Future<String?> meldungenStand(ServerZugang z) async {
    try {
      final antwort = await client
          .get(Uri.parse('${z.basis}meldungen.json'), headers: z.kopf)
          .timeout(const Duration(seconds: 20));
      if (antwort.statusCode != 200) return null;
      return utf8.decode(antwort.bodyBytes);
    } on Object {
      return null;
    }
  }

  /// Year of the class from the catalogue (for the suggested look); null
  /// when the server did not say.
  static Future<int?> jahrgang() async =>
      (await SharedPreferences.getInstance()).getInt('jahrgang');

  /// Takes over what the catalogue says besides the packages: the
  /// highlights and the year; packages that are no longer in the catalogue
  /// (and their lists) are removed from the device. Only called with a
  /// catalogue that was read, so a fetch that fails changes nothing.
  static Future<void> abgleichen(Katalog k) async {
    final prefs = await SharedPreferences.getInstance();
    if (k.jahrgang != null) await prefs.setInt('jahrgang', k.jahrgang!);
    if (k.kontakt != null) await prefs.setString('kontakt', k.kontakt!);
    await Ablage.hervorhebungenErsetzen(k.hervorgehoben);
    await Wochenplan.gewichteMerken(k.hervorgehoben);
    // an empty catalogue is more likely a server slip than "all subjects gone"
    if (k.pakete.isEmpty) return;
    final im = {for (final p in k.pakete) p.id};
    for (final p in await Ablage.pakete()) {
      if (!im.contains(p)) await Ablage.paketEntfernen(p);
    }
  }

  static Future<String?> _gemerkt(String paketId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('paket_$paketId');
  }

  /// Whether all lists of the package are on the device. Lists can be
  /// deleted in the app; then the package must be loadable again.
  ///
  /// Compared are the titles of the lists that were loaded last time, not
  /// the ones the server has now: a new list on the server must not look
  /// like "deleted on purpose". A device that has not remembered titles yet
  /// (loaded by an older version) is fine with any list of the package.
  static Future<bool> vorhanden(Paket p) async {
    final titel = (await Ablage.listen())
        .where((l) => l.paket == p.id)
        .map((l) => l.titel)
        .toSet();
    if (titel.isEmpty) return false;
    final gemerkt = (await SharedPreferences.getInstance())
        .getStringList('$_titelKey${p.id}');
    return gemerkt == null || gemerkt.every(titel.contains);
  }

  /// Key of the remembered titles of a package's lists.
  static const _titelKey = 'inhalt_titel_';

  static Future<void> _titelMerken(String paketId) async {
    final titel = (await Ablage.listen())
        .where((l) => l.paket == paketId)
        .map((l) => l.titel)
        .toSet()
        .toList();
    await (await SharedPreferences.getInstance())
        .setStringList('$_titelKey$paketId', titel);
  }

  /// Forgets what is remembered of a package (versions, titles).
  static Future<void> paketVergessen(String paketId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('paket_$paketId');
    await prefs.remove('format2_$paketId');
    await prefs.remove('$_titelKey$paketId');
  }

  /// Version on the device; null when never loaded or its lists were
  /// deleted.
  static Future<String?> installierteVersion(Paket p) async {
    final v = await _gemerkt(p.id);
    if (v == null || !await vorhanden(p)) return null;
    return v;
  }

  /// For the hint on the start page: never loaded, or changed on the
  /// server. A package whose lists were deleted on purpose is not pushed
  /// again (it can still be loaded on the contents page).
  static Future<bool> istNeu(Paket p) async {
    if ((await abgewaehlt()).contains(p.id)) return false;
    final v = await _gemerkt(p.id);
    if (v == null) return true;
    if (!await vorhanden(p)) return false;
    return v != p.version || await mussNachgeladen(p);
  }

  /// A package loaded before the outline existed: its lists have no place
  /// yet, so it is loaded again (progress stays).
  ///
  /// Once only: after a load in format 2 the package is marked, so a list
  /// without a kind (or with one this app does not know) does not make the
  /// package load again at every start.
  static Future<bool> mussNachgeladen(Paket p) async {
    if (p.format < 2) return false;
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool('format2_${p.id}') ?? false) return false;
    return Ablage.listenOhneOrt(p.id);
  }

  /// Downloads a package, checks it and replaces its lists. Progress in the
  /// Wortkasten and stamps stay: both hang on the stable keys of the cards.
  /// The ZIP is also kept in the cache of its class (see [paketDatei]), so a
  /// parked class can be switched back to without the server.
  static Future<int> laden(Paket p) async {
    final z = await zugang();
    if (z == null) {
      throw const InhalteFehler('Kein Inhalte-Server eingerichtet.');
    }
    final datei = await paketBereitstellen(z, p, nurNeu: true);
    return _einspielen(z.klasse, p, datei);
  }

  /// Where the ZIP of a package of a class is kept while the class is
  /// parked: `<documents>/heftpilot_pakete/<klasse>/<id>.zip`.
  static Future<File> paketDatei(String klasse, String paketId) async {
    final doc = await getApplicationDocumentsDirectory();
    return File('${doc.path}/heftpilot_pakete/$klasse/$paketId.zip');
  }

  /// The ZIP of [p] in the cache of its class: taken from there when it is
  /// the version (checksum) the catalogue names, otherwise downloaded with
  /// [z] and checked. With [nurNeu] the cache is not used (a fresh download
  /// replaces it).
  static Future<File> paketBereitstellen(ServerZugang z, Paket p,
      {bool nurNeu = false}) async {
    final ziel = await paketDatei(z.klasse, p.id);
    if (!nurNeu && p.sha256.isNotEmpty && await ziel.exists()) {
      if (sha256.convert(await ziel.readAsBytes()).toString() == p.sha256) {
        return ziel;
      }
    }
    final antwort = await _holen(z, p.datei);
    final bytes = antwort.bodyBytes;
    if (p.sha256.isNotEmpty && sha256.convert(bytes).toString() != p.sha256) {
      throw const InhalteFehler(
          'Das Paket ist beim Laden beschädigt worden – bitte noch einmal.');
    }
    await ziel.parent.create(recursive: true);
    await ziel.writeAsBytes(bytes);
    return ziel;
  }

  /// Puts the lists of a ZIP into the database (new lists in, old ones of
  /// the package out, in one transaction: if the import breaks off, the old
  /// lists stay) and remembers the version.
  static Future<int> _einspielen(String klasse, Paket p, File datei) async {
    final int anzahl;
    try {
      anzahl = await PaketZip.laden(datei,
          paket: p.id,
          klasse: klasse,
          gliederung: p.format >= 2 ? p.gliederung : null);
    } on Exception catch (e) {
      throw InhalteFehler('Das Paket „${p.titel}“ ließ sich nicht laden: $e');
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('paket_${p.id}', p.version);
    await _titelMerken(p.id);
    if (p.format >= 2) await prefs.setBool('format2_${p.id}', true);
    await prefs.setStringList('inhalte_neu',
        (prefs.getStringList('inhalte_neu') ?? [])..remove(p.id));
    return anzahl;
  }

  // ------------------------------------------------------ class switch

  /// Switches the active class: "provide first, then swap". First the
  /// packages of the target class are on the device (cache or server); if
  /// that fails nothing has changed. Then the state of the active class is
  /// parked in its entry (switched-off packages, hidden books), its lists
  /// go, and the lists of the target come, with its parked state restored.
  /// Progress, stamps and stars stay (keys carry the class).
  static Future<void> klasseWechseln(String kennung) async {
    final ziel = await Zugaenge.eintrag(kennung);
    if (ziel == null) throw const InhalteFehler('Diese Klasse gibt es nicht.');
    final jetzt = await Zugaenge.aktiv();
    if (jetzt != null && jetzt.kennung == kennung) return;

    // 1. provide: catalogue and packages of the target
    final katalog = await _katalogHolen(ziel.zugang);
    final dateien = <Paket, File>{};
    final ab = ziel.abgewaehlt.toSet();
    for (final p in katalog.pakete) {
      if (ab.contains(p.id)) continue;
      dateien[p] = await paketBereitstellen(ziel.zugang, p);
    }

    // 2. park the active class: its state goes into its entry, its ZIPs
    // are in the cache (missing ones are fetched, best effort)
    final prefs = await SharedPreferences.getInstance();
    if (jetzt != null) {
      final abgewaehlt = (prefs.getStringList('faecher_abgewaehlt') ?? []);
      final ausgeblendet = (await Ablage.ausgeblendet()).toList();
      await Zugaenge.aendern(
          jetzt.kennung,
          (e) => e.kopie(
              abgewaehlt: abgewaehlt, ausgeblendet: ausgeblendet, neu: false));
      try {
        final k = await _katalogHolen(jetzt.zugang);
        for (final p in k.pakete) {
          if (!abgewaehlt.contains(p.id)) {
            await paketBereitstellen(jetzt.zugang, p);
          }
        }
      } on InhalteFehler {
        // offline: the package is fetched when the class is switched back to
      }
      await klasseDatenEntfernen(jetzt.zugang.klasse);
    }

    // 3. clear what belongs to no class: drafts being tried out, media
    // (kept by package id, the ZIPs bring them again), highlights
    for (final pk in {
      for (final l in await Ablage.probeListen())
        if (l.paket != null) l.paket!
    }) {
      await Ablage.paketEntfernen(pk);
    }
    await prefs.remove('probe_eintraege');
    final medien = await Medien.ordner();
    if (await medien.exists()) await medien.delete(recursive: true);
    await Ablage.hervorhebungenErsetzen(const []);

    // 4. swap: the target becomes active, its lists come, its state returns
    await Zugaenge.aktivSetzen(kennung);
    await Zugaenge.aendern(kennung, (e) => e.kopie(neu: false));
    await klasseDatenEntfernen(ziel.zugang.klasse);
    for (final e in dateien.entries) {
      await _einspielen(ziel.zugang.klasse, e.key, e.value);
    }
    await prefs.setStringList('faecher_abgewaehlt', ziel.abgewaehlt);
    for (final h in ziel.ausgeblendet) {
      final i = h.lastIndexOf('|');
      final nr = i < 0 ? null : int.tryParse(h.substring(i + 1));
      if (nr != null) await Ablage.heftAusblenden(h.substring(0, i), nr, true);
    }
    await abgleichen(katalog);
    await _nameMerken(ziel.zugang, katalog);
    await ichMerken(ziel.zugang);
    await prefs.setStringList('inhalte_neu', []);
    await prefs.remove('inhalte_geprueft');
  }

  // ------------------------------------------------------ browser preview

  /// Class of the lists of the preview (part of the keys of progress).
  static const vorschauKlasse = 'vorschau';

  /// The preview in the browser: catalogue and package from [basis] on the
  /// address of the page ([seite]), with the login cookie the browser sends
  /// by itself – no user, no password. The ZIP is unpacked in memory.
  static Future<VorschauInhalt> vorschauLaden(String basis,
      {String? eintrag, Uri? seite}) async {
    final adresse = (seite ?? Uri.base).resolve(basis);
    final katalogAntwort =
        await _vorschauHolen(adresse.resolve('katalog.json'));
    final Katalog katalog;
    final Object? vorschau;
    try {
      final j = jsonDecode(utf8.decode(katalogAntwort.bodyBytes))
          as Map<String, dynamic>;
      katalog = Katalog.fromJson(j);
      vorschau = j['vorschau'];
    } catch (_) {
      throw const InhalteFehler('Der Katalog der Vorschau ist nicht lesbar.');
    }
    var anzahl = 0;
    for (final p in katalog.pakete) {
      final antwort = await _vorschauHolen(adresse.resolve(p.datei));
      final bytes = antwort.bodyBytes;
      if (p.sha256.isNotEmpty && sha256.convert(bytes).toString() != p.sha256) {
        throw const InhalteFehler(
            'Das Paket ist beim Laden beschädigt worden – bitte neu laden.');
      }
      try {
        anzahl += await PaketZip.ausBytes(bytes,
            paket: p.id,
            klasse: vorschauKlasse,
            gliederung: p.format >= 2 ? p.gliederung : null);
      } on Exception catch (e) {
        throw InhalteFehler('Das Paket „${p.titel}“ ließ sich nicht laden: $e');
      }
    }
    final ausKatalog = vorschau is Map ? vorschau['eintrag'] : null;
    return VorschauInhalt(
        katalog,
        eintrag ??
            (ausKatalog is String && ausKatalog.isNotEmpty ? ausKatalog : null),
        anzahl);
  }

  static Future<http.Response> _vorschauHolen(Uri adresse) async {
    final http.Response antwort;
    try {
      antwort = await client.get(adresse).timeout(const Duration(seconds: 60));
    } on Exception {
      throw const InhalteFehler('Der Server antwortet nicht.');
    }
    if (antwort.statusCode == 200) return antwort;
    // errors come as JSON: {"text": …, "fehler": […]}
    Object? json;
    try {
      json = jsonDecode(utf8.decode(antwort.bodyBytes));
    } catch (_) {
      json = null;
    }
    final text = json is Map ? json['text'] : null;
    final fehler = json is Map ? json['fehler'] : null;
    throw VorschauFehler(
      text is String && text.isNotEmpty
          ? text
          : switch (antwort.statusCode) {
              401 => 'Bitte bei Heftpilot anmelden.',
              404 => 'Diese Vorschau gibt es nicht (mehr).',
              _ => 'Fehler vom Server (${antwort.statusCode}).',
            },
      status: antwort.statusCode,
      fehler: [
        if (fehler is List)
          for (final f in fehler) '$f'
      ],
    );
  }

  /// Packages that are new or changed; [] when offline or not set up.
  static Future<List<Paket>> neue() async {
    try {
      final alle = await katalog();
      final ergebnis = <Paket>[];
      for (final p in alle) {
        if (await istNeu(p)) ergebnis.add(p);
      }
      return ergebnis;
    } on InhalteFehler {
      return [];
    }
  }

  /// How often the start page asks the server for new contents. Was once
  /// a day; approvals in the browser build the packages at once, so a day
  /// was too slow.
  static const pruefAbstand = Duration(hours: 1);

  /// On start and when the app comes back to the front, at most every
  /// [pruefAbstand]: are there new contents?
  static Future<List<Paket>> neueWennFaellig({DateTime? jetzt}) async {
    if (await zugang() == null) return [];
    final prefs = await SharedPreferences.getInstance();
    final nun = jetzt ?? DateTime.now();
    // older versions stored only the day (2026-10-10): parses as midnight
    final zuletzt =
        DateTime.tryParse(prefs.getString('inhalte_geprueft') ?? '');
    // remember found updates so the hint stays until they are loaded
    final gemerkt = prefs.getStringList('inhalte_neu') ?? [];
    if (zuletzt != null &&
        nun.difference(zuletzt) < pruefAbstand &&
        gemerkt.isEmpty) {
      return [];
    }
    final neu = await neue();
    await prefs.setString('inhalte_geprueft', nun.toIso8601String());
    await prefs.setStringList('inhalte_neu', neu.map((p) => p.id).toList());
    return neu;
  }

  /// Whether the catalogue has contents of the parked class [e] that its
  /// cache does not hold: a package (not switched off) without a cached ZIP
  /// or with another checksum. Without checksums (old servers) only a
  /// missing ZIP counts.
  static Future<bool> geparktHatNeues(KlassenEintrag e, Katalog k) async {
    final ab = e.abgewaehlt.toSet();
    for (final p in k.pakete) {
      if (ab.contains(p.id)) continue;
      final datei = await paketDatei(e.zugang.klasse, p.id);
      if (!await datei.exists()) return true;
      if (p.sha256.isNotEmpty &&
          sha256.convert(await datei.readAsBytes()).toString() != p.sha256) {
        return true;
      }
    }
    return false;
  }

  /// The hourly check also looks at the parked classes: each one that has
  /// new contents gets the mark `neu` in its entry (the dot in "Meine
  /// Klassen"). A class the server does not answer for stays as it is (a
  /// 401 marks the access as expired on the way). Returns whether a mark
  /// changed.
  static Future<bool> geparkteKlassenPruefen({DateTime? jetzt}) async {
    if (_einzelzugang) return false;
    final prefs = await SharedPreferences.getInstance();
    final nun = jetzt ?? DateTime.now();
    final zuletzt =
        DateTime.tryParse(prefs.getString('klassen_geprueft') ?? '');
    if (zuletzt != null && nun.difference(zuletzt) < pruefAbstand) return false;
    final aktiv = await Zugaenge.aktiv();
    var geaendert = false;
    var geprueft = false;
    for (final e in await Zugaenge.laden()) {
      if (aktiv != null && e.kennung == aktiv.kennung) continue;
      if (Demo.istDemo(e.zugang)) continue;
      try {
        final k = await _katalogHolen(e.zugang);
        geprueft = true;
        final hat = await geparktHatNeues(e, k);
        final name = k.anzeige;
        if (hat != e.neu || (name != null && name != e.name)) {
          await Zugaenge.aendern(
              e.kennung,
              (x) => x.kopie(
                  neu: hat,
                  name: name != null && name.isNotEmpty ? name : null));
          geaendert = geaendert || hat != e.neu;
        }
      } on InhalteFehler {
        // offline or refused: the mark stays, next time again
      }
    }
    // checked once at least (offline for all: ask again soon)
    if (geprueft) {
      await prefs.setString('klassen_geprueft', nun.toIso8601String());
    }
    return geaendert;
  }

  /// Pulled down on the start page: asks the server now, not only every
  /// [pruefAbstand], and loads the packages whose version changed (or that
  /// were never loaded; switched-off subjects and lists deleted on purpose
  /// stay as they are). Returns the packages and the number of lists
  /// loaded; a server that cannot be reached throws [InhalteFehler].
  static Future<(int, int)> jetztAktualisieren({DateTime? jetzt}) async {
    final geaendert = [
      for (final p in await katalog())
        if (await istNeu(p)) p
    ];
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        'inhalte_geprueft', (jetzt ?? DateTime.now()).toIso8601String());
    final anzahl = await alleNeuenLaden(geaendert);
    return (geaendert.length, anzahl);
  }

  /// Loads all new packages (start page: "Jetzt laden").
  static Future<int> alleNeuenLaden(List<Paket> pakete) async {
    var anzahl = 0;
    for (final p in pakete) {
      anzahl += await laden(p);
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('inhalte_neu', []);
    return anzahl;
  }
}
