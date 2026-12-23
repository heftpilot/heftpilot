import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:heftpilot/daten/gliederung.dart';
import 'package:heftpilot/daten/inhalt.dart';
import 'package:heftpilot/daten/listendatei.dart';
import 'package:heftpilot/daten/schluessel.dart';
import 'package:heftpilot/daten/zaehler.dart';
import 'package:heftpilot/utilities/nutzung.dart';
import 'package:heftpilot/utilities/reise.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

/// The local database: lists, cards and parts, and everything the child has
/// achieved – learning progress, stamps, stars, rewards, interrupted rounds,
/// favourites. Contents hang on database numbers (new on every load),
/// achievements on stable keys, so loading a package again loses nothing.
class Ablage {
  static const dateiname = 'heftpilot.sqlite';

  /// Version of the layout below. A future version adds to it in
  /// [_aufruesten] without losing data.
  static const _version = 7;

  /// Tests set `inMemoryDatabasePath` here.
  static String? pfadFuerTests;

  static Database? _db;
  static Future<Database>? _oeffnen;

  static Future<Database> get db async =>
      _db ?? await (_oeffnen ??= _oeffnenJetzt());

  static Future<Database> _oeffnenJetzt() async {
    // the browser (preview) keeps nothing: the database lives in memory
    final pfad = pfadFuerTests ??
        (kIsWeb
            ? inMemoryDatabasePath
            : p.join(
                (await getApplicationDocumentsDirectory()).path, dateiname));
    final db = await openDatabase(
      pfad,
      version: _version,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: (db, version) => _aufruesten(db, 0, version),
      onUpgrade: _aufruesten,
    );
    _db = db;
    return db;
  }

  static Future<void> schliessen() async {
    final db = _db;
    _db = null;
    _oeffnen = null;
    await db?.close();
  }

  /// For tests that build an older database and let the app upgrade it.
  static Future<void> aufruestenFuerTests(Database db, int von, int bis) =>
      _aufruesten(db, von, bis);

