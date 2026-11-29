// What the statistics keep per card and per day. Only counts, dates and
// times of day in four parts (no clock times), only on the device.

/// How often a card was answered, how often wrong, first and last day (ISO
/// date). Kept under the same key as the learning progress
/// ([Karte.lernSchluessel]), so it survives loading a package again.
class KartenZaehler {
  final int anzahl;
  final int falsch;
  final String? erster;
  final String? letzter;
  const KartenZaehler(this.anzahl, this.falsch, this.erster, this.letzter);

  static const keiner = KartenZaehler(0, 0, null, null);

  int get richtig => anzahl - falsch;
}

/// What was practised on one day: seconds of learning (exercises, arithmetic,
/// videos; at most 15 minutes after the last input) and answers given.
class TagesZeit {
  final String tag;
  final int sekunden;
  final int antworten;
  const TagesZeit(this.tag, this.sekunden, this.antworten);

  /// Rounded up to full minutes for the display, so a short round does not
  /// show 0.
  int get minuten => (sekunden + 59) ~/ 60;
}

/// Seconds of one kind of use ([Nutzung] arts) on a day and time of day.
class NutzungsZeile {
  final String tag;
  final String art;
  final String fenster;
  final int sekunden;
  const NutzungsZeile(this.tag, this.art, this.fenster, this.sekunden);
}

/// Sessions of a day: how many, seconds together, the longest.
class SitzungsTag {
  final String tag;
  final int anzahl;
  final int sekunden;
  final int laengste;
  const SitzungsTag(this.tag, this.anzahl, this.sekunden, this.laengste);
}

/// Videos of a day: opened, watched, seconds.
class VideoTag {
  final String tag;
  final int geoeffnet;
  final int angesehen;
  final int sekunden;
  const VideoTag(this.tag, this.geoeffnet, this.angesehen, this.sekunden);
}
