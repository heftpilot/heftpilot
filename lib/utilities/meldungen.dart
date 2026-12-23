import 'dart:convert';
import 'dart:math';

import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/daten/inhalt.dart';
import 'package:heftpilot/utilities/darstellung.dart';
import 'package:heftpilot/utilities/demo.dart';
import 'package:heftpilot/utilities/inhalte.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

/// Why a child thinks a card is wrong. Fixed reasons, no free text.
enum MeldeGrund {
  heftAnders('heft_anders', 'Steht in meinem Heft anders'),
  rechtschreibung('rechtschreibung', 'Rechtschreibfehler'),
  passtNicht('passt_nicht', 'Antwort passt nicht zur Frage'),
  fehlt('fehlt', 'Etwas fehlt');

  final String code;
  final String text;
  const MeldeGrund(this.code, this.text);

  static MeldeGrund? ausCode(Object? c) {
    for (final g in values) {
      if (g.code == c) return g;
    }
    return null;
  }
}

/// The moderators' answer to one report of this device.
class Rueckmeldung {
  final String kennung;

  /// true: confirmed and corrected; false: it was no mistake after all.
  final bool richtig;
  const Rueckmeldung(this.kennung, this.richtig);

  String get text => richtig
      ? Darstellung.text('⭐ Du hattest recht! Der Fehler ist korrigiert.',
          'Du hattest recht. Der Fehler ist korrigiert.')
      : 'Diesmal stimmte es doch – gut, dass du nachgeschaut hast.';
}

/// A card as the database knows it: its list and package, so a report can
/// say where it came from.
class MeldeOrt {
  final String klasse;
  final String liste;
  final String titel;
  final String? paket;

  /// Version of the package on the device; empty when not known.
  final String paketVersion;

  /// The list allows the button (`meldeknopf`).
  final bool meldeknopf;
  const MeldeOrt(
      this.klasse, this.liste, this.titel, this.paket, this.paketVersion,
      {this.meldeknopf = true});
}

/// One report of a child: "something is wrong with this card". It stays on
/// the device until the parents look at it and pass it on (Eltern-Bereich).
/// Holds no name and no answer of the child.
class Meldung {
  /// Random, tells reports apart; says nothing about the child.
  final String kennung;
  final String klasse;
  final String dokument;
  final String karte;
  final String richtung;
  final String liste;
  final String titel;

  /// The question of the card, so the parents see what it is about.
  final String frage;
  final String? paket;
  final String paketVersion;
  final MeldeGrund grund;

  /// ISO day, e.g. 2026-12-10.
  final String datum;

  const Meldung({
    required this.kennung,
    required this.klasse,
    required this.dokument,
    required this.karte,
    this.richtung = '',
    required this.liste,
    required this.titel,
    required this.frage,
    this.paket,
    this.paketVersion = '',
    required this.grund,
    required this.datum,
  });

  static Meldung _ausZeile(Map<String, Object?> z) => Meldung(
        kennung: z['kennung'] as String,
        klasse: z['klasse'] as String,
        dokument: z['dokument'] as String,
        karte: z['karte'] as String,
        richtung: z['richtung'] as String,
        liste: z['liste'] as String,
        titel: z['titel'] as String,
        frage: z['frage'] as String,
        paket: z['paket'] as String?,
        paketVersion: z['paket_version'] as String,
        grund: MeldeGrund.ausCode(z['grund']) ?? MeldeGrund.heftAnders,
        datum: z['datum'] as String,
      );
}

/// Reports of wrong cards: the parents' switch, saving, listing, deleting and
/// the text for passing them on. Nothing leaves the device by itself.
class Meldungen {
  static const _key = 'fehler_melden_an';

  /// Parents' switch; on by default. Off: the button is not shown.
  static bool an = true;

  /// Replaceable in tests.
  static DateTime Function() jetzt = DateTime.now;
  static Random zufall = Random.secure();

  static Future<void> laden() async {
    final prefs = await SharedPreferences.getInstance();
    an = prefs.getBool(_key) ?? true;
    kiAn = prefs.getBool(_kiKey) ?? false;
  }