  static Future<void> _aufruesten(Database db, int von, int bis) async {
    if (von < 1 && bis >= 1) {
      final b = db.batch();
      b.execute('''CREATE TABLE liste (
        nr INTEGER PRIMARY KEY AUTOINCREMENT,
        schluessel TEXT NOT NULL,
        titel TEXT NOT NULL,
        beschreibung TEXT NOT NULL DEFAULT '',
        paket TEXT,
        klasse TEXT NOT NULL DEFAULT '',
        datum TEXT,
        arbeitsblaetter TEXT,
        geladen INTEGER NOT NULL)''');
      b.execute('''CREATE TABLE karte (
        nr INTEGER PRIMARY KEY AUTOINCREMENT,
        liste INTEGER NOT NULL REFERENCES liste(nr) ON DELETE CASCADE,
        pos INTEGER NOT NULL,
        frage TEXT NOT NULL,
        antworten TEXT NOT NULL,
        medien TEXT,
        luecken TEXT NOT NULL,
        falsch TEXT NOT NULL,
        dokument TEXT NOT NULL,
        schluessel TEXT NOT NULL,
        richtung TEXT)''');
      b.execute('CREATE INDEX karte_liste ON karte(liste, pos)');
      b.execute('''CREATE TABLE teil (
        nr INTEGER PRIMARY KEY AUTOINCREMENT,
        liste INTEGER NOT NULL REFERENCES liste(nr) ON DELETE CASCADE,
        pos INTEGER NOT NULL,
        von INTEGER,
        bis INTEGER,
        dokument TEXT,
        titel TEXT)''');
      b.execute('CREATE INDEX teil_liste ON teil(liste, pos)');
      b.execute('''CREATE TABLE lernstand (
        klasse TEXT NOT NULL,
        dokument TEXT NOT NULL,
        schluessel TEXT NOT NULL,
        richtung TEXT NOT NULL,
        fach INTEGER NOT NULL,
        zuletzt TEXT,
        PRIMARY KEY (klasse, dokument, schluessel, richtung))''');
      b.execute('''CREATE TABLE stempel (
        schluessel TEXT PRIMARY KEY,
        kapitel TEXT NOT NULL,
        stadt TEXT NOT NULL,
        flagge TEXT NOT NULL,
        datum TEXT NOT NULL,
        folge INTEGER NOT NULL)''');
      b.execute('''CREATE TABLE stern (
        schluessel TEXT PRIMARY KEY,
        datum TEXT NOT NULL)''');
      b.execute('''CREATE TABLE belohnung (
        nr INTEGER PRIMARY KEY AUTOINCREMENT,
        stempel INTEGER NOT NULL,
        text TEXT NOT NULL,
        eingeloest INTEGER NOT NULL)''');
      b.execute('''CREATE TABLE runde (
        kapitel TEXT PRIMARY KEY,
        stand TEXT NOT NULL)''');
      b.execute('''CREATE TABLE favorit (
        schluessel TEXT PRIMARY KEY)''');
      await b.commit(noResult: true);
    }
    if (von < 2 && bis >= 2) {
      // outline (subject, exercise book, topic), multiple choice, "Neu"
      final b = db.batch();
      b.execute('ALTER TABLE liste ADD COLUMN art TEXT');
      b.execute('ALTER TABLE liste ADD COLUMN heft INTEGER');
      b.execute('ALTER TABLE liste ADD COLUMN thema TEXT');
      b.execute('ALTER TABLE liste ADD COLUMN reihenfolge INTEGER');
      b.execute('ALTER TABLE liste ADD COLUMN heftseite INTEGER');
      b.execute(
          "ALTER TABLE liste ADD COLUMN dokumente TEXT NOT NULL DEFAULT '[]'");
      b.execute(
          "ALTER TABLE karte ADD COLUMN richtig TEXT NOT NULL DEFAULT '[]'");
      b.execute('''CREATE TABLE fach (
        paket TEXT PRIMARY KEY,
        titel TEXT NOT NULL,
        pos INTEGER NOT NULL)''');
      b.execute('''CREATE TABLE heft (
        paket TEXT NOT NULL,
        nummer INTEGER NOT NULL,
        name TEXT NOT NULL,
        ordnung TEXT NOT NULL,
        pos INTEGER NOT NULL,
        PRIMARY KEY (paket, nummer))''');
      b.execute('''CREATE TABLE thema (
        paket TEXT NOT NULL,
        id TEXT NOT NULL,
        heft INTEGER NOT NULL,
        nummer TEXT NOT NULL,
        name TEXT NOT NULL,
        anzeige TEXT NOT NULL,
        pos INTEGER NOT NULL,
        PRIMARY KEY (paket, id))''');
      b.execute('''CREATE TABLE hervorhebung (
        id TEXT PRIMARY KEY,
        anlass TEXT NOT NULL,
        bis TEXT NOT NULL,
        themen TEXT NOT NULL,
        dokumente TEXT NOT NULL,
        pos INTEGER NOT NULL)''');
      b.execute('''CREATE TABLE neu (
        schluessel TEXT PRIMARY KEY,
        seit TEXT NOT NULL)''');
      b.execute('''CREATE TABLE ausgeblendet (
        paket TEXT NOT NULL,
        heft INTEGER NOT NULL,
        PRIMARY KEY (paket, heft))''');
      await b.commit(noResult: true);
    }
    if (von < 3 && bis >= 3) {
      // statistics: counts per card, practice time per day
      final b = db.batch();
      b.execute('''CREATE TABLE lernzaehler (
        klasse TEXT NOT NULL,
        dokument TEXT NOT NULL,
        schluessel TEXT NOT NULL,
        richtung TEXT NOT NULL,
        anzahl INTEGER NOT NULL,
        falsch INTEGER NOT NULL,
        erster TEXT,
        letzter TEXT,
        PRIMARY KEY (klasse, dokument, schluessel, richtung))''');
      b.execute('''CREATE TABLE uebungstag (
        tag TEXT PRIMARY KEY,
        sekunden INTEGER NOT NULL,
        antworten INTEGER NOT NULL)''');
      await b.commit(noResult: true);
    }
    if (von < 4 && bis >= 4) {
      // use for the parents: time per kind and time of day, sessions,
      // videos, cards made "sicher"; rewards with rules
      final b = db.batch();
      b.execute('''CREATE TABLE nutzung (
        tag TEXT NOT NULL,
        art TEXT NOT NULL,
        fenster TEXT NOT NULL,
        sekunden INTEGER NOT NULL,
        PRIMARY KEY (tag, art, fenster))''');
      b.execute('''CREATE TABLE nutzung_woche (
        woche TEXT NOT NULL,
        art TEXT NOT NULL,
        sekunden INTEGER NOT NULL,
        PRIMARY KEY (woche, art))''');
      b.execute('''CREATE TABLE sitzung_tag (
        tag TEXT PRIMARY KEY,
        anzahl INTEGER NOT NULL,
        sekunden INTEGER NOT NULL,
        laengste INTEGER NOT NULL)''');
      b.execute('''CREATE TABLE video_tag (
        tag TEXT PRIMARY KEY,
        geoeffnet INTEGER NOT NULL,
        angesehen INTEGER NOT NULL,
        sekunden INTEGER NOT NULL)''');
      b.execute('''CREATE TABLE sicher_erreicht (
        klasse TEXT NOT NULL,
        dokument TEXT NOT NULL,
        schluessel TEXT NOT NULL,
        richtung TEXT NOT NULL,
        tag TEXT NOT NULL,
        PRIMARY KEY (klasse, dokument, schluessel, richtung))''');
      b.execute(
          "ALTER TABLE belohnung ADD COLUMN art TEXT NOT NULL DEFAULT 'stempel'");
      b.execute(
          'ALTER TABLE belohnung ADD COLUMN wert INTEGER NOT NULL DEFAULT 0');
      b.execute(
          'ALTER TABLE belohnung ADD COLUMN wochen INTEGER NOT NULL DEFAULT 1');
      b.execute('ALTER TABLE belohnung ADD COLUMN seit TEXT');
      b.execute('UPDATE belohnung SET wert = stempel');
      await b.commit(noResult: true);
    }
    if (von < 5 && bis >= 5) {
      // reports of cards the child thinks are wrong (Eltern-Bereich); once
      // per card and package version, no name, no answer
      final b = db.batch();
      b.execute('''CREATE TABLE meldung (
        kennung TEXT PRIMARY KEY,
        klasse TEXT NOT NULL,
        dokument TEXT NOT NULL,
        karte TEXT NOT NULL,
        richtung TEXT NOT NULL DEFAULT '',
        liste TEXT NOT NULL,
        titel TEXT NOT NULL,
        frage TEXT NOT NULL,
        paket TEXT,
        paket_version TEXT NOT NULL DEFAULT '',
        grund TEXT NOT NULL,
        datum TEXT NOT NULL,
        UNIQUE (klasse, dokument, karte, richtung, paket_version))''');
      await b.commit(noResult: true);
    }
    if (von < 6 && bis >= 6) {
      // list switches (report button, hidden errors) and cards with a
      // deliberately wrong answer; all optional, old rows keep the defaults
      final b = db.batch();
      b.execute(
          'ALTER TABLE liste ADD COLUMN meldeknopf INTEGER NOT NULL DEFAULT 1');
      b.execute(
          'ALTER TABLE liste ADD COLUMN versteckte_fehler INTEGER NOT NULL DEFAULT 0');
      b.execute('ALTER TABLE karte ADD COLUMN ki_falsch TEXT');
      b.execute('ALTER TABLE karte ADD COLUMN ki_warum TEXT');
      b.execute('ALTER TABLE karte ADD COLUMN ki_heftstelle TEXT');
      await b.commit(noResult: true);
    }
    if (von < 7 && bis >= 7) {
      // the sentence of the reading text that proves the answer; optional,
      // old rows stay without
      await db.execute('ALTER TABLE karte ADD COLUMN beleg TEXT');
    }
  }

