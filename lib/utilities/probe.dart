import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/daten/inhalt.dart';
import 'package:heftpilot/daten/listendatei.dart';
import 'package:heftpilot/daten/paket_zip.dart';
import 'package:heftpilot/utilities/inhalte.dart';
import 'package:heftpilot/utilities/zugaenge.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The link of the account page of a draft: `heftpilot://probe?basis=<url>
/// &entwurf=<id>&klasse=<kennung>`; `basis` is
/// `https://<host>/api/v1/klassen/<kennung>/entwuerfe/<id>/`.
class ProbeLink {
  /// Address of the draft with a slash at the end.
  final Uri basis;
  final String entwurf;
  final String klasse;
  const ProbeLink(this.basis, this.entwurf, this.klasse);

  /// Address of the status query of the class (many drafts at once).
  Uri get stand => Uri(
      scheme: basis.scheme,
      host: basis.host,
      port: basis.hasPort ? basis.port : null,
      path: '/api/v1/klassen/$klasse/entwuerfe/stand');
}

final _kennung = RegExp(r'^[A-Za-z0-9_.-]{1,80}$');
final _entwurfsId = RegExp(r'^[A-Za-z0-9-]{1,64}$');

/// The draft of a link; null for anything that does not look like one: only
/// https, the path of the draft API, the id of the draft in it.
ProbeLink? probeAusLink(Uri uri) {
  if (uri.scheme != 'heftpilot' || uri.host != 'probe') return null;
  final b = Uri.tryParse((uri.queryParameters['basis'] ?? '').trim());
  final entwurf = uri.queryParameters['entwurf']?.trim() ?? '';
  final klasse = uri.queryParameters['klasse']?.trim() ?? '';
  if (b == null ||
      b.scheme != 'https' ||
      b.host.isEmpty ||
      b.hasQuery ||
      b.hasFragment ||
      !_entwurfsId.hasMatch(entwurf) ||
      !_kennung.hasMatch(klasse)) {
    return null;
  }
  final p = b.pathSegments.where((t) => t.isNotEmpty).toList();
  if (p.length != 6 ||
      p[0] != 'api' ||
      p[1] != 'v1' ||
      p[2] != 'klassen' ||
      p[3] != klasse ||
      p[4] != 'entwuerfe' ||
      p[5] != entwurf) {
    return null;
  }
  return ProbeLink(b.replace(path: '${b.path.replaceAll(RegExp(r'/+$'), '')}/'),
      entwurf, klasse);
}

/// A card of the draft as the entry file has it (from the catalogue of the
/// draft): the question and answer as written, gaps in square brackets.
class ProbeKarte {
  final String frage;

  /// null for a multiple choice card (see [richtig]).
  final String? antwort;
  final List<String> richtig;
  final List<String> falsch;
  const ProbeKarte(this.frage, this.antwort, this.richtig, this.falsch);

  bool get mehrfach => antwort == null && richtig.length >= 2;

  Map<String, Object?> toJson() =>
      {'frage': frage, 'antwort': antwort, 'richtig': richtig, 'falsch': falsch};

  static ProbeKarte? ausJson(Object? j) {
    if (j is! Map) return null;
    List<String> liste(Object? x) =>
        [if (x is List) for (final e in x) '$e'];
    return ProbeKarte('${j['frage'] ?? ''}',
        j['antwort'] == null ? null : '${j['antwort']}',
        liste(j['richtig']), liste(j['falsch']));
  }
}

/// What the app remembers of a draft it holds.
class ProbeEintrag {
  final String entwurf;
  final String titel;
  final String pfad;

  /// Time stamp of the draft when it was loaded.
  final String geaendert;
  final Uri basis;
  final String klasse;

  /// The cards as written, by key; empty when the server sends none.
  final Map<String, ProbeKarte> karten;
  const ProbeEintrag(
      this.entwurf, this.titel, this.pfad, this.geaendert, this.basis, this.klasse,
      {this.karten = const {}});

