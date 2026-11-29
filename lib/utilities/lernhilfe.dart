import 'package:shared_preferences/shared_preferences.dart';

/// Settings and answer checking for the "Lernhilfe" (learning aid) mode.
///
/// With the aid switched on, a single correct meaning is enough, small
/// spelling slips still count as correct and the UI uses a more readable
/// font. Switched off, answers are checked strictly.
class Lernhilfe {
  static const String _key = 'lernhilfe';
  static const int maxTippfehler = 2;

  static bool aktiv = true;

  static Future<void> laden() async {
    final prefs = await SharedPreferences.getInstance();
    aktiv = prefs.getBool(_key) ?? true;
  }

  static Future<void> setzen(bool wert) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, wert);
    // The aid implies reading aloud; switching it off keeps the user's choice.
    if (wert) {
      await prefs.setBool('autoSpeech', true);
      await prefs.setBool('auto_en', true);
      await prefs.setBool('auto_de', true);
    }
    aktiv = wert;
  }
}

/// Lowercase, trimmed, without punctuation.
String normalisieren(String text) {
  return text
      .replaceAll(RegExp(r'[’‘´`]'), "'")
      .replaceAll(RegExp(r'[?!.,;:"„“]'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .toLowerCase()
      .trim();
}

/// Without punctuation and extra spaces, but keeping upper/lower case –
/// what the child is shown as the correct spelling.
String ohneSatzzeichen(String text) => text
    .replaceAll(RegExp(r'[’‘´`]'), "'")
    .replaceAll(RegExp(r'[?!.,;:"„“]'), '')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// Accepted spellings of one stored answer, as shown (case kept).
Set<String> formen(String antwort) {
  final ergebnis = <String>{ohneSatzzeichen(antwort)};
  final ohneKlammer = antwort.replaceAll(RegExp(r'\([^)]*\)'), ' ');
  ergebnis.add(ohneSatzzeichen(ohneKlammer));
  for (final m in RegExp(r'\(([^)]*)\)').allMatches(antwort)) {
    ergebnis.add(ohneSatzzeichen(m.group(1)!));
  }
  for (final teil in ohneKlammer.split(RegExp(r'[,;/]'))) {
    ergebnis.add(ohneSatzzeichen(teil));
  }
  ergebnis.remove('');
  return ergebnis;
}

/// All accepted spellings of one stored answer.
///
/// "unheimlich, gruselig" → also "unheimlich" and "gruselig";
/// "I'm (I am)" → also "I'm" and "I am"; "da ist / da sind" → both parts.
Set<String> kandidaten(String antwort) {
  final ergebnis = <String>{normalisieren(antwort)};

  final ohneKlammer = antwort.replaceAll(RegExp(r'\([^)]*\)'), ' ');
  ergebnis.add(normalisieren(ohneKlammer));
  for (final m in RegExp(r'\(([^)]*)\)').allMatches(antwort)) {
    ergebnis.add(normalisieren(m.group(1)!));
  }

  for (final teil in ohneKlammer.split(RegExp(r'[,;/]'))) {
    ergebnis.add(normalisieren(teil));
  }
  ergebnis.remove('');
  return ergebnis;
}

int levenshtein(String a, String b) {
  if (a == b) return 0;
  if (a.isEmpty) return b.length;
  if (b.isEmpty) return a.length;
  var vorher = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final aktuell = List<int>.filled(b.length + 1, 0);
    aktuell[0] = i;
    for (var j = 1; j <= b.length; j++) {
      final kosten = a[i - 1] == b[j - 1] ? 0 : 1;
      aktuell[j] = [
        vorher[j] + 1,
        aktuell[j - 1] + 1,
        vorher[j - 1] + kosten,
      ].reduce((x, y) => x < y ? x : y);
    }
    vorher = aktuell;
  }
  return vorher[b.length];
}

/// Allowed slips for a word. Short words stay exact: one letter turns them
/// into other real words (Hund/Hand, Haus/Maus, neun/nein, Tisch/Fisch).
int erlaubteTippfehler(String wort) {
  if (wort.length <= 5) return 0;
  if (wort.length <= 8) return 1;
  return Lernhilfe.maxTippfehler;
}

class Pruefung {
  /// Index of the matched answer, or -1.
  final int index;

  /// True if the match was exact (no tolerated slips).
  final bool exakt;

  /// The spelling the input was closest to, for showing the difference.
  final String? naechste;

  const Pruefung(this.index, this.exakt, this.naechste);

  bool get richtig => index != -1;
}

/// Checks [eingabe] against all [antworten].
Pruefung pruefen(String eingabe, List<String> antworten, {bool? tolerant}) {
  final nachsicht = tolerant ?? Lernhilfe.aktiv;
  final e = normalisieren(eingabe);

  for (var i = 0; i < antworten.length; i++) {
    final zulaessig =
        nachsicht ? kandidaten(antworten[i]) : {normalisieren(antworten[i])};
    if (zulaessig.contains(e)) return Pruefung(i, true, null);
  }

  if (e.isEmpty) return const Pruefung(-1, false, null);

  int besterIndex = -1;
  String? besteForm;
  int besterAbstand = 1 << 30;
  for (var i = 0; i < antworten.length; i++) {
    for (final form in formen(antworten[i])) {
      final k = normalisieren(form);
      final d = levenshtein(e, k);
      if (d < besterAbstand) {
        besterAbstand = d;
        besterIndex = i;
        besteForm = form; // shown to the child: keep capital letters
      }
    }
  }

  if (nachsicht &&
      besteForm != null &&
      besterAbstand <= erlaubteTippfehler(normalisieren(besteForm))) {
    return Pruefung(besterIndex, false, besteForm);
  }
  return Pruefung(-1, false, besteForm);
}

/// One aligned position when comparing the input with the correct spelling.
class Zeichen {
  /// Character of the correct spelling, or null if the input had an extra one.
  final String? soll;

  /// Character the user typed here, or null if it was missing.
  final String? ist;

  const Zeichen(this.soll, this.ist);

  bool get gleich =>
      soll != null && ist != null && soll!.toLowerCase() == ist!.toLowerCase();
}

/// Aligns [eingabe] with [richtig] character by character (Levenshtein
/// backtrace), case-insensitive.
List<Zeichen> vergleichen(String eingabe, String richtig) {
  final a = eingabe.toLowerCase();
  final b = richtig.toLowerCase();
  final n = a.length, m = b.length;
  final d = List.generate(n + 1, (_) => List<int>.filled(m + 1, 0));
  for (var i = 0; i <= n; i++) {
    d[i][0] = i;
  }
  for (var j = 0; j <= m; j++) {
    d[0][j] = j;
  }
  for (var i = 1; i <= n; i++) {
    for (var j = 1; j <= m; j++) {
      final k = a[i - 1] == b[j - 1] ? 0 : 1;
      d[i][j] = [d[i - 1][j] + 1, d[i][j - 1] + 1, d[i - 1][j - 1] + k]
          .reduce((x, y) => x < y ? x : y);
    }
  }

  final ergebnis = <Zeichen>[];
  var i = n, j = m;
  while (i > 0 || j > 0) {
    if (i > 0 &&
        j > 0 &&
        d[i][j] == d[i - 1][j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1)) {
      ergebnis.add(Zeichen(richtig[j - 1], eingabe[i - 1]));
      i--;
      j--;
    } else if (j > 0 && d[i][j] == d[i][j - 1] + 1) {
      ergebnis.add(Zeichen(richtig[j - 1], null));
      j--;
    } else {
      ergebnis.add(Zeichen(null, eingabe[i - 1]));
      i--;
    }
  }
  return ergebnis.reversed.toList();
}


/// Meanings of a question text, ignoring hints in brackets:
/// "ihnen, sie" -> {ihnen, sie}; "sie (Mehrzahl)" -> {sie}.
Set<String> bedeutungen(String frage) => frage
    .replaceAll(RegExp(r'\([^)]*\)'), ' ')
    .split(RegExp(r'[,;/]'))
    .map(normalisieren)
    .where((t) => t.isNotEmpty)
    .toSet();

/// Two questions that can mean the same, e.g. "sie" (she) and "sie" (they)
/// or "ihnen, sie" (them): any answer of one is also right for the other.
bool gleicheFrage(String a, String b) =>
    bedeutungen(a).intersection(bedeutungen(b)).isNotEmpty;