  // ------------------------------------------------------------ contents

  /// All lists in the order they were loaded.
  /// The lists of the class. Drafts a moderator tries out are not among them
  /// ([probeListen]): the children never see them, and they count in no
  /// statistic, plan or favourite.
  static Future<List<Liste>> listen() async {
    final zeilen = await (await db).query('liste',
        where: 'paket IS NULL OR paket NOT LIKE ?',
        whereArgs: ['${Liste.probePraefix}%'],
        orderBy: 'geladen, nr');
    return zeilen.map(_liste).toList();
  }

  /// The drafts being tried out (parents' area), oldest first.
  static Future<List<Liste>> probeListen() async {
    final zeilen = await (await db).query('liste',
        where: 'paket LIKE ?',
        whereArgs: ['${Liste.probePraefix}%'],
        orderBy: 'geladen, nr');
    return zeilen.map(_liste).toList();
  }

  /// Removes the lists of a draft (all its packages).
  static Future<void> probeEntfernen(String entwurf) async {
    final d = await db;
    final pakete = [
      for (final z in await d.rawQuery(
          'SELECT DISTINCT paket FROM liste WHERE paket LIKE ?',
          ['${Liste.probePraefix}$entwurf%']))
        z['paket'] as String
    ];
    for (final p in pakete) {
      await paketEntfernen(p);
    }
  }

  static Future<Liste?> liste(int nr) async {
    final zeilen =
        await (await db).query('liste', where: 'nr = ?', whereArgs: [nr]);
    return zeilen.isEmpty ? null : _liste(zeilen.first);
  }

  static Liste _liste(Map<String, Object?> z) => Liste(
        nr: z['nr'] as int,
        schluessel: z['schluessel'] as String,
        titel: z['titel'] as String,
        beschreibung: z['beschreibung'] as String,
        paket: z['paket'] as String?,
        klasse: z['klasse'] as String,
        datum: z['datum'] as String?,
        arbeitsblaetterJson: z['arbeitsblaetter'] as String?,
        art: ListenArt.ausText(z['art']),
        heft: z['heft'] as int?,
        thema: z['thema'] as String?,
        reihenfolge: z['reihenfolge'] as int?,
        heftseite: z['heftseite'] as int?,
        dokumente: _texte(z['dokumente']),
        meldeknopf: (z['meldeknopf'] as int? ?? 1) != 0,
        versteckteFehler: (z['versteckte_fehler'] as int? ?? 0) != 0,
      );

  /// Cards of a list in their order. [ohneKi]: without the cards that are
  /// shown with a deliberately wrong answer instead ([kiKarten]) – those are
  /// in no count, progress or statistic then.
  static Future<List<Karte>> karten(int liste, {bool ohneKi = false}) =>
      _karten(liste, ohneKi ? 'ki_falsch IS NULL' : '1 = 1');

  /// The cards of a list with a deliberately wrong answer.
  static Future<List<Karte>> kiKarten(int liste) =>
      _karten(liste, 'ki_falsch IS NOT NULL');

  static Future<List<Karte>> _karten(int liste, String und) async {
    final zeilen = await (await db).query('karte',
        where: 'liste = ? AND $und', whereArgs: [liste], orderBy: 'pos');
    final klasse = (await Ablage.liste(liste))?.klasse ?? '';
    return [
      for (final z in zeilen)
        Karte(
          kiFehler: z['ki_falsch'] == null
              ? null
              : KiFehler(
                  falsch: z['ki_falsch'] as String,
                  warum: z['ki_warum'] as String? ?? '',
                  heftstelle: z['ki_heftstelle'] as String? ?? ''),
          nr: z['nr'] as int,
          frage: z['frage'] as String,
          antworten: _texte(z['antworten']),
          beleg: z['beleg'] as String?,
          medien: z['medien'] as String?,
          luecken: _texte(z['luecken']),
          falsch: _texte(z['falsch']),
          richtig: _texte(z['richtig']),
          klasse: klasse,
          dokument: z['dokument'] as String,
          schluessel: z['schluessel'] as String,
          richtung: Richtung.ausText(z['richtung']),
        ),
    ];
  }

  static List<String> _texte(Object? json) => json == null
      ? const []
      : (jsonDecode(json as String) as List).cast<String>();

  /// Parts of a list in their order.
  static Future<List<Teil>> teile(int liste) async {
    final zeilen = await (await db)
        .query('teil', where: 'liste = ?', whereArgs: [liste], orderBy: 'pos');
    return [
      for (final z in zeilen)
        Teil(
          von: z['von'] as int?,
          bis: z['bis'] as int?,
          dokument: z['dokument'] as String?,
          titel: z['titel'] as String?,
        ),
    ];
  }

  static Future<List<int>> listenVonPaket(String paket) async {
    final zeilen = await (await db).query('liste',
        columns: ['nr'], where: 'paket = ?', whereArgs: [paket]);
    return [for (final z in zeilen) z['nr'] as int];
  }