  Map<String, Object?> toJson() => {
        'entwurf': entwurf,
        'titel': titel,
        'pfad': pfad,
        'geaendert': geaendert,
        'basis': '$basis',
        'klasse': klasse,
        'karten': {for (final e in karten.entries) e.key: e.value.toJson()},
      };

  static ProbeEintrag? ausJson(Object? j) {
    if (j is! Map) return null;
    final basis = Uri.tryParse('${j['basis']}');
    if (basis == null) return null;
    final k = j['karten'];
    return ProbeEintrag('${j['entwurf']}', '${j['titel']}', '${j['pfad']}',
        '${j['geaendert']}', basis, '${j['klasse']}',
        karten: {
          if (k is Map)
            for (final e in k.entries)
              if (ProbeKarte.ausJson(e.value) case final p?) '${e.key}': p
        });
  }
}

/// Drafts a moderator tries out in the app before approving them. The lists
/// are kept apart from the class's ([Liste.probePraefix]); the learning
/// progress hangs on the same keys as the later entry, so it carries over.
class Probe {
  /// Counts up when a card of a draft was changed (and the draft loaded
  /// again): pages with the old cards go away.
  static final ValueNotifier<int> geaendert = ValueNotifier(0);

  static const _key = 'probe_eintraege';

  /// The drafts the device holds, as remembered.
  static Future<List<ProbeEintrag>> eintraege() async {
    final prefs = await SharedPreferences.getInstance();
    final roh = prefs.getString(_key);
    if (roh == null) return [];
    try {
      return [
        for (final e in jsonDecode(roh) as List)
          if (ProbeEintrag.ausJson(e) case final p?) p
      ];
    } on Object {
      return [];
    }
  }

  static Future<void> _speichern(List<ProbeEintrag> alle) async {
    await (await SharedPreferences.getInstance())
        .setString(_key, jsonEncode([for (final e in alle) e.toJson()]));
  }

  /// Package id of a draft's lists.
  static String paketId(String entwurf, String paket) =>
      '${Liste.probePraefix}$entwurf.$paket';

  /// Which class of this device a draft belongs to: `wechseln` is the entry
  /// to switch to first (the draft is of another class of the device),
  /// `fehler` says why the draft cannot be tried out (its class is not on
  /// this device); both null when the active class is the right one (or the
  /// device has no list of classes).
  static Future<({KlassenEintrag? wechseln, String? fehler})> klasseZumLink(
      ProbeLink link) async {
    List<KlassenEintrag> liste;
    KlassenEintrag? aktiv;
    try {
      liste = await Zugaenge.laden();
      aktiv = await Zugaenge.aktiv();
    } on Object {
      return (wechseln: null, fehler: null);
    }
    bool passt(KlassenEintrag e) =>
        Uri.tryParse(e.zugang.adresse.trim())?.host == link.basis.host &&
        e.zugang.klasse == link.klasse;
    if (aktiv != null && passt(aktiv)) return (wechseln: null, fehler: null);
    for (final e in liste) {
      if (passt(e)) return (wechseln: e, fehler: null);
    }
    if (liste.isEmpty) return (wechseln: null, fehler: null);
    return (
      wechseln: null,
      fehler: 'Dieser Entwurf gehört zur Klasse „${link.klasse}“, die auf '
          'diesem Gerät nicht eingetragen ist.'
    );
  }

