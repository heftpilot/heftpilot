import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/utilities/staedte.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Travel stamps and parent-defined rewards.
///
/// A chapter (a subject list, a vocabulary page, an arithmetic area) counts
/// as done at [schwelle]; it then earns one stamp from a new destination,
/// once per chapter. Stamps hang on a stable key of the chapter, its name is
/// only shown. Stamps, stars and rewards live in the local database, the
/// parents' PIN in the settings – only as a salted hash, see [ElternPin].

class Ziel {
  final String stadt;
  final String flagge;
  const Ziel(this.stadt, this.flagge);
}

/// Destinations in the order they are reached: the cities of [staedte].
final List<Ziel> ziele = [for (final s in staedte) Ziel(s.name, s.flagge)];

/// What one stamp is for: a stable [schluessel] and the [name] shown.
class Kapitel {
  final String schluessel;
  final String name;
  const Kapitel(this.schluessel, this.name);
}

class Stempel {
  /// Stable key of the chapter.
  final String schluessel;

  /// Name of the chapter when the stamp was earned (shown only).
  final String kapitel;
  final String stadt;
  final String flagge;
  final DateTime datum;

  const Stempel(
      this.schluessel, this.kapitel, this.stadt, this.flagge, this.datum);
}

/// A reward of the parents with its rule ([BelohnungsArt] in
/// belohnungen.dart): from [wert] stamps, [wert] minutes a week for
/// [wochen] weeks in a row, [wert] cards newly "sicher", or [wert] days in a
/// row with the daily goal – counted from [seit] (ISO day it was set up).
class Belohnung {
  final String art;
  final int wert;
  final int wochen;
  final String? seit;
  final String text;
  final bool eingeloest;

  /// A reward from [stempel] stamps (the kind there always was).
  const Belohnung(int stempel, this.text, {this.eingeloest = false})
      : art = 'stempel',
        wert = stempel,
        wochen = 1,
        seit = null;

  const Belohnung.regel(this.art, this.wert, this.text,
      {this.wochen = 1, this.seit, this.eingeloest = false});

  /// Stamps needed; 0 for the other kinds.
  int get stempel => art == 'stempel' ? wert : 0;

  Belohnung eingeloestSetzen(bool wert) => Belohnung.regel(art, this.wert, text,
      wochen: wochen, seit: seit, eingeloest: wert);
}

class Reise {
  static const double schwelle = 0.9;
  static const int mindestWoerter = 3;

  static List<Stempel> stempel = [];
  static List<Belohnung> belohnungen = [];

  /// Parts of subject lists done (90 % sicher): a star, no stamp.
  static Set<String> sterne = {};

  /// The PIN has 4 or 6 digits, chosen when it is set; PINs of 4 digits from
  /// earlier versions stay valid.
  static const pinLaengen = [4, 6];

  /// Whether [wert] can be a PIN: only digits, 4 or 6 of them.
  static bool pinGueltig(String wert) =>
      pinLaengen.contains(wert.length) &&
      wert.codeUnits.every((c) => c >= 0x30 && c <= 0x39);

  static Future<void> laden() async {
    stempel = await Ablage.stempel();
    belohnungen = await Ablage.belohnungen();
    sterne = await Ablage.sterne();
    await ElternPin.laden();
  }

  static bool hatStempel(String schluessel) =>
      stempel.any((s) => s.schluessel == schluessel);

  /// Next destination; after the list is used up it starts again ("2. Reise").
  static Ziel naechstesZiel() => ziele[stempel.length % ziele.length];

  /// Whether a chapter earns its stamp: enough cards, [richtig] of [gesamt]
  /// at least [schwelle], chapter new.
  static bool verdient(Kapitel? kapitel, int richtig, int gesamt) =>
      kapitel != null &&
      gesamt >= mindestWoerter &&
      richtig / gesamt >= schwelle &&
      !hatStempel(kapitel.schluessel);