  /// Deletes a list with its cards and parts. Learning progress, stamps and
  /// an interrupted round stay: they hang on keys, not on the list.
  static Future<void> listeLoeschen(int nr) async {
    await (await db).delete('liste', where: 'nr = ?', whereArgs: [nr]);
  }

  /// Takes over [entwuerfe] in their order, all or nothing. With [paket] the
  /// lists are marked as that server package, and its earlier lists are
  /// removed – only once the new ones are in. [gliederung] (subject name,
  /// exercise books, topics of the package) replaces the stored outline.
  ///
  /// Lists whose key shows up for the first time in an already known
  /// package are marked "Neu". Coming from the old format (no kinds): the
  /// stars of the old vocabulary lists (one per direction) go to the new
  /// lists (one per topic), see [_sterneUebertragen].
  static Future<int> uebernehmen(List<ListenEntwurf> alle,
      {String? paket, PaketGliederung? gliederung}) async {
    final entwuerfe = schluesselEindeutig(alle);
    return (await db).transaction((txn) async {
      final alt = paket == null
          ? const <Liste>[]
          : [
              for (final z in await txn
                  .query('liste', where: 'paket = ?', whereArgs: [paket]))
                _liste(z)
            ];
      final altRichtung = <int, String>{};
      for (final l in alt) {
        final k = await txn.query('karte',
            columns: ['richtung'],
            where: 'liste = ?',
            whereArgs: [l.nr],
            orderBy: 'pos',
            limit: 1);
        altRichtung[l.nr] =
            k.isEmpty ? '' : (k.first['richtung'] as String? ?? '');
      }
      final hoechste = Sqflite.firstIntValue(
              await txn.rawQuery('SELECT MAX(geladen) FROM liste')) ??
          0;
      var folge = hoechste;
      for (final e in entwuerfe) {
        final nr = await txn.insert('liste', {
          'schluessel': e.schluessel,
          'titel': e.titel,
          'beschreibung': e.beschreibung,
          'paket': paket,
          'klasse': e.klasse,
          'datum': e.datum,
          'arbeitsblaetter': e.arbeitsblaetterJson,
          'geladen': ++folge,
          'art': e.art?.name,
          'heft': e.heft,
          'thema': e.thema,
          'reihenfolge': e.reihenfolge,
          'heftseite': e.heftseite,
          'dokumente': jsonEncode(e.dokumente),
          'meldeknopf': e.meldeknopf ? 1 : 0,
          'versteckte_fehler': e.versteckteFehler ? 1 : 0,
        });
        final b = txn.batch();
        for (var i = 0; i < e.karten.length; i++) {
          final k = e.karten[i];
          b.insert('karte', {
            'liste': nr,
            'pos': i,
            'frage': k.frage,
            'antworten': jsonEncode(k.antworten),
            'beleg': k.beleg,
            'medien': k.medien,
            'luecken': jsonEncode(k.luecken),
            'falsch': jsonEncode(k.falsch),
            'richtig': jsonEncode(k.richtig),
            'dokument': k.dokument,
            'schluessel': k.schluessel,
            'richtung': k.richtung?.name,
            'ki_falsch': k.kiFehler?.falsch,
            'ki_warum': k.kiFehler?.warum,
            'ki_heftstelle': k.kiFehler?.heftstelle,
          });
        }
        for (var i = 0; i < e.teile.length; i++) {
          final t = e.teile[i];
          b.insert('teil', {
            'liste': nr,
            'pos': i,
            'von': t.von,
            'bis': t.bis,
            'dokument': t.dokument,
            'titel': t.titel,
          });
        }
        await b.commit(noResult: true);
      }

      // "Neu": only in a package that was there before and already had its
      // places (otherwise the update to the outline would mark everything)
      final jetzt = DateTime.now().toIso8601String();
      if (alt.isNotEmpty && alt.any((l) => l.art != null)) {
        final altKeys = {for (final l in alt) l.schluessel};
        for (final e in entwuerfe) {
          if (altKeys.contains(e.schluessel)) continue;
          await txn.insert('neu', {'schluessel': e.schluessel, 'seit': jetzt},
              conflictAlgorithm: ConflictAlgorithm.ignore);
        }
      }

      if (alt.any((l) => l.art == null) &&
          entwuerfe.any((e) => e.art != null)) {
        await _sterneUebertragen(
            txn, alt, altRichtung, entwuerfe, gliederung?.themen);
      }

      if (paket != null && gliederung != null) {
        final fachAlt = await txn.query('fach',
            columns: ['pos'], where: 'paket = ?', whereArgs: [paket]);
        final pos = fachAlt.isNotEmpty
            ? fachAlt.first['pos'] as int
            : (Sqflite.firstIntValue(
                        await txn.rawQuery('SELECT MAX(pos) FROM fach')) ??
                    -1) +
                1;
        await txn.insert(
            'fach', {'paket': paket, 'titel': gliederung.titel, 'pos': pos},
            conflictAlgorithm: ConflictAlgorithm.replace);
        await txn.delete('heft', where: 'paket = ?', whereArgs: [paket]);
        await txn.delete('thema', where: 'paket = ?', whereArgs: [paket]);
        for (var i = 0; i < gliederung.hefte.length; i++) {
          final h = gliederung.hefte[i];
          await txn.insert('heft', {
            'paket': paket,
            'nummer': h.nummer,
            'name': h.name,
            'ordnung': h.ordnung,
            'pos': i,
          });
        }
        for (var i = 0; i < gliederung.themen.length; i++) {
          final t = gliederung.themen[i];
          await txn.insert('thema', {
            'paket': paket,
            'id': t.id,
            'heft': t.heft,
            'nummer': t.nummer,
            'name': t.name,
            'anzeige': t.anzeige,
            'pos': i,
          });
        }
      }

      for (final l in alt) {
        await txn.delete('liste', where: 'nr = ?', whereArgs: [l.nr]);
      }
      return entwuerfe.length;
    });
  }

