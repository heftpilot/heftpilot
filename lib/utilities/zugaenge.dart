import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:heftpilot/utilities/inhalte.dart';

/// The accesses of a device: one entry per class ("Meine Klassen"), one of
/// them active. The list lives in the secure storage of the device (iOS
/// keychain, Android keystore), the passwords with it. The keys of the old
/// single access (`server_adresse`, `server_benutzer`, `server_passwort`)
/// keep being written with the active one, so a downgrade finds its access.

/// One class on this device.
class KlassenEintrag {
  final ServerZugang zugang;

  /// Name of the class as the server shows it (catalogue "anzeige"); empty
  /// until known.
  final String name;

  /// Name the parents gave the entry; only on this device.
  final String eigenerName;

  /// Name of this device in the account of the class (from the server).
  final String geraet;
  final DateTime hinzugefuegt;

  /// Since when the server refuses this access (401); null while it works.
  final DateTime? gesperrtSeit;

  /// Parked state of the class while another one is active: packages the
  /// child switched off, and the entries hidden by the parents.
  final List<String> abgewaehlt;
  final List<String> ausgeblendet;

  /// While the class is parked: the server has contents the device does not
  /// have (found by the hourly check); cleared when the class is switched to.
  final bool neu;

  const KlassenEintrag({
    required this.zugang,
    this.name = '',
    this.eigenerName = '',
    this.geraet = '',
    required this.hinzugefuegt,
    this.gesperrtSeit,
    this.abgewaehlt = const [],
    this.ausgeblendet = const [],
    this.neu = false,
  });

  /// Host and class folder: the same class on the same server is one entry,
  /// whoever the access belongs to.
  String get kennung => kennungVon(zugang);

  static String kennungVon(ServerZugang z) {
    final host = Uri.tryParse(z.adresse.trim())?.host ?? '';
    return '$host/${z.klasse}';
  }

  /// What the start page and the dialog show: the own name, else the name
  /// of the server, else the class folder.
  String get anzeige {
    if (eigenerName.trim().isNotEmpty) return eigenerName.trim();
    if (name.trim().isNotEmpty) return name.trim();
    return zugang.klasse;
  }

  KlassenEintrag kopie({
    ServerZugang? zugang,
    String? name,
    String? eigenerName,
    String? geraet,
    DateTime? gesperrtSeit,
    bool entsperren = false,
    List<String>? abgewaehlt,
    List<String>? ausgeblendet,
    bool? neu,
  }) =>
      KlassenEintrag(
        zugang: zugang ?? this.zugang,
        name: name ?? this.name,
        eigenerName: eigenerName ?? this.eigenerName,
        geraet: geraet ?? this.geraet,
        hinzugefuegt: hinzugefuegt,
        gesperrtSeit: entsperren ? null : (gesperrtSeit ?? this.gesperrtSeit),
        abgewaehlt: abgewaehlt ?? this.abgewaehlt,
        ausgeblendet: ausgeblendet ?? this.ausgeblendet,
        neu: neu ?? this.neu,
      );

  Map<String, dynamic> toJson() => {
        'adresse': zugang.adresse.trim(),
        'benutzer': zugang.benutzer.trim(),
        'passwort': zugang.passwort,
        'name': name,
        'eigenerName': eigenerName,
        'geraet': geraet,
        'hinzugefuegt': hinzugefuegt.toIso8601String(),
        if (gesperrtSeit != null) 'gesperrtSeit': gesperrtSeit!.toIso8601String(),
        'abgewaehlt': abgewaehlt,
        'ausgeblendet': ausgeblendet,
        if (neu) 'neu': true,
      };