  /// Awards the stamp for [kapitel] if earned; returns it, or null.
  static Future<Stempel?> vergeben(
      Kapitel? kapitel, int richtig, int gesamt) async {
    if (!verdient(kapitel, richtig, gesamt)) return null;
    final ziel = naechstesZiel();
    final s = Stempel(kapitel!.schluessel, kapitel.name, ziel.stadt,
        ziel.flagge, DateTime.now());
    stempel.add(s);
    await Ablage.stempelHinzu(s);
    return s;
  }

  static bool hatStern(String schluessel) => sterne.contains(schluessel);

  /// Star for a part; true if it is new.
  static Future<bool> sternVergeben(String schluessel) async {
    if (!sterne.add(schluessel)) return false;
    await Ablage.sternHinzu(schluessel);
    return true;
  }

  /// The next reward for stamps not yet reached, if any (the other kinds:
  /// belohnungen.dart).
  static Belohnung? naechsteBelohnung() {
    final stempelRegeln = [
      for (final b in belohnungen)
        if (b.art == 'stempel') b
    ]..sort((a, b) => a.wert.compareTo(b.wert));
    for (final b in stempelRegeln) {
      if (b.wert > stempel.length) return b;
    }
    return null;
  }

  /// The parents' order: stamp rewards by their number, the others after
  /// them in the order they were set up.
  static Future<void> belohnungenSetzen(List<Belohnung> liste) async {
    final s = [for (final b in liste) if (b.art == 'stempel') b]
      ..sort((a, b) => a.wert.compareTo(b.wert));
    belohnungen = [...s, for (final b in liste) if (b.art != 'stempel') b];
    await Ablage.belohnungenSetzen(belohnungen);
  }
}

/// Result of entering the PIN: right, wrong, or locked for [warten].
class PinVersuch {
  final bool richtig;

  /// Locked: try again after this time (also when the PIN was right, it is
  /// not checked while locked).
  final Duration? warten;
  const PinVersuch(this.richtig, [this.warten]);
}

/// The parents' PIN, kept only as a salted hash (PBKDF2 with SHA-256). After
/// [freieVersuche] wrong tries each further one waits longer ([sperren]);
/// the lock is kept in the settings, so restarting the app does not help.
/// A PIN of an earlier version (plain text) is turned into a hash at the
/// first start.
class ElternPin {
  static const _hashKey = 'elternPinHash';
  static const _laengeKey = 'elternPinLaenge';
  static const _fehlerKey = 'elternPinFehler';
  static const _sperreKey = 'elternPinGesperrtBis';
  static const _altKey = 'elternPin';
  static const _geraetKey = 'elternGeraet';

  static const freieVersuche = 5;
  static const sperren = [
    Duration(seconds: 30),
    Duration(minutes: 1),
    Duration(minutes: 2),
    Duration(minutes: 5),
    Duration(minutes: 10),
    Duration(minutes: 15),
    Duration(minutes: 30),
    Duration(minutes: 60),
  ];
  static const _runden = 20000;

  static String? _gespeichert;
  static int? laenge;

  /// This device belongs to the parents: no PIN is asked here. Only with a
  /// PIN that is set; switching it on asks for that PIN, off is free.
  static bool elternGeraet = false;

  /// Replaceable in tests.
  static DateTime Function() jetzt = DateTime.now;

  static bool get gesetzt => _gespeichert != null;

  static Future<void> laden() async {
    final prefs = await SharedPreferences.getInstance();
    final alt = prefs.getString(_altKey);
    if (alt != null) {
      // earlier versions kept the PIN in plain text
      if (alt.isNotEmpty && Reise.pinGueltig(alt)) {
        await _speichern(prefs, alt);
      }
      await prefs.remove(_altKey);
    }
    _gespeichert = prefs.getString(_hashKey);
    laenge = _gespeichert == null ? null : prefs.getInt(_laengeKey);
    elternGeraet = _gespeichert != null && prefs.getBool(_geraetKey) == true;
  }

  /// Sets the kind of device; "parents" only when a PIN is set.
  static Future<void> geraetSetzen(bool eltern) async {
    final prefs = await SharedPreferences.getInstance();
    elternGeraet = eltern && gesetzt;
    if (elternGeraet) {
      await prefs.setBool(_geraetKey, true);
    } else {
      await prefs.remove(_geraetKey);
    }
  }