  /// Two lists of one load with the same key (two topics that start on the
  /// same exercise-book page: key = direction and first page) would share
  /// favourite, stars, "Neu" and the interrupted round. The first keeps its
  /// key (so it stays as it was), the others get the topic added.
  static List<ListenEntwurf> schluesselEindeutig(List<ListenEntwurf> liste) {
    final gesehen = <String>{};
    final ergebnis = <ListenEntwurf>[];
    for (final e in liste) {
      if (gesehen.add(e.schluessel)) {
        ergebnis.add(e);
        continue;
      }
      var neu = '${e.schluessel}~${e.thema ?? e.titel}';
      for (var n = 2; !gesehen.add(neu); n++) {
        neu = '${e.schluessel}~${e.thema ?? e.titel}$n';
      }
      ergebnis.add(e.mitSchluessel(neu));
    }
    return ergebnis;
  }

  /// Once, when a package changes from one vocabulary list per direction to
  /// one per topic: the stars of the old list (and of its pages, whose keys
  /// are `<list>#<page>`) are given to the new lists of the same direction
  /// that hold the page. A star of the whole old list goes to all new lists
  /// of that direction; a pinned (favourite) old list moves its pin to the
  /// first new list of that direction in outline order. Stamps need nothing: they hang on the pages.
  static Future<void> _sterneUebertragen(
      DatabaseExecutor txn,
      List<Liste> alt,
      Map<int, String> altRichtung,
      List<ListenEntwurf> neue,
      List<Thema>? themen) async {
    final sterne = {
      for (final z in await txn.query('stern')) z['schluessel'] as String
    };
    String richtungVon(ListenEntwurf e) =>
        e.karten.firstOrNull?.richtung?.name ?? '';
    final datum = DateTime.now().toIso8601String();
    Future<void> geben(String schluessel) =>
        txn.insert('stern', {'schluessel': schluessel, 'datum': datum},
            conflictAlgorithm: ConflictAlgorithm.ignore);

    for (final l in alt.where((l) => istVokabelTitel(l.titel))) {
      final richtung = altRichtung[l.nr] ?? '';
      final ziele = [
        for (final e in neue)
          if (e.art == ListenArt.vokabeln &&
              e.klasse == l.klasse &&
              richtungVon(e) == richtung)
            e
      ];
      if (sterne.contains(l.schluessel)) {
        for (final e in ziele) {
          await geben(e.schluessel);
        }
      }
      // a pinned old list: the first new list of that direction is pinned
      final favorit = await txn
          .query('favorit', where: 'schluessel = ?', whereArgs: [l.schluessel]);
      if (favorit.isNotEmpty && ziele.isNotEmpty) {
        // "first" as the outline shows it: exercise book, topic order, place
        final themenPos = {
          for (final (i, t) in (themen ?? const <Thema>[]).indexed) t.id: i
        };
        ziele.sort((a, b) {
          int c = (a.heft ?? 1 << 30).compareTo(b.heft ?? 1 << 30);
          if (c == 0) {
            c = (themenPos[a.thema] ?? 1 << 30)
                .compareTo(themenPos[b.thema] ?? 1 << 30);
          }
          return c != 0
              ? c
              : (a.reihenfolge ?? 1 << 30).compareTo(b.reihenfolge ?? 1 << 30);
        });
        await txn.delete('favorit',
            where: 'schluessel = ?', whereArgs: [l.schluessel]);
        await txn.insert('favorit', {'schluessel': ziele.first.schluessel},
            conflictAlgorithm: ConflictAlgorithm.ignore);
      }
      final vorne = '${l.schluessel}#';
      for (final s in sterne.where((s) => s.startsWith(vorne))) {
        final seite = s.substring(vorne.length);
        for (final e in ziele) {
          if (e.dokumente.contains(seite)) {
            await geben('${e.schluessel}#$seite');
          }
        }
      }
    }
  }

  // ------------------------------------------------------- outline, "Neu"

  /// Subject names by package, in catalogue order.
  static Future<Map<String, String>> faecher() async => {
        for (final z in await (await db).query('fach', orderBy: 'pos'))
          z['paket'] as String: z['titel'] as String
      };

  static Future<List<Heft>> hefte() async => [
        for (final z in await (await db).query('heft', orderBy: 'paket, pos'))
          Heft(z['paket'] as String, z['nummer'] as int, z['name'] as String,
              z['ordnung'] as String)
      ];

  static Future<List<Thema>> themen() async => [
        for (final z in await (await db).query('thema', orderBy: 'paket, pos'))
          Thema(
              z['paket'] as String,
              z['id'] as String,
              z['heft'] as int,
              z['nummer'] as String,
              z['name'] as String,
              z['anzeige'] as String)
      ];

  static Future<List<Hervorhebung>> hervorhebungen() async => [
        for (final z in await (await db).query('hervorhebung', orderBy: 'pos'))
          Hervorhebung(z['id'] as String, z['anlass'] as String,
              z['bis'] as String, _texte(z['themen']), _texte(z['dokumente']))
      ];

  /// Replaces the highlights with those of the catalogue.
  static Future<void> hervorhebungenErsetzen(List<Hervorhebung> liste) async {
    await (await db).transaction((txn) async {
      await txn.delete('hervorhebung');
      for (var i = 0; i < liste.length; i++) {
        final h = liste[i];
        await txn.insert('hervorhebung', {
          'id': h.id,
          'anlass': h.anlass,
          'bis': h.bis,
          'themen': jsonEncode(h.themen),
          'dokumente': jsonEncode(h.dokumente),
          'pos': i,
        });
      }
    });
  }