  /// Null when the JSON is no entry (damaged storage): the entry is skipped.
  static KlassenEintrag? ausJson(Object? j) {
    if (j is! Map) return null;
    final adresse = j['adresse'];
    if (adresse is! String || adresse.isEmpty) return null;
    List<String> liste(Object? o) =>
        o is List ? [for (final e in o) '$e'] : const [];
    return KlassenEintrag(
      zugang: ServerZugang(adresse, '${j['benutzer'] ?? ''}',
          '${j['passwort'] ?? ''}'),
      name: '${j['name'] ?? ''}',
      eigenerName: '${j['eigenerName'] ?? ''}',
      geraet: '${j['geraet'] ?? ''}',
      hinzugefuegt:
          DateTime.tryParse('${j['hinzugefuegt'] ?? ''}') ?? DateTime.now(),
      gesperrtSeit: DateTime.tryParse('${j['gesperrtSeit'] ?? ''}'),
      abgewaehlt: liste(j['abgewaehlt']),
      ausgeblendet: liste(j['ausgeblendet']),
      neu: j['neu'] == true,
    );
  }
}

/// Where the list is kept: the secure storage; replaceable in tests (it
/// needs a device).
abstract class ZugaengeSpeicher {
  Future<String?> lesen(String schluessel);
  Future<void> schreiben(String schluessel, String wert);
  Future<void> loeschen(String schluessel);
}

class _SicherSpeicher implements ZugaengeSpeicher {
  static const _sicher = FlutterSecureStorage();
  @override
  Future<String?> lesen(String s) => _sicher.read(key: s);
  @override
  Future<void> schreiben(String s, String w) => _sicher.write(key: s, value: w);
  @override
  Future<void> loeschen(String s) => _sicher.delete(key: s);
}

class Zugaenge {
  /// More classes than this are refused (a family with several children, a
  /// class and a trial class, the demo).
  static const hoechstens = 8;

  static const _listeSchluessel = 'server_zugaenge';
  static const _aktivSchluessel = 'server_aktiv';
  static const _alt = ['server_adresse', 'server_benutzer', 'server_passwort'];

  /// Replaceable in tests.
  static ZugaengeSpeicher speicher = _SicherSpeicher();

  static List<KlassenEintrag>? _liste;
  static String? _aktiv;

  /// Forgets what was read (tests; after the storage was changed from
  /// outside).
  static void zuruecksetzen() {
    _liste = null;
    _aktiv = null;
  }

  /// All entries, in the order they were added. A device with only the old
  /// single access gets exactly that one entry, active; the database and
  /// the old keys stay as they are.
  static Future<List<KlassenEintrag>> laden() async {
    if (_liste != null) return List.unmodifiable(_liste!);
    final roh = await speicher.lesen(_listeSchluessel);
    var liste = <KlassenEintrag>[];
    String? aktiv;
    if (roh != null && roh.isNotEmpty) {
      try {
        final j = jsonDecode(roh);
        if (j is List) {
          liste = [
            for (final e in j)
              if (KlassenEintrag.ausJson(e) case final k?) k
          ];
        }
      } catch (_) {
        liste = [];
      }
      aktiv = await speicher.lesen(_aktivSchluessel);
    } else {
      final adresse = await speicher.lesen(_alt[0]);
      if (adresse != null && adresse.isNotEmpty) {
        final z = ServerZugang(
          adresse,
          await speicher.lesen(_alt[1]) ?? '',
          await speicher.lesen(_alt[2]) ?? '',
        );
        final e = KlassenEintrag(zugang: z, hinzugefuegt: DateTime.now());
        liste = [e];
        aktiv = e.kennung;
        await _speichern(liste, aktiv);
      }
    }
    if (liste.isNotEmpty && !liste.any((e) => e.kennung == aktiv)) {
      aktiv = liste.first.kennung;
    }
    _liste = liste;
    _aktiv = liste.isEmpty ? null : aktiv;
    return List.unmodifiable(_liste!);
  }

  /// The active entry; null without any class.
  static Future<KlassenEintrag?> aktiv() async {
    final liste = await laden();
    for (final e in liste) {
      if (e.kennung == _aktiv) return e;
    }
    return null;
  }

  static Future<KlassenEintrag?> eintrag(String kennung) async {
    for (final e in await laden()) {
      if (e.kennung == kennung) return e;
    }
    return null;
  }