  static Future<void> setzen(bool wert) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, wert);
    an = wert;
  }

  /// Where [karte] is stored. null for cards that are not in the database
  /// and for drafts a moderator is trying out: those cannot be reported.
  static Future<MeldeOrt?> ort(Karte karte) async {
    if (karte.nr <= 0) return null;
    final zeilen = await (await Ablage.db).rawQuery(
        'SELECT l.schluessel, l.titel, l.paket, l.klasse, l.meldeknopf '
        'FROM karte k '
        'JOIN liste l ON l.nr = k.liste WHERE k.nr = ?',
        [karte.nr]);
    if (zeilen.isEmpty) return null;
    final z = zeilen.first;
    final paket = z['paket'] as String?;
    if (paket != null && paket.startsWith(Liste.probePraefix)) return null;
    final prefs = await SharedPreferences.getInstance();
    return MeldeOrt(
      z['klasse'] as String,
      z['schluessel'] as String,
      z['titel'] as String,
      paket,
      paket == null ? '' : prefs.getString('paket_$paket') ?? '',
      meldeknopf: (z['meldeknopf'] as int? ?? 1) != 0,
    );
  }

  // ----------------------------------------------- hidden errors (the AI)

  static const _kiKey = 'versteckte_fehler_an';
  static const _kiHinweisKey = 'versteckte_fehler_hinweis';

  /// Parents' switch "Versteckte KI-Fehler"; off by default. Off: cards with
  /// a deliberately wrong answer are not shown at all.
  static bool kiAn = false;

  static Future<void> kiSetzen(bool wert) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kiKey, wert);
    // switched on: the child is told once at its next practice
    await prefs.setBool(_kiHinweisKey, wert);
    kiAn = wert;
  }

  /// true once after the switch was turned on (and forgets it).
  static Future<bool> kiHinweisFaellig() async {
    if (!kiAn) return false;
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_kiHinweisKey) != true) return false;
    await prefs.setBool(_kiHinweisKey, false);
    return true;
  }

  static const kiHinweisText =
      'In manchen Übungen versteckt die KI absichtlich '
      'Fehler – so wie sie auch echte Fehler macht. Kommt dir etwas komisch '
      'vor, tippe auf „Hier stimmt was nicht“.';

  /// Whether the cards of [liste] with a hidden error are left out of its
  /// counts (they are shown wrong instead, see [kiKartenFuer]).
  static bool ohneKi(Liste liste) =>
      kiAn && liste.versteckteFehler && !liste.istProbe;

  /// Up to two of the list's hidden-error cards, shown with their wrong
  /// answer, for a round; none when the switch is off, in repeat rounds (no
  /// list) and in drafts being tried out.
  static Future<List<Karte>> kiKartenFuer(Liste? liste,
      {bool alle = false}) async {
    if (!kiAn || liste == null || liste.istProbe || !liste.versteckteFehler) {
      return const [];
    }
    final karten = [
      for (final k in await Ablage.kiKarten(liste.nr)) k.alsKiAktiv()
    ];
    // [alle]: to find cards of an interrupted round again
    return alle ? karten : (karten..shuffle(zufall)).take(2).toList();
  }

  static const _gleicheKarte =
      'klasse = ? AND dokument = ? AND karte = ? AND richtung = ? '
      'AND paket_version = ?';

  /// Whether this card was already reported in this version of its package.
  static Future<bool> schonGemeldet(Karte karte, MeldeOrt ort) async {
    final n = Sqflite.firstIntValue(await (await Ablage.db)
        .rawQuery('SELECT COUNT(*) FROM meldung WHERE $_gleicheKarte', [
      ort.klasse,
      karte.dokument,
      karte.schluessel,
      karte.richtung?.name ?? '',
      ort.paketVersion,
    ]));
    return (n ?? 0) > 0;
  }

  /// Random UUID version 4, as the server's import expects.
  static String _kennung() {
    final b = List<int>.generate(16, (_) => zufall.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-'
        '${h.substring(16, 20)}-${h.substring(20)}';
  }

  /// The server takes at most this many reports per file.
  static const hoechstensJeDatei = 200;

  /// The export file the parents hand over (format `heftpilot-meldungen`,
  /// version 1): one file per class, at most [hoechstensJeDatei] reports,
  /// the newest first. No question text, no names.
  static List<String> exportDateien(List<Meldung> meldungen) {
    final nachKlasse = <String, List<Meldung>>{};
    for (final m in meldungen) {
      // The demo class has no moderators; nothing to hand over there.
      if (m.klasse == Demo.klasse) continue;
      nachKlasse.putIfAbsent(m.klasse, () => []).add(m);
    }
    final dateien = <String>[];
    nachKlasse.forEach((klasse, liste) {
      for (var i = 0; i < liste.length; i += hoechstensJeDatei) {
        final teil = liste.skip(i).take(hoechstensJeDatei);
        dateien.add(jsonEncode({
          'format': 'heftpilot-meldungen',
          'version': 1,
          'klasse': klasse,
          'meldungen': [
            for (final m in teil)
              {
                'kennung': m.kennung,
                'dokument': m.dokument,
                'schluessel': m.karte,
                'richtung': m.richtung.isEmpty ? null : m.richtung,
                'liste': m.liste,
                'paket': m.paketVersion,
                'grund': m.grund.code,
                'datum': m.datum,
              }
          ],
        }));
      }
    });
    return dateien;
  }

  static String _tag(DateTime t) => '${t.year.toString().padLeft(4, '0')}-'
      '${t.month.toString().padLeft(2, '0')}-'
      '${t.day.toString().padLeft(2, '0')}';

  /// Saves a report. false when the card was already reported in this
  /// package version (once is enough). The learning progress stays untouched.
  static Future<bool> melden(
      Karte karte, MeldeOrt ort, MeldeGrund grund) async {
    if (await schonGemeldet(karte, ort)) return false;
    await (await Ablage.db).insert(
        'meldung',
        {
          'kennung': _kennung(),
          'klasse': ort.klasse,
          'dokument': karte.dokument,
          'karte': karte.schluessel,
          'richtung': karte.richtung?.name ?? '',
          'liste': ort.liste,
          'titel': ort.titel,
          'frage': karte.frage,
          'paket': ort.paket,
          'paket_version': ort.paketVersion,
          'grund': grund.code,
          'datum': _tag(jetzt()),
        },
        conflictAlgorithm: ConflictAlgorithm.ignore);
    return true;
  }

  /// All reports, the newest first.
  static Future<List<Meldung>> alle() async {
    final zeilen = await (await Ablage.db)
        .query('meldung', orderBy: 'datum DESC, rowid DESC');
    return zeilen.map(Meldung._ausZeile).toList();
  }

  static Future<int> anzahl() async =>
      Sqflite.firstIntValue(
          await (await Ablage.db).rawQuery('SELECT COUNT(*) FROM meldung')) ??
      0;

  static Future<void> loeschen(String kennung) async {
    await (await Ablage.db)
        .delete('meldung', where: 'kennung = ?', whereArgs: [kennung]);
  }

  static Future<void> alleLoeschen() async {
    await (await Ablage.db).delete('meldung');
  }

  // ------------------------------------------------ answer of the moderators

  static const _gezeigtKey = 'meldungen_gezeigt';

  /// The page of the account where the parents hand in the file; null for the
  /// demo class and for an address that is not https.
  static Uri? einreichAdresse(ServerZugang? z) {
    if (z == null || Demo.istDemo(z) || z.klasse.isEmpty) return null;
    final basis = Uri.tryParse(z.basis);
    if (basis == null || basis.scheme != 'https' || basis.host.isEmpty) {
      return null;
    }
    return Uri(
        scheme: 'https',
        host: basis.host,
        port: basis.hasPort ? basis.port : null,
        path: '/konto/meldungen/neu',
        queryParameters: {'klasse': z.klasse});
  }

  /// What a `meldungen.json` says about reports of this device that were not
  /// shown yet: first the confirmed ones, then "no mistake". Reports of other
  /// classes and ids this device does not know are ignored; a broken file
  /// gives an empty list.
  static Future<List<Rueckmeldung>> neueRueckmeldungen(
      String klasse, String? json) async {
    if (json == null) return [];
    final Set<String> bestaetigt, keinFehler;
    try {
      final d = jsonDecode(json) as Map<String, dynamic>;
      if (d['format'] != 'heftpilot-meldungen-stand') return [];
      Set<String> liste(Object? v) =>
          {for (final x in (v as List? ?? const [])) x as String};
      bestaetigt = liste(d['bestaetigt']);
      keinFehler = liste(d['kein_fehler']);
    } on Object {
      return [];
    }
    final prefs = await SharedPreferences.getInstance();
    final gezeigt = (prefs.getStringList(_gezeigtKey) ?? []).toSet();
    final eigene = (await (await Ablage.db).query('meldung',
            columns: ['kennung'], where: 'klasse = ?', whereArgs: [klasse]))
        .map((z) => z['kennung'] as String)
        .toSet();
    return [
      for (final k in eigene)
        if (!gezeigt.contains(k) &&
            (bestaetigt.contains(k) || keinFehler.contains(k)))
          Rueckmeldung(k, bestaetigt.contains(k)),
    ]..sort((a, b) => a.richtig == b.richtig ? 0 : (a.richtig ? -1 : 1));
  }

  /// Remembers that these were shown; each answer is shown once.
  static Future<void> alsGezeigt(Iterable<Rueckmeldung> r) async {
    final prefs = await SharedPreferences.getInstance();
    final gezeigt = (prefs.getStringList(_gezeigtKey) ?? []).toSet()
      ..addAll(r.map((x) => x.kennung));
    await prefs.setStringList(_gezeigtKey, gezeigt.toList());
  }

  static DateTime? _zuletztGeprueft;

  /// Asks the server for the answers to the reports of the active class (at
  /// most once an hour, only when there are reports and not in the demo
  /// class). Empty when there is nothing new. [erzwingen] skips the hour.
  static Future<List<Rueckmeldung>> rueckmeldungenPruefen(
      {bool erzwingen = false}) async {
    final z = await Inhalte.zugang();
    if (z == null || Demo.istDemo(z) || z.klasse.isEmpty) return [];
    final jetztZeit = jetzt();
    if (!erzwingen &&
        _zuletztGeprueft != null &&
        jetztZeit.difference(_zuletztGeprueft!) < const Duration(hours: 1)) {
      return [];
    }
    final offen = Sqflite.firstIntValue(await (await Ablage.db).rawQuery(
            'SELECT COUNT(*) FROM meldung WHERE klasse = ?', [z.klasse])) ??
        0;
    if (offen == 0) return [];
    _zuletztGeprueft = jetztZeit;
    return neueRueckmeldungen(z.klasse, await Inhalte.meldungenStand(z));
  }

  /// The text the parents pass on: what is wrong with which card, no names.
  static String bericht(List<Meldung> meldungen) {
    final b = StringBuffer()
      ..writeln('Heftpilot – gemeldete Fehler in Karten')
      ..writeln('Anzahl: ${meldungen.length}')
      ..writeln();
    var i = 0;
    for (final m in meldungen) {
      i++;
      b
        ..writeln('$i) ${m.titel}')
        ..writeln('   Karte: ${m.frage}')
        ..writeln('   Grund: ${m.grund.text}')
        ..writeln('   Klasse: ${m.klasse}, Liste: ${m.liste}, '
            'Karten-Schlüssel: ${m.dokument} / ${m.karte}'
            '${m.richtung.isEmpty ? '' : ' (${m.richtung})'}')
        ..writeln('   Paket: ${m.paket ?? '-'}'
            '${m.paketVersion.isEmpty ? '' : ' ${m.paketVersion}'}')
        ..writeln('   Datum: ${m.datum}, Kennung: ${m.kennung}')
        ..writeln();
    }
    return b.toString().trimRight();
  }
}