  /// Keys of lists still marked "Neu" (not opened yet, not older than
  /// [neuDauer]). Old marks are cleaned up.
  static Future<Set<String>> neuSchluessel({DateTime? jetzt}) async {
    final d = await db;
    final nun = jetzt ?? DateTime.now();
    final ergebnis = <String>{};
    for (final z in await d.query('neu')) {
      final k = z['schluessel'] as String;
      if (neuAktiv(z['seit'] as String, nun)) {
        ergebnis.add(k);
      } else {
        await d.delete('neu', where: 'schluessel = ?', whereArgs: [k]);
      }
    }
    return ergebnis;
  }

  /// The list was opened: no longer "Neu".
  static Future<void> neuLoeschen(String schluessel) async {
    await (await db)
        .delete('neu', where: 'schluessel = ?', whereArgs: [schluessel]);
  }

  /// `paket|heft` of the exercise books hidden in the app.
  static Future<Set<String>> ausgeblendet() async => {
        for (final z in await (await db).query('ausgeblendet'))
          heftSchluessel(z['paket'] as String, z['heft'] as int)
      };

  static Future<void> heftAusblenden(String paket, int heft, bool aus) async {
    final d = await db;
    if (aus) {
      await d.insert('ausgeblendet', {'paket': paket, 'heft': heft},
          conflictAlgorithm: ConflictAlgorithm.ignore);
    } else {
      await d.delete('ausgeblendet',
          where: 'paket = ? AND heft = ?', whereArgs: [paket, heft]);
    }
  }

  /// Whether lists of the package miss their place (loaded before the
  /// outline existed): they must be loaded again.
  static Future<bool> listenOhneOrt(String paket) async {
    final z = await (await db).query('liste',
        columns: ['nr'],
        where: 'paket = ? AND art IS NULL',
        whereArgs: [paket],
        limit: 1);
    return z.isNotEmpty;
  }

  /// Packages that have lists on the device.
  static Future<Set<String>> pakete() async => {
        for (final z in await (await db).rawQuery(
            'SELECT DISTINCT paket FROM liste WHERE paket IS NOT NULL '
            'AND paket NOT LIKE ?',
            ['${Liste.probePraefix}%']))
          z['paket'] as String
      };

  /// Removes everything a class brought: its packages with lists and outline
  /// (learning progress, stamps and stars stay). Returns the packages.
  static Future<List<String>> klasseEntfernen(String klasse) async {
    final d = await db;
    final pakete = [
      for (final z in await d.rawQuery(
          'SELECT DISTINCT paket FROM liste WHERE klasse = ? AND paket IS NOT NULL',
          [klasse]))
        z['paket'] as String
    ];
    for (final p in pakete) {
      await paketEntfernen(p);
    }
    await d.delete('liste', where: 'klasse = ?', whereArgs: [klasse]);
    return pakete;
  }

  /// Removes a package with its lists and its outline. Learning progress,
  /// stamps and stars stay: they hang on keys.
  static Future<void> paketEntfernen(String paket) async {
    await (await db).transaction((txn) async {
      await txn.delete('liste', where: 'paket = ?', whereArgs: [paket]);
      await txn.delete('fach', where: 'paket = ?', whereArgs: [paket]);
      await txn.delete('heft', where: 'paket = ?', whereArgs: [paket]);
      await txn.delete('thema', where: 'paket = ?', whereArgs: [paket]);
      await txn.delete('ausgeblendet', where: 'paket = ?', whereArgs: [paket]);
    });
  }

  // ---------------------------------------------------- learning progress

  /// All progress: key of the card ([Karte.lernSchluessel]) → box and when
  /// it was last practised.
  static Future<Map<String, (int, DateTime?)>> lernstaende() async {
    final zeilen = await (await db).query('lernstand');
    return {
      for (final z in zeilen)
        [z['klasse'], z['dokument'], z['schluessel'], z['richtung']]
            .join('\u001f'): (
          z['fach'] as int,
          DateTime.tryParse(z['zuletzt'] as String? ?? ''),
        ),
    };
  }