  static Future<void> setzen(String pin) async {
    final prefs = await SharedPreferences.getInstance();
    await _speichern(prefs, pin);
    await prefs.remove(_fehlerKey);
    await prefs.remove(_sperreKey);
  }

  /// No PIN (any more): the next one is chosen anew.
  static Future<void> entfernen() async {
    final prefs = await SharedPreferences.getInstance();
    for (final k in [
      _hashKey,
      _laengeKey,
      _fehlerKey,
      _sperreKey,
      _altKey,
      _geraetKey
    ]) {
      await prefs.remove(k);
    }
    _gespeichert = null;
    laenge = null;
    elternGeraet = false;
  }

  static Future<void> _speichern(SharedPreferences prefs, String pin) async {
    final r = Random.secure();
    final salz = Uint8List.fromList([for (var i = 0; i < 16; i++) r.nextInt(256)]);
    final wert = '${base64Encode(salz)}:${base64Encode(_hash(pin, salz))}';
    await prefs.setString(_hashKey, wert);
    await prefs.setInt(_laengeKey, pin.length);
    _gespeichert = wert;
    laenge = pin.length;
  }

  /// PBKDF2-HMAC-SHA256, one block of 32 bytes.
  static List<int> _hash(String pin, List<int> salz) {
    final hmac = Hmac(sha256, utf8.encode(pin));
    var u = hmac.convert([...salz, 0, 0, 0, 1]).bytes;
    final t = List<int>.from(u);
    for (var i = 1; i < _runden; i++) {
      u = hmac.convert(u).bytes;
      for (var j = 0; j < t.length; j++) {
        t[j] ^= u[j];
      }
    }
    return t;
  }

  static bool _passt(String eingabe) {
    final g = _gespeichert;
    if (g == null) return false;
    final teile = g.split(':');
    if (teile.length != 2) return false;
    final soll = base64Decode(teile[1]);
    final ist = _hash(eingabe, base64Decode(teile[0]));
    // compare all bytes, not stopping at the first difference
    var unterschied = soll.length ^ ist.length;
    for (var i = 0; i < min(soll.length, ist.length); i++) {
      unterschied |= soll[i] ^ ist[i];
    }
    return unterschied == 0;
  }

  /// How long the PIN is locked still; null when it is not.
  static Future<Duration?> gesperrt() async {
    final prefs = await SharedPreferences.getInstance();
    final bis = DateTime.tryParse(prefs.getString(_sperreKey) ?? '');
    if (bis == null) return null;
    final rest = bis.difference(jetzt());
    return rest > Duration.zero ? rest : null;
  }

  /// Checks [eingabe]: right resets the wrong tries; wrong counts one, and
  /// from the [freieVersuche]th on locks for the next time of [sperren].
  static Future<PinVersuch> pruefen(String eingabe) async {
    final warten = await gesperrt();
    if (warten != null) return PinVersuch(false, warten);
    final prefs = await SharedPreferences.getInstance();
    if (_passt(eingabe)) {
      await prefs.remove(_fehlerKey);
      await prefs.remove(_sperreKey);
      return const PinVersuch(true);
    }
    final fehler = (prefs.getInt(_fehlerKey) ?? 0) + 1;
    await prefs.setInt(_fehlerKey, fehler);
    if (fehler < freieVersuche) return const PinVersuch(false);
    final sperre = sperren[min(fehler - freieVersuche, sperren.length - 1)];
    await prefs.setString(_sperreKey, jetzt().add(sperre).toIso8601String());
    return PinVersuch(false, sperre);
  }

  /// "In 30 Sekunden", "in 2 Minuten" – for the message while locked.
  static String wartezeitText(Duration d) {
    if (d.inSeconds < 60) {
      final s = max(1, d.inSeconds);
      return s == 1 ? 'in 1 Sekunde' : 'in $s Sekunden';
    }
    final m = (d.inSeconds / 60).ceil();
    return m == 1 ? 'in 1 Minute' : 'in $m Minuten';
  }
}