  /// Adds an entry. The same class on the same server is not added twice:
  /// its access is renewed, name and parked state stay ([erneuert] tells).
  /// With [aktivSetzen] the entry becomes the active one. More than
  /// [hoechstens] entries are refused.
  static Future<({KlassenEintrag eintrag, bool erneuert})> hinzufuegen(
      ServerZugang z,
      {String name = '',
      String geraet = '',
      bool aktivSetzen = false}) async {
    final liste = [...await laden()];
    final kennung = KlassenEintrag.kennungVon(z);
    final i = liste.indexWhere((e) => e.kennung == kennung);
    final KlassenEintrag neu;
    if (i >= 0) {
      neu = liste[i].kopie(
        zugang: z,
        name: name.isEmpty ? null : name,
        geraet: geraet.isEmpty ? null : geraet,
        entsperren: true,
      );
      liste[i] = neu;
    } else {
      if (liste.length >= hoechstens) {
        throw const InhalteFehler('Mehr als $hoechstens Klassen gehen nicht. '
            'Bitte erst eine entfernen.');
      }
      neu = KlassenEintrag(
          zugang: z, name: name, geraet: geraet, hinzugefuegt: DateTime.now());
      liste.add(neu);
    }
    final aktiv = aktivSetzen || liste.length == 1 ? kennung : _aktiv;
    await _speichern(liste, aktiv);
    return (eintrag: neu, erneuert: i >= 0);
  }

  /// Changes an entry (name, parked state, blocked since …).
  static Future<void> aendern(
      String kennung, KlassenEintrag Function(KlassenEintrag) f) async {
    final liste = [...await laden()];
    final i = liste.indexWhere((e) => e.kennung == kennung);
    if (i < 0) return;
    liste[i] = f(liste[i]);
    await _speichern(liste, _aktiv);
  }

  /// Makes an entry the active one (the contents are not touched here, see
  /// the switch in [Inhalte]).
  static Future<void> aktivSetzen(String kennung) async {
    final liste = await laden();
    if (!liste.any((e) => e.kennung == kennung)) return;
    await _speichern([...liste], kennung);
  }

  /// Takes an entry out. When it was the active one, the first of the
  /// others becomes active; with no other, there is no access any more.
  static Future<void> entfernen(String kennung) async {
    final liste = [...await laden()]..removeWhere((e) => e.kennung == kennung);
    var aktiv = _aktiv;
    if (aktiv == kennung) aktiv = liste.isEmpty ? null : liste.first.kennung;
    await _speichern(liste, aktiv);
  }

  /// The access of the active entry in the old shape: set it (replaces the
  /// active entry unless it is the same class, then renews it) or, with
  /// null, take the active entry out.
  static Future<void> aktivenErsetzen(ServerZugang? z) async {
    final jetzt = await aktiv();
    if (z == null) {
      if (jetzt != null) await entfernen(jetzt.kennung);
      return;
    }
    if (jetzt != null && jetzt.kennung != KlassenEintrag.kennungVon(z)) {
      await entfernen(jetzt.kennung);
    }
    await hinzufuegen(z, aktivSetzen: true);
  }

  static Future<void> _speichern(
      List<KlassenEintrag> liste, String? aktiv) async {
    _liste = liste;
    _aktiv = liste.isEmpty ? null : aktiv;
    if (liste.isEmpty) {
      for (final k in [_listeSchluessel, _aktivSchluessel, ..._alt]) {
        await speicher.loeschen(k);
      }
      return;
    }
    await speicher.schreiben(
        _listeSchluessel, jsonEncode([for (final e in liste) e.toJson()]));
    await speicher.schreiben(_aktivSchluessel, _aktiv!);
    // the old keys keep the active one (an older app version finds it)
    final a = liste.firstWhere((e) => e.kennung == _aktiv).zugang;
    await speicher.schreiben(_alt[0], a.adresse.trim());
    await speicher.schreiben(_alt[1], a.benutzer.trim());
    await speicher.schreiben(_alt[2], a.passwort);
  }
}