  static Future<void> lernstandSetzen(
      Karte k, int fach, DateTime zuletzt) async {
    await (await db).insert(
      'lernstand',
      {
        'klasse': k.klasse,
        'dokument': k.dokument,
        'schluessel': k.schluessel,
        'richtung': k.richtung?.name ?? '',
        'fach': fach,
        'zuletzt': zuletzt.toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ---------------------------------------------------------- statistics

  /// Counts per card, by [Karte.lernSchluessel].
  static Future<Map<String, KartenZaehler>> zaehler() async => {
        for (final z in await (await db).query('lernzaehler'))
          [
            z['klasse'],
            z['dokument'],
            z['schluessel'],
            z['richtung']
          ].join('\u001f'): KartenZaehler(
              z['anzahl'] as int,
              z['falsch'] as int,
              z['erster'] as String?,
              z['letzter'] as String?)
      };

  /// One answer to a card on [tag]: counts the card and the day.
  static Future<void> zaehlen(Karte k, bool richtig, String tag) async {
    await (await db).transaction((txn) async {
      final wo = {
        'klasse': k.klasse,
        'dokument': k.dokument,
        'schluessel': k.schluessel,
        'richtung': k.richtung?.name ?? '',
      };
      final alt = await txn.query('lernzaehler',
          where:
              'klasse = ? AND dokument = ? AND schluessel = ? AND richtung = ?',
          whereArgs: [
            wo['klasse'],
            wo['dokument'],
            wo['schluessel'],
            wo['richtung']
          ]);
      if (alt.isEmpty) {
        await txn.insert('lernzaehler', {
          ...wo,
          'anzahl': 1,
          'falsch': richtig ? 0 : 1,
          'erster': tag,
          'letzter': tag,
        });
      } else {
        await txn.update(
            'lernzaehler',
            {
              'anzahl': (alt.first['anzahl'] as int) + 1,
              'falsch': (alt.first['falsch'] as int) + (richtig ? 0 : 1),
              'letzter': tag,
            },
            where:
                'klasse = ? AND dokument = ? AND schluessel = ? AND richtung = ?',
            whereArgs: [
              wo['klasse'],
              wo['dokument'],
              wo['schluessel'],
              wo['richtung']
            ]);
      }
      await _tagAnlegen(txn, tag);
      await txn.rawUpdate(
          'UPDATE uebungstag SET antworten = antworten + 1 WHERE tag = ?',
          [tag]);
    });
  }

  static Future<void> _tagAnlegen(DatabaseExecutor d, String tag) =>
      d.insert('uebungstag', {'tag': tag, 'sekunden': 0, 'antworten': 0},
          conflictAlgorithm: ConflictAlgorithm.ignore);

  /// Time with an exercise open, added to the sum of the day.
  static Future<void> zeitAddieren(String tag, int sekunden) async {
    final d = await db;
    await _tagAnlegen(d, tag);
    await d.rawUpdate(
        'UPDATE uebungstag SET sekunden = sekunden + ? WHERE tag = ?',
        [sekunden, tag]);
  }

  static Future<List<TagesZeit>> uebungstage() async => [
        for (final z in await (await db).query('uebungstag', orderBy: 'tag'))
          TagesZeit(
              z['tag'] as String, z['sekunden'] as int, z['antworten'] as int)
      ];

  /// "Statistik löschen": counts, times, use, sessions, videos and the days
  /// cards became "sicher" are gone; learning progress, stamps, stars and
  /// the puzzle stay.
  static Future<void> statistikLoeschen() async {
    await (await db).transaction((txn) async {
      for (final t in [
        'lernzaehler',
        'uebungstag',
        'nutzung',
        'nutzung_woche',
        'sitzung_tag',
        'video_tag',
        'sicher_erreicht',
      ]) {
        await txn.delete(t);
      }
    });
  }

  // -------------------------------------------------- use (for parents)

  /// Time of one kind of use, split into (day, time of day, seconds);
  /// learning also into the minutes of the day ([zeitAddieren]).
  static Future<void> nutzungAddieren(
      String art, List<(String, String, int)> teile,
      {bool lernen = false}) async {
    if (teile.isEmpty) return;
    await (await db).transaction((txn) async {
      for (final (tag, fenster, sekunden) in teile) {
        await txn.insert('nutzung',
            {'tag': tag, 'art': art, 'fenster': fenster, 'sekunden': 0},
            conflictAlgorithm: ConflictAlgorithm.ignore);
        await txn.rawUpdate(
            'UPDATE nutzung SET sekunden = sekunden + ? '
            'WHERE tag = ? AND art = ? AND fenster = ?',
            [sekunden, tag, art, fenster]);
        if (lernen) {
          await _tagAnlegen(txn, tag);
          await txn.rawUpdate(
              'UPDATE uebungstag SET sekunden = sekunden + ? WHERE tag = ?',
              [sekunden, tag]);
        }
      }
    });
  }

  static Future<List<NutzungsZeile>> nutzung() async => [
        for (final z in await (await db).query('nutzung', orderBy: 'tag'))
          NutzungsZeile(z['tag'] as String, z['art'] as String,
              z['fenster'] as String, z['sekunden'] as int)
      ];

  /// Minutes per week and kind, from details older than the keeping time.
  static Future<Map<(String, String), int>> nutzungWochen() async => {
        for (final z
            in await (await db).query('nutzung_woche', orderBy: 'woche'))
          (z['woche'] as String, z['art'] as String): z['sekunden'] as int
      };

  /// Details of days before [vorTag] go into weeks; sessions and videos of
  /// those days are dropped.
  static Future<void> nutzungVerdichten(String vorTag) async {
    await (await db).transaction((txn) async {
      final alt =
          await txn.query('nutzung', where: 'tag < ?', whereArgs: [vorTag]);
      for (final z in alt) {
        final woche = Nutzung.woche(DateTime.parse(z['tag'] as String));
        await txn.insert(
            'nutzung_woche', {'woche': woche, 'art': z['art'], 'sekunden': 0},
            conflictAlgorithm: ConflictAlgorithm.ignore);
        await txn.rawUpdate(
            'UPDATE nutzung_woche SET sekunden = sekunden + ? '
            'WHERE woche = ? AND art = ?',
            [z['sekunden'], woche, z['art']]);
      }
      for (final t in ['nutzung', 'sitzung_tag', 'video_tag']) {
        await txn.delete(t, where: 'tag < ?', whereArgs: [vorTag]);
      }
    });
  }

  static Future<void> sitzungNeu(String tag) async {
    final d = await db;
    await d.insert(
        'sitzung_tag', {'tag': tag, 'anzahl': 0, 'sekunden': 0, 'laengste': 0},
        conflictAlgorithm: ConflictAlgorithm.ignore);
    await d.rawUpdate(
        'UPDATE sitzung_tag SET anzahl = anzahl + 1 WHERE tag = ?', [tag]);
  }

  /// [sekunden] more in the session of [tag], which is [laenge] long now.
  static Future<void> sitzungZeit(String tag, int sekunden, int laenge) async {
    await (await db).rawUpdate(
        'UPDATE sitzung_tag SET sekunden = sekunden + ?, '
        'laengste = MAX(laengste, ?) WHERE tag = ?',
        [sekunden, laenge, tag]);
  }

  static Future<List<SitzungsTag>> sitzungen() async => [
        for (final z in await (await db).query('sitzung_tag', orderBy: 'tag'))
          SitzungsTag(z['tag'] as String, z['anzahl'] as int,
              z['sekunden'] as int, z['laengste'] as int)
      ];

  static Future<void> _videoTagAnlegen(DatabaseExecutor d, String tag) =>
      d.insert('video_tag',
          {'tag': tag, 'geoeffnet': 0, 'angesehen': 0, 'sekunden': 0},
          conflictAlgorithm: ConflictAlgorithm.ignore);

  static Future<void> videoGeoeffnet(String tag) async {
    final d = await db;
    await _videoTagAnlegen(d, tag);
    await d.rawUpdate(
        'UPDATE video_tag SET geoeffnet = geoeffnet + 1 WHERE tag = ?', [tag]);
  }

  static Future<void> videoEnde(String tag,
      {required int sekunden, required bool angesehen}) async {
    final d = await db;
    await _videoTagAnlegen(d, tag);
    await d.rawUpdate(
        'UPDATE video_tag SET sekunden = sekunden + ?, '
        'angesehen = angesehen + ? WHERE tag = ?',
        [sekunden, angesehen ? 1 : 0, tag]);
  }

  static Future<List<VideoTag>> videoTage() async => [
        for (final z in await (await db).query('video_tag', orderBy: 'tag'))
          VideoTag(z['tag'] as String, z['geoeffnet'] as int,
              z['angesehen'] as int, z['sekunden'] as int)
      ];

  /// The day a card first became "sicher" (kept the first time only).
  static Future<void> sicherErreicht(Karte k, String tag) async {
    await (await db).insert(
        'sicher_erreicht',
        {
          'klasse': k.klasse,
          'dokument': k.dokument,
          'schluessel': k.schluessel,
          'richtung': k.richtung?.name ?? '',
          'tag': tag,
        },
        conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  /// Cards that first became "sicher" on [tag] or later.
  static Future<int> sicherSeit(String tag) async =>
      Sqflite.firstIntValue(await (await db).rawQuery(
          'SELECT COUNT(*) FROM sicher_erreicht WHERE tag >= ?', [tag])) ??
      0;

  // ------------------------------------------------------------- stamps

  static Future<List<Stempel>> stempel() async {
    final zeilen = await (await db).query('stempel', orderBy: 'folge');
    return [
      for (final z in zeilen)
        Stempel(
          z['schluessel'] as String,
          z['kapitel'] as String,
          z['stadt'] as String,
          z['flagge'] as String,
          DateTime.parse(z['datum'] as String),
        ),
    ];
  }

  static Future<void> stempelHinzu(Stempel s) async {
    final d = await db;
    final folge = Sqflite.firstIntValue(
            await d.rawQuery('SELECT MAX(folge) FROM stempel')) ??
        0;
    await d.insert(
      'stempel',
      {
        'schluessel': s.schluessel,
        'kapitel': s.kapitel,
        'stadt': s.stadt,
        'flagge': s.flagge,
        'datum': s.datum.toIso8601String(),
        'folge': folge + 1,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  static Future<Set<String>> sterne() async => {
        for (final z in await (await db).query('stern'))
          z['schluessel'] as String
      };

  static Future<void> sternHinzu(String schluessel) async {
    await (await db).insert(
      'stern',
      {'schluessel': schluessel, 'datum': DateTime.now().toIso8601String()},
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  static Future<List<Belohnung>> belohnungen() async {
    final zeilen = await (await db).query('belohnung', orderBy: 'nr');
    return [
      for (final z in zeilen)
        Belohnung.regel(
            z['art'] as String, z['wert'] as int, z['text'] as String,
            wochen: z['wochen'] as int,
            seit: z['seit'] as String?,
            eingeloest: z['eingeloest'] == 1),
    ];
  }

  static Future<void> belohnungenSetzen(List<Belohnung> liste) async {
    await (await db).transaction((txn) async {
      await txn.delete('belohnung');
      for (final b in liste) {
        await txn.insert('belohnung', {
          'stempel': b.stempel,
          'text': b.text,
          'eingeloest': b.eingeloest ? 1 : 0,
          'art': b.art,
          'wert': b.wert,
          'wochen': b.wochen,
          'seit': b.seit,
        });
      }
    });
  }

  // ---------------------------------------------------- interrupted rounds

  static Future<String?> rundeLesen(String kapitel) async {
    final zeilen = await (await db)
        .query('runde', where: 'kapitel = ?', whereArgs: [kapitel]);
    return zeilen.isEmpty ? null : zeilen.first['stand'] as String;
  }

  /// Saves the state of a round; null forgets it.
  static Future<void> rundeSetzen(String kapitel, String? stand) async {
    final d = await db;
    if (stand == null) {
      await d.delete('runde', where: 'kapitel = ?', whereArgs: [kapitel]);
    } else {
      await d.insert('runde', {'kapitel': kapitel, 'stand': stand},
          conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }

  // ---------------------------------------------------------- favourites

  static Future<Set<String>> favoriten() async => {
        for (final z in await (await db).query('favorit'))
          z['schluessel'] as String
      };

  static Future<void> favoritSetzen(String schluessel, bool an) async {
    final d = await db;
    if (an) {
      await d.insert('favorit', {'schluessel': schluessel},
          conflictAlgorithm: ConflictAlgorithm.ignore);
    } else {
      await d
          .delete('favorit', where: 'schluessel = ?', whereArgs: [schluessel]);
    }
  }
}