  /// Loads the draft of [link] with the app's own access and puts its lists
  /// in; an earlier copy of the same draft is replaced. Credentials go only
  /// to the server the app is connected to.
  static Future<ProbeEintrag> laden(ProbeLink link) async {
    final z = await Inhalte.zugang();
    if (z == null) {
      throw const InhalteFehler(
          'Erst die App mit der Klasse verbinden, dann lassen sich Entwürfe '
          'ausprobieren.');
    }
    final eigener = Uri.tryParse(z.basis);
    if (eigener == null ||
        eigener.scheme != link.basis.scheme ||
        eigener.host != link.basis.host ||
        eigener.port != link.basis.port) {
      throw const InhalteFehler(
          'Dieser Entwurf liegt auf einem anderen Server als die Klasse der '
          'App.');
    }
    final katalogAntwort = await _holen(z.kopf, link.basis.resolve('katalog.json'));
    final Katalog katalog;
    String titel = '';
    String pfad = '';
    String geaendert = '';
    String eintragsSchluessel = '';
    var karten = <String, ProbeKarte>{};
    try {
      final j = jsonDecode(utf8.decode(katalogAntwort.bodyBytes))
          as Map<String, dynamic>;
      katalog = Katalog.fromJson(j);
      final p = j['probe'];
      if (p is Map) {
        titel = '${p['titel'] ?? ''}';
        pfad = '${p['pfad'] ?? ''}';
        geaendert = '${p['geaendert'] ?? ''}';
        final k = p['karten'];
        if (k is Map) {
          karten = {
            for (final e in k.entries)
              if (ProbeKarte.ausJson(e.value) case final x?) '${e.key}': x
          };
        }
      }
      final v = j['vorschau'];
      if (v is Map && v['eintrag'] is String) {
        eintragsSchluessel = v['eintrag'] as String;
      }
    } catch (_) {
      throw const InhalteFehler('Der Katalog des Entwurfs ist nicht lesbar.');
    }
    if (katalog.pakete.isEmpty) {
      throw const InhalteFehler('Der Entwurf enthält noch keine Übungen.');
    }
    await Ablage.probeEntfernen(link.entwurf);
    var anzahl = 0;
    for (final p in katalog.pakete) {
      final antwort = await _holen(z.kopf, link.basis.resolve(p.datei));
      final bytes = antwort.bodyBytes;
      if (p.sha256.isNotEmpty && sha256.convert(bytes).toString() != p.sha256) {
        throw const InhalteFehler(
            'Das Paket ist beim Laden beschädigt worden – bitte noch einmal.');
      }
      final tmp = await getTemporaryDirectory();
      final datei = File('${tmp.path}/probe_${link.entwurf}.zip');
      await datei.writeAsBytes(bytes);
      try {
        // the lists of the real class (progress keys), but a package of
        // their own and no place in the outline
        anzahl += await PaketZip.laden(datei,
            paket: paketId(link.entwurf, p.id),
            klasse: z.klasse,
            nur: (e) => gehoertZu(e, eintragsSchluessel, pfad));
      } on Exception catch (e) {
        throw InhalteFehler('Der Entwurf ließ sich nicht laden: $e');
      } finally {
        if (await datei.exists()) await datei.delete();
      }
    }
    if (anzahl == 0) {
      throw const InhalteFehler('Der Entwurf enthält noch keine Übungen.');
    }
    final eintrag = ProbeEintrag(
        link.entwurf,
        titel.isEmpty ? 'Entwurf' : titel,
        pfad,
        geaendert,
        link.basis,
        link.klasse,
        karten: karten);
    final alle = [
      for (final e in await eintraege())
        if (e.entwurf != link.entwurf) e,
      eintrag
    ];
    await _speichern(alle);
    return eintrag;
  }

  /// Whether a list of the subject package is the draft's: the package holds
  /// the whole subject with the draft in its place, but only the draft
  /// is tried out (the rest is the class's and is there anyway). The entry is
  /// known by its key (`mathe/2026-11-24-multiplikation`) or its path with
  /// `.md`; a list belongs to it when its cards come from it (also from one
  /// of its pages or parts: `<key>#…`).
  static bool gehoertZu(ListenEntwurf e, String eintrag, String pfad) {
    if (eintrag.isEmpty && pfad.isEmpty) return true;
    final namen = {
      if (eintrag.isNotEmpty) eintrag,
      if (pfad.isNotEmpty) pfad,
      if (pfad.toLowerCase().endsWith('.md'))
        pfad.substring(0, pfad.length - 3),
    };
    bool passt(String s) =>
        namen.any((n) => s == n || s.startsWith('$n#') || s.startsWith('$n~'));
    return e.dokumente.any(passt) || passt(e.schluessel);
  }

