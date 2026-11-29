import 'dart:math';

import 'package:heftpilot/utilities/staedte.dart';

/// The game after a round: city exploration. Questions about any city and
/// country in any order: which flag belongs to the city, which landmark,
/// where on the world map. The game has nothing to do with the next stamp
/// of the passport.

enum FrageArt { flagge, wahrzeichen, karte }

class Frage {
  final FrageArt art;
  final Stadt stadt;

  /// Choices for flag and landmark (the right one among them); empty for the
  /// map.
  final List<Stadt> optionen;
  const Frage(this.art, this.stadt, this.optionen);

  /// Text of a choice.
  String optionText(Stadt s) =>
      art == FrageArt.flagge ? s.flagge : s.wahrzeichen;

  bool istRichtig(Stadt gewaehlt) => art == FrageArt.flagge
      ? gewaehlt.flagge == stadt.flagge
      : gewaehlt.wahrzeichen == stadt.wahrzeichen;
}

/// Hits on the world map count within this distance (km); the finger is no
/// compass.
const kartenToleranzKm = 1500.0;

/// On the map of Europe a hit must be closer.
const europaToleranzKm = 300.0;

/// The part of the Earth a map question shows: the whole world, or Europe
/// zoomed in for the cities of Europe (the world map is far too coarse to
/// tell Munich from Hamburg).
class KartenAusschnitt {
  final double minLaenge, maxLaenge, minBreite, maxBreite;

  /// Width to height of the drawing.
  final double seitenverhaeltnis;

  /// Hits count within this distance (km).
  final double toleranzKm;
  final String name;
  const KartenAusschnitt(this.name, this.minLaenge, this.maxLaenge,
      this.minBreite, this.maxBreite, this.seitenverhaeltnis, this.toleranzKm);

  static const welt =
      KartenAusschnitt('Welt', -180, 180, -90, 90, 2, kartenToleranzKm);

  /// Iceland to the Caucasus, Portugal to the North Cape; the aspect ratio
  /// keeps the shapes (at 53° N a degree of longitude is 0.6 as long as one
  /// of latitude).
  static const europa = KartenAusschnitt(
      'Europa', -25, 45, 34, 72, 70 * 0.6 / 38, europaToleranzKm);

  /// Position in a drawing of [breite] × [hoehe] pixels.
  (double, double) punkt(double breiteGrad, double laengeGrad, double breite,
          double hoehe) =>
      (
        (laengeGrad - minLaenge) / (maxLaenge - minLaenge) * breite,
        (maxBreite - breiteGrad) / (maxBreite - minBreite) * hoehe
      );

  /// Latitude and longitude of a tap.
  (double, double) koordinaten(
          double x, double y, double breite, double hoehe) =>
      (
        maxBreite - y / hoehe * (maxBreite - minBreite),
        minLaenge + x / breite * (maxLaenge - minLaenge)
      );
}

/// Map section for the question about [s]: Europe for cities of Europe, the
/// world for all others.
KartenAusschnitt ausschnittFuer(Stadt s) =>
    s.erdteil == Erdteil.europa ? KartenAusschnitt.europa : KartenAusschnitt.welt;

/// Great-circle distance in km.
double entfernungKm(double b1, double l1, double b2, double l2) {
  const r = 6371.0;
  double rad(double g) => g * pi / 180;
  final dB = rad(b2 - b1), dL = rad(l2 - l1);
  final a = pow(sin(dB / 2), 2) +
      cos(rad(b1)) * cos(rad(b2)) * pow(sin(dL / 2), 2);
  return 2 * r * asin(min(1.0, sqrt(a)));
}

/// Whether a tap at [breite]/[laenge] is near enough to [s] for the section
/// the question showed.
bool kartePunktRichtig(Stadt s, double breite, double laenge) =>
    entfernungKm(s.breite, s.laenge, breite, laenge) <=
    ausschnittFuer(s).toleranzKm;

/// Builds the questions of one game.
class Erkundung {
  final Random _r;
  final List<Stadt> _alle;

  /// Cities asked about in this game: none twice until all were asked.
  final Set<String> _gefragt = {};
  FrageArt? _letzteArt;

  Erkundung({Random? zufall, List<Stadt>? alle})
      : _r = zufall ?? Random(),
        _alle = alle ?? staedte;

  /// Any city that was not asked about yet in this game.
  Stadt _naechsteStadt() {
    var frei = [for (final s in _alle) if (!_gefragt.contains(s.name)) s];
    if (frei.isEmpty) {
      _gefragt.clear(); // every city was asked about: start again
      frei = [..._alle];
    }
    final s = frei[_r.nextInt(frei.length)];
    _gefragt.add(s.name);
    return s;
  }

  /// The next question: any city, any kind (flag, landmark, map), the same
  /// kind never twice in a row. Ask in order.
  Frage frage() {
    final stadt = _naechsteStadt();
    final arten = [for (final a in FrageArt.values) if (a != _letzteArt) a];
    final art = arten[_r.nextInt(arten.length)];
    _letzteArt = art;
    return Frage(art, stadt, switch (art) {
      FrageArt.flagge => _optionen(stadt, (s) => s.flagge),
      FrageArt.wahrzeichen => _optionen(stadt, (s) => s.wahrzeichen),
      FrageArt.karte => const [],
    });
  }

  /// The right city and two others that differ in the choice (never a second
  /// city with the same flag as the right one), in random order.
  List<Stadt> _optionen(Stadt richtig, String Function(Stadt) text) {
    final gesehen = {text(richtig)};
    final falsche = <Stadt>[];
    final kandidaten = [..._alle]..shuffle(_r);
    for (final s in kandidaten) {
      if (falsche.length == 2) break;
      if (s.name == richtig.name || !gesehen.add(text(s))) continue;
      falsche.add(s);
    }
    return [richtig, ...falsche]..shuffle(_r);
  }
}

/// Position on the equirectangular world map drawn into a box of [breite] ×
/// [hoehe] pixels (longitude −180…180, latitude 90…−90).
(double, double) kartePunkt(double breiteGrad, double laengeGrad, double breite,
        double hoehe) =>
    ((laengeGrad + 180) / 360 * breite, (90 - breiteGrad) / 180 * hoehe);

/// Latitude and longitude of a tap on that map.
(double, double) kartenKoordinaten(
        double x, double y, double breite, double hoehe) =>
    (90 - y / hoehe * 180, x / breite * 360 - 180);