  /// The draft a probe package belongs to (`probe-<draft>.<package>`).
  static String? entwurfAusPaket(String? paket) {
    if (paket == null || !paket.startsWith(Liste.probePraefix)) return null;
    final rest = paket.substring(Liste.probePraefix.length);
    final i = rest.indexOf('.');
    return i < 0 ? rest : rest.substring(0, i);
  }

  static Future<ProbeEintrag?> eintrag(String entwurf) async {
    for (final e in await eintraege()) {
      if (e.entwurf == entwurf) return e;
    }
    return null;
  }

  /// The answer of a card as the entry file writes it: gaps in square
  /// brackets (`Die [Sonne] scheint`). The app keeps the plain text and the
  /// words of the gaps, so the first place of each word is bracketed; the
  /// server checks what comes back.
  static String antwortMitLuecken(Karte k) {
    var text = k.mehrfach ? k.richtig.join('\n') : k.antworten.join('\n');
    for (final w in k.luecken) {
      if (w.isEmpty || text.contains('[$w]')) continue;
      final i = text.indexOf(w);
      if (i >= 0) text = text.replaceRange(i, i + w.length, '[$w]');
    }
    return text;
  }

  /// Changes one card of the draft on the server (question, answer, wrong
  /// answers, right answers of a multiple choice card, or [loeschen]);
  /// only what is in [felder] changes. Then the draft is loaded again, so
  /// the exercises show the change (the card keeps its key, so does its
  /// progress). Returns the server's notes.
  static Future<List<String>> karteAendern(
          ProbeEintrag e, String karte, Map<String, Object?> felder) =>
      _kartePosten(e, 'karten/${Uri.encodeComponent(karte)}', felder);

  /// A new card at the end of the draft: [felder] are `frage` and `antwort`
  /// (or `richtig`, at least two, for multiple choice), maybe `falsch`. The
  /// draft is loaded again. Returns the server's notes.
  static Future<List<String>> karteNeu(
          ProbeEintrag e, Map<String, Object?> felder) =>
      _kartePosten(e, 'karten', felder, neu: true);

  static Future<List<String>> _kartePosten(
      ProbeEintrag e, String pfad, Map<String, Object?> felder,
      {bool neu = false}) async {
    final z = await Inhalte.zugang();
    if (z == null) {
      throw const InhalteFehler('Die App ist mit keiner Klasse verbunden.');
    }
    final eigener = Uri.tryParse(z.basis);
    if (eigener == null ||
        eigener.scheme != e.basis.scheme ||
        eigener.host != e.basis.host ||
        eigener.port != e.basis.port) {
      throw const InhalteFehler(
          'Dieser Entwurf liegt auf einem anderen Server als die Klasse der '
          'App.');
    }
    final adresse = e.basis.resolve(pfad);
    final http.Response antwort;
    try {
      antwort = await Inhalte.client
          .post(adresse,
              headers: {...z.kopf, 'Content-Type': 'application/json'},
              body: jsonEncode(felder))
          .timeout(const Duration(seconds: 60));
    } on Exception {
      throw const InhalteFehler(
          'Der Server antwortet nicht. Ist das WLAN oder das mobile Netz an?');
    }
    Object? j;
    try {
      j = jsonDecode(utf8.decode(antwort.bodyBytes));
    } on Object {
      j = null;
    }
    if (antwort.statusCode != 200) {
      final text = j is Map ? (j['fehler'] ?? j['text']) : null;
      throw InhalteFehler(text is String && text.isNotEmpty
          ? text
          : switch (antwort.statusCode) {
              401 => 'Der Zugang dieser App passt nicht zum Entwurf.',
              403 => 'Mit diesem Zugang lassen sich Entwürfe nicht ändern.',
              404 || 405 when neu =>
                'Der Entwurf ist nicht mehr offen, oder der Server kann noch '
                    'keine neuen Karten anlegen.',
              404 => 'Der Entwurf ist nicht mehr offen.',
              _ => 'Fehler vom Server (${antwort.statusCode}).',
            });
    }
    await laden(ProbeLink(e.basis, e.entwurf, e.klasse));
    geaendert.value++;
    final h = j is Map ? j['hinweise'] : null;
    return [if (h is List) for (final x in h) '$x'];
  }

  /// Takes a draft off the device (lists and note).
  static Future<void> entfernen(String entwurf) async {
    await Ablage.probeEntfernen(entwurf);
    await _speichern([
      for (final e in await eintraege())
        if (e.entwurf != entwurf) e
    ]);
  }

  /// Asks the server what became of the drafts: approved, rejected or
  /// deleted ones go (an approved one arrives as the real entry); one
  /// changed since it was loaded is loaded again. A server that cannot be
  /// reached changes nothing. Returns the titles of drafts that went away
  /// because they were approved.
  static Future<List<String>> aufraeumen() async {
    final alle = await eintraege();
    if (alle.isEmpty) return [];
    final z = await Inhalte.zugang();
    if (z == null) return [];
    final freigegeben = <String>[];
    // per class: one query for up to 50 drafts
    final nachKlasse = <String, List<ProbeEintrag>>{};
    for (final e in alle) {
      nachKlasse.putIfAbsent('${e.klasse}|${e.basis.origin}', () => []).add(e);
    }
    for (final gruppe in nachKlasse.values) {
      for (var i = 0; i < gruppe.length; i += 50) {
        final teil = gruppe.skip(i).take(50).toList();
        final erste = teil.first;
        final adresse = ProbeLink(erste.basis, erste.entwurf, erste.klasse)
            .stand
            .replace(queryParameters: {
          'ids': teil.map((e) => e.entwurf).join(',')
        });
        Map<String, dynamic> antwort;
        try {
          final r = await _holen(z.kopf, adresse);
          antwort = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
        } on Object {
          continue; // offline or not allowed: leave everything as it is
        }
        for (final e in teil) {
          final s = antwort[e.entwurf];
          final stand = s is Map ? '${s['stand']}' : 'geloescht';
          if (stand == 'offen') {
            final neu = s is Map ? '${s['geaendert'] ?? ''}' : '';
            if (neu.isNotEmpty && neu != e.geaendert) {
              try {
                await laden(ProbeLink(e.basis, e.entwurf, e.klasse));
              } on InhalteFehler {
                // stays as it is
              }
            }
            continue;
          }
          if (stand == 'freigegeben') freigegeben.add(e.titel);
          await entfernen(e.entwurf);
        }
      }
    }
    return freigegeben;
  }

  static Future<http.Response> _holen(
      Map<String, String> kopf, Uri adresse) async {
    final http.Response antwort;
    try {
      antwort = await Inhalte.client
          .get(adresse, headers: kopf)
          .timeout(const Duration(seconds: 60));
    } on Exception {
      throw const InhalteFehler(
          'Der Server antwortet nicht. Ist das WLAN oder das mobile Netz an?');
    }
    if (antwort.statusCode == 200) return antwort;
    String? text;
    try {
      final j = jsonDecode(utf8.decode(antwort.bodyBytes));
      if (j is Map && j['text'] is String) text = j['text'] as String;
    } on Object {
      text = null;
    }
    throw InhalteFehler(text ??
        switch (antwort.statusCode) {
          401 => 'Der Zugang dieser App passt nicht zum Entwurf.',
          403 => 'Mit diesem Zugang lassen sich Entwürfe nicht ausprobieren – '
              'das dürfen nur Moderatoren der Klasse.',
          404 => 'Der Entwurf ist nicht mehr offen.',
          409 => 'Der Entwurf lässt sich noch nicht bauen.',
          _ => 'Fehler vom Server (${antwort.statusCode}).',
        });
  }
}
