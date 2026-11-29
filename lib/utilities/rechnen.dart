import 'dart:math';

import 'package:heftpilot/utilities/reise.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Mental arithmetic: generated tasks, no import needed.

/// Numbers as in school: 4200, 10 000, 340 000.
String zahlText(int n) {
  final t = n.abs().toString();
  if (t.length < 5) return n.toString();
  final teile = <String>[];
  for (var i = t.length; i > 0; i -= 3) {
    teile.insert(0, t.substring(i - 3 < 0 ? 0 : i - 3, i));
  }
  return (n < 0 ? '−' : '') + teile.join(' ');
}

class Aufgabe {
  final int a;
  final String zeichen; // + − · :
  final int b;
  final int ergebnis;

  /// Word problem text; null for a plain sum.
  final String? satz;

  /// Short custom display shown large, e.g. "3 m = ? cm" or
  /// "640 + ? = 1000"; null for "a · b".
  final String? anzeige;

  /// Unit after the answer field, e.g. "Stühle" or "cm".
  final String? einheit;

  /// Remainder for division with remainder (47 : 6 = 7 R 5).
  final int? rest;

  /// Decimal places of the answer (2 for "3,50 €"); [ergebnis] is then
  /// in the smallest unit (350).
  final int komma;

  const Aufgabe(this.a, this.zeichen, this.b, this.ergebnis,
      {this.satz, this.anzeige, this.einheit, this.rest, this.komma = 0});

  /// The plain calculation, e.g. "7 · 8".
  String get rechnung => "${zahlText(a)} $zeichen ${zahlText(b)}";

  /// What is shown as the question.
  String get frage => satz ?? anzeige ?? "$rechnung =";

  /// Long word problem (small font) or short task (large font).
  bool get istText => satz != null;

  /// The answer as it should be typed, e.g. "56" or "7 R 5".
  String get loesung {
    if (komma > 0) {
      final teiler = pow(10, komma).toInt();
      return "${ergebnis ~/ teiler},"
          "${(ergebnis % teiler).toString().padLeft(komma, '0')}";
    }
    return rest == null ? zahlText(ergebnis) : "${zahlText(ergebnis)} R $rest";
  }

  /// The whole task with its answer, for "Richtig wäre" and the results.
  String get vollstaendig {
    if (anzeige != null) return anzeige!.replaceFirst('?', loesung);
    if (satz != null) {
      return "$loesung${einheit != null ? " $einheit" : ""} ($rechnung)";
    }
    return "$rechnung = $loesung";
  }

  /// Checks the typed answer; "7R5" for remainders.
  bool pruefe(String eingabe) {
    if (komma > 0) {
      // "3,5" and "3,50" are both right
      final k = RegExp(r'^(\d+)(?:,(\d{1,2}))?$').firstMatch(eingabe);
      if (k == null) return false;
      final nach = (k.group(2) ?? '').padRight(komma, '0');
      return int.parse(k.group(1)!) * pow(10, komma).toInt() +
              int.parse(nach) ==
          ergebnis;
    }
    final m = RegExp(r'^(\d+)(?:R(\d+))?$').firstMatch(eingabe);
    if (m == null) return false;
    final q = int.parse(m.group(1)!);
    final r = m.group(2) == null ? null : int.parse(m.group(2)!);
    if (rest == null) return r == null && q == ergebnis;
    return q == ergebnis && (r ?? 0) == rest;
  }

  Map<String, dynamic> toJson() => {
        'a': a,
        'z': zeichen,
        'b': b,
        'e': ergebnis,
        if (satz != null) 'satz': satz,
        if (anzeige != null) 'anzeige': anzeige,
        if (einheit != null) 'einheit': einheit,
        if (rest != null) 'rest': rest,
        if (komma != 0) 'komma': komma,
      };

  factory Aufgabe.fromJson(Map<String, dynamic> j) => Aufgabe(
        j['a'] as int,
        j['z'] as String,
        j['b'] as int,
        j['e'] as int,
        satz: j['satz'] as String?,
        anzeige: j['anzeige'] as String?,
        einheit: j['einheit'] as String?,
        rest: j['rest'] as int?,
        komma: j['komma'] as int? ?? 0,
      );

  /// Only plain calculations are remembered across rounds.
  bool get merkbar =>
      satz == null && anzeige == null && rest == null && komma == 0;

  /// Stable key, e.g. "7·8", for remembering tricky tasks.
  String get id => "$a$zeichen$b";

  /// Read aloud in German.
  String get gesprochen {
    if (satz != null) return satz!;
    const worte = {'+': 'plus', '−': 'minus', '·': 'mal', ':': 'geteilt durch'};
    if (anzeige != null) {
      return anzeige!
          .replaceAll('?', 'wie viel')
          .replaceAll('=', 'gleich')
          .replaceAll('+', 'plus');
    }
    return "$a ${worte[zeichen]} $b";
  }

  static Aufgabe? ausId(String id) {
    final m = RegExp(r'^(\d+)([+−·:])(\d+)$').firstMatch(id);
    if (m == null) return null;
    final a = int.parse(m.group(1)!), b = int.parse(m.group(3)!);
    final z = m.group(2)!;
    final e = switch (z) {
      '+' => a + b,
      '−' => a - b,
      '·' => a * b,
      _ => b == 0 ? 0 : a ~/ b,
    };
    return Aufgabe(a, z, b, e);
  }

  @override
  bool operator ==(Object other) =>
      other is Aufgabe && other.id == id && other.frage == frage;

  @override
  int get hashCode => Object.hash(id, frage);
}

enum Bereich {
  // grade 4 (Bavarian primary school) – revision
  einmaleins('Einmaleins', '7 · 8', '✖️', 4),
  geteilt('Geteilt', '56 : 7', '➗', 4),
  mitRest('Teilen mit Rest', '47 : 6 = 7 R 5', '🍰', 4),
  verdoppeln('Verdoppeln und Halbieren', 'das Doppelte von 370', '👯', 4),
  plusMinus1000('Plus und Minus bis 1000', '340 + 270', '🔢', 4),
  ergaenzen('Ergänzen', '640 + ? = 1000', '🧩', 4),
  zehner('Mal und geteilt mit Zehnerzahlen', '30 · 40, 4200 : 7', '💯', 4),
  halbschriftlich('Mal mit größeren Zahlen', '23 · 4', '✏️', 4),
  million('Plus und Minus bis 1 Million', '340 000 + 25 000', '🌍', 4),
  ueberschlag('Überschlagen', '398 + 507 ≈ 900', '🎯', 4),
  schriftlich('Schriftlich rechnen (im Heft)', '4738 + 2596, 347 · 26', '📓', 4),
  groessen('Größen umrechnen', '3 m = ? cm, 3,50 € = ? ct, ½ l', '📏', 4),
  zeitspannen('Zeitspannen', 'von 8:45 bis 10:15 Uhr', '⏰', 4),
  // grade 5
  plusMinus100('Plus und Minus bis 100 (schnell)', '47 + 38', '➕', 5),
  textaufgaben('Textaufgaben', 'Ein Bus hat 48 Plätze …', '📝', 5),
  gemischt('Gemischt', 'alles durcheinander', '🎲', 5);

  final String name;
  final String beispiel;
  final String symbol;

  /// Grade the topic belongs to (4 = revision of primary school).
  final int stufe;
  const Bereich(this.name, this.beispiel, this.symbol, this.stufe);
}

class Rechnen {
  static const rundenLaenge = 15;
  static final _zufall = Random();

  /// One task of [bereich]; [reihe] fixes one factor for the times tables.
  static Aufgabe aufgabe(Bereich bereich, {int? reihe, Random? zufall}) {
    final r = zufall ?? _zufall;
    int zahl(int von, int bis) => von + r.nextInt(bis - von + 1);

    switch (bereich) {
      case Bereich.einmaleins:
        final a = reihe ?? zahl(2, 10), b = zahl(1, 10);
        return r.nextBool() ? Aufgabe(a, '·', b, a * b) : Aufgabe(b, '·', a, a * b);
      case Bereich.geteilt:
        final a = reihe ?? zahl(2, 10), b = zahl(1, 10);
        return Aufgabe(a * b, ':', a, b);
      case Bereich.plusMinus100:
        if (r.nextBool()) {
          final a = zahl(11, 89);
          final b = zahl(5, 100 - a);
          return Aufgabe(a, '+', b, a + b);
        }
        final a = zahl(20, 100);
        final b = zahl(5, a - 1);
        return Aufgabe(a, '−', b, a - b);
      case Bereich.plusMinus1000:
        // mostly round tens, as in class (340 + 270, 820 − 450)
        if (r.nextBool()) {
          final a = zahl(10, 89) * 10;
          final b = zahl(1, (1000 - a) ~/ 10) * 10;
          return Aufgabe(a, '+', b, a + b);
        }
        final a = zahl(20, 100) * 10;
        final b = zahl(1, a ~/ 10 - 1) * 10;
        return Aufgabe(a, '−', b, a - b);
      case Bereich.zehner:
        switch (r.nextInt(4)) {
          case 0: // tens times tens: 30 · 40
            final x = zahl(2, 9) * 10, y = zahl(2, 9) * 10;
            return Aufgabe(x, '·', y, x * y);
          case 1: // 4200 : 7
            final faktor = zahl(2, 9), rund = zahl(1, 9) * (r.nextBool() ? 10 : 100);
            return Aufgabe(rund * faktor, ':', faktor, rund);
          default: // 7 · 80, 300 · 6
            final faktor = zahl(2, 9);
            final rund = zahl(1, 9) * (r.nextBool() ? 10 : 100);
            return r.nextBool()
                ? Aufgabe(rund, '·', faktor, rund * faktor)
                : Aufgabe(faktor, '·', rund, rund * faktor);
        }
      case Bereich.mitRest:
        final teiler = zahl(3, 10), q = zahl(2, 9), rest = zahl(1, teiler - 1);
        final a = teiler * q + rest;
        return Aufgabe(a, ':', teiler, q,
            rest: rest, anzeige: "$a : $teiler = ?");
      case Bereich.verdoppeln:
        if (r.nextBool()) {
          final x = r.nextBool() ? zahl(13, 49) : zahl(11, 49) * 10;
          return Aufgabe(x, '·', 2, x * 2,
              anzeige: "Das Doppelte von ${zahlText(x)} = ?");
        }
        final x = r.nextBool() ? zahl(13, 49) * 2 : zahl(11, 49) * 20;
        return Aufgabe(x, ':', 2, x ~/ 2,
            anzeige: "Die Hälfte von ${zahlText(x)} = ?");
      case Bereich.ergaenzen:
        final ziel = [100, 1000, 1000, 10000][r.nextInt(4)];
        final schritt = ziel ~/ 100;
        final a = zahl(1, 99) * schritt;
        return Aufgabe(a, '+', ziel - a, ziel - a,
            anzeige: "${zahlText(a)} + ? = ${zahlText(ziel)}");
      case Bereich.halbschriftlich:
        final f = zahl(3, 9);
        final x = r.nextInt(3) == 0 ? zahl(101, 199) : zahl(12, 99);
        return r.nextBool()
            ? Aufgabe(x, '·', f, x * f)
            : Aufgabe(f, '·', x, x * f);
      case Bereich.million:
        // round numbers up to a million, as in grade 4: 340 000 + 25 000
        final stufe = [1000, 10000, 100000][r.nextInt(3)];
        if (r.nextBool()) {
          final a = zahl(1, 899) * 1000;
          var b = zahl(1, 9) * stufe;
          if (a + b > 1000000) b = zahl(1, 9) * 1000;
          return Aufgabe(a, '+', b, a + b);
        }
        final a = zahl(20, 999) * 1000;
        var b = zahl(1, 9) * stufe;
        if (b >= a) b = zahl(1, 9) * 1000;
        return Aufgabe(a, '−', b, a - b);
      case Bereich.groessen:
        // LehrplanPLUS 3/4: km, m, cm, mm, kg, g, l, ml, h, min, s, Tag,
        // €, ct; Kommaschreibweise; ½, ¼, ¾ bei Größen (no tonnes yet)
        switch (r.nextInt(3)) {
          case 0:
            const umrechnung = [
              ('m', 'cm', 100), ('km', 'm', 1000), ('cm', 'mm', 10),
              ('kg', 'g', 1000), ('h', 'min', 60), ('min', 's', 60),
              ('€', 'ct', 100), ('l', 'ml', 1000), ('Tage', 'h', 24),
            ];
            final (gross, klein, f) = umrechnung[r.nextInt(umrechnung.length)];
            final n = zahl(2, 9);
            if (r.nextBool()) {
              return Aufgabe(n, '·', f, n * f,
                  anzeige: "$n $gross = ? $klein", einheit: klein);
            }
            return Aufgabe(n * f, ':', f, n,
                anzeige: "${zahlText(n * f)} $klein = ? $gross",
                einheit: gross);
          case 1: // with a comma: 3,50 € = 350 ct, 125 cm = 1,25 m
            final (gross, klein) = r.nextBool() ? ('€', 'ct') : ('m', 'cm');
            final wert = zahl(1, 9) * 100 + zahl(1, 19) * 5;
            final mitKomma =
                "${wert ~/ 100},${(wert % 100).toString().padLeft(2, '0')}";
            if (r.nextBool()) {
              return Aufgabe(wert, '·', 1, wert,
                  anzeige: "$mitKomma $gross = ? $klein", einheit: klein);
            }
            return Aufgabe(wert, ':', 100, wert,
                komma: 2, anzeige: "$wert $klein = ? $gross", einheit: gross);
          default: // fractions with sizes: ½ l = 500 ml, ¾ h = 45 min
            const brueche = [
              ('½', 'l', 'ml', 500), ('¼', 'l', 'ml', 250), ('¾', 'l', 'ml', 750),
              ('½', 'kg', 'g', 500), ('¼', 'kg', 'g', 250), ('¾', 'kg', 'g', 750),
              ('½', 'h', 'min', 30), ('¼', 'h', 'min', 15), ('¾', 'h', 'min', 45),
              ('½', 'm', 'cm', 50), ('¼', 'm', 'cm', 25), ('½', 'km', 'm', 500),
            ];
            final (bruch, gross, klein, wert) = brueche[r.nextInt(brueche.length)];
            return Aufgabe(wert, '·', 1, wert,
                anzeige: "$bruch $gross = ? $klein", einheit: klein);
        }
      case Bereich.zeitspannen:
        final start = zahl(7 * 12, 16 * 12) * 5; // 7:00 to 16:00, 5-min steps
        final dauer = zahl(3, 36) * 5; // 15 min to 3 h
        String uhr(int m) =>
            "${m ~/ 60}:${(m % 60).toString().padLeft(2, '0')}";
        return Aufgabe(start, '+', dauer, dauer,
            anzeige: "Von ${uhr(start)} Uhr bis ${uhr(start + dauer)} Uhr "
                "sind es ? min",
            einheit: "min");
      case Bereich.ueberschlag:
        final tausender = r.nextInt(3) == 0;
        final stelle = tausender ? 1000 : 100;
        int runde(int x) => ((x + stelle ~/ 2) ~/ stelle) * stelle;
        final a = tausender ? zahl(1100, 8900) : zahl(110, 890);
        final b = tausender ? zahl(1100, 8900) : zahl(110, 890);
        final plus = r.nextBool() || runde(a) < runde(b);
        final ergebnis = plus ? runde(a) + runde(b) : runde(a) - runde(b);
        return Aufgabe(a, plus ? '+' : '−', b, ergebnis,
            anzeige: "Überschlage (auf ${tausender ? 'Tausender' : 'Hunderter'}): "
                "${zahlText(a)} ${plus ? '+' : '−'} ${zahlText(b)} ≈ ?");
      case Bereich.schriftlich:
        switch (r.nextInt(4)) {
          case 0:
            final a = zahl(1000, 89999), b = zahl(1000, 9999);
            return Aufgabe(a, '+', b, a + b,
                anzeige: "${zahlText(a)} + ${zahlText(b)} = ?");
          case 1: // Abziehverfahren
            final a = zahl(2000, 99999), b = zahl(1000, a - 1);
            return Aufgabe(a, '−', b, a - b,
                anzeige: "${zahlText(a)} − ${zahlText(b)} = ?");
          case 2: // one- or two-digit multiplier
            final a = zahl(102, 989), b = r.nextBool() ? zahl(3, 9) : zahl(12, 49);
            return Aufgabe(a, '·', b, a * b,
                anzeige: "${zahlText(a)} · $b = ?");
          default: // divisor up to 10, also with remainder
            final t = zahl(2, 10), q = zahl(101, 999);
            final rest = r.nextInt(3) == 0 ? 0 : zahl(0, t - 1);
            final a = t * q + rest;
            return Aufgabe(a, ':', t, q,
                rest: rest == 0 ? null : rest,
                anzeige: "${zahlText(a)} : $t = ?");
        }
      case Bereich.textaufgaben:
        return _textaufgabe(r);
      case Bereich.gemischt:
        const auswahl = [
          Bereich.einmaleins,
          Bereich.geteilt,
          Bereich.plusMinus100,
          Bereich.plusMinus1000,
          Bereich.zehner,
          Bereich.halbschriftlich,
          Bereich.verdoppeln,
          Bereich.ergaenzen,
          Bereich.groessen,
          Bereich.zeitspannen,
          Bereich.ueberschlag,
        ];
        return aufgabe(auswahl[r.nextInt(auswahl.length)], zufall: r);
    }
  }

  /// Word problems from templates with random numbers. Each template
  /// computes its own answer so the text and the result always match.
  static Aufgabe _textaufgabe(Random r) {
    int zahl(int von, int bis) => von + r.nextInt(bis - von + 1);
    final vorlagen = <Aufgabe Function()>[
      () {
        final a = zahl(20, 60), b = zahl(5, 30);
        return Aufgabe(a, '+', b, a + b,
            satz: "Ein Bus hat $a Fahrgäste. An der Haltestelle steigen $b "
                "dazu. Wie viele Fahrgäste sind jetzt im Bus?",
            einheit: "Fahrgäste");
      },
      () {
        final a = zahl(30, 90), b = zahl(5, a - 5);
        return Aufgabe(a, '−', b, a - b,
            satz: "Lena hat $a Sticker. Sie verschenkt $b davon. "
                "Wie viele Sticker hat sie noch?",
            einheit: "Sticker");
      },
      () {
        final a = zahl(3, 9), b = zahl(4, 10);
        return Aufgabe(a, '·', b, a * b,
            satz: "In einer Packung sind $b Stifte. Wie viele Stifte sind "
                "in $a Packungen?",
            einheit: "Stifte");
      },
      () {
        final b = zahl(2, 6), e = zahl(3, 9);
        return Aufgabe(b * e, ':', b, e,
            satz: "${b * e} Äpfel werden gerecht an $b Kinder verteilt. "
                "Wie viele Äpfel bekommt jedes Kind?",
            einheit: "Äpfel");
      },
      () {
        final a = zahl(2, 9), preis = zahl(2, 9);
        return Aufgabe(a, '·', preis, a * preis,
            satz: "Ein Heft kostet $preis €. Tim kauft $a Hefte. "
                "Wie viel muss er bezahlen?",
            einheit: "€");
      },
      () {
        final a = zahl(4, 9) * 10, b = zahl(1, a ~/ 10 - 1) * 10;
        return Aufgabe(a, '−', b, a - b,
            satz: "Eine Wanderung ist $a km lang. $b km sind schon "
                "geschafft. Wie viele km fehlen noch?",
            einheit: "km");
      },
      () {
        final reihen = zahl(3, 8), plaetze = zahl(5, 10);
        return Aufgabe(reihen, '·', plaetze, reihen * plaetze,
            satz: "Im Klassenzimmer stehen $reihen Reihen mit je $plaetze "
                "Stühlen. Wie viele Stühle sind es?",
            einheit: "Stühle");
      },
      () {
        final gruppen = zahl(2, 5), je = zahl(4, 8);
        return Aufgabe(gruppen * je, ':', je, gruppen,
            satz: "${gruppen * je} Kinder bilden Gruppen mit je $je Kindern. "
                "Wie viele Gruppen gibt es?",
            einheit: "Gruppen");
      },
      () {
        final a = zahl(100, 400), b = zahl(50, 300);
        return Aufgabe(a, '+', b, a + b,
            satz: "Am Samstag kommen $a Besucher ins Schwimmbad, am Sonntag "
                "$b. Wie viele Besucher sind es zusammen?",
            einheit: "Besucher");
      },
    ];
    return vorlagen[r.nextInt(vorlagen.length)]();
  }

  /// A round: up to a third tricky tasks from earlier rounds, the rest new;
  /// no task twice.
  static List<Aufgabe> runde(Bereich bereich, {int? reihe, Random? zufall}) {
    final r = zufall ?? _zufall;
    final passend = schwierige
        .map(Aufgabe.ausId)
        .whereType<Aufgabe>()
        .where((a) => _gehoertZu(a, bereich, reihe))
        .toList()
      ..shuffle(r);
    final liste = <Aufgabe>{...passend.take(rundenLaenge ~/ 3)};
    var versuche = 0;
    while (liste.length < rundenLaenge && versuche++ < 500) {
      liste.add(aufgabe(bereich, reihe: reihe, zufall: r));
    }
    return liste.toList()..shuffle(r);
  }

  static bool _gehoertZu(Aufgabe a, Bereich bereich, int? reihe) {
    final klein = a.a <= 100 && a.b <= 100;
    return switch (bereich) {
      Bereich.einmaleins => a.zeichen == '·' && a.a <= 10 && a.b <= 10 &&
          (reihe == null || a.a == reihe || a.b == reihe),
      Bereich.geteilt => a.zeichen == ':' && a.b <= 10 && a.a <= 100 &&
          (reihe == null || a.b == reihe),
      Bereich.plusMinus100 => (a.zeichen == '+' || a.zeichen == '−') && klein,
      Bereich.plusMinus1000 => (a.zeichen == '+' || a.zeichen == '−') &&
          !klein && a.a <= 1000 && a.b <= 1000,
      Bereich.million => (a.zeichen == '+' || a.zeichen == '−') &&
          (a.a > 1000 || a.b > 1000),
      Bereich.halbschriftlich => a.zeichen == '·' &&
          ((a.a > 10 && a.a < 200 && a.a % 10 != 0 && a.b <= 9) ||
              (a.b > 10 && a.b < 200 && a.b % 10 != 0 && a.a <= 9)),
      // not remembered: they have their own display or a remainder
      Bereich.mitRest || Bereich.verdoppeln || Bereich.ergaenzen ||
      Bereich.groessen || Bereich.zeitspannen || Bereich.ueberschlag ||
      Bereich.schriftlich => false,
      Bereich.zehner => (a.a % 10 == 0 || a.b % 10 == 0 || a.ergebnis % 10 == 0) &&
          (a.zeichen == '·' || a.zeichen == ':') && (a.a > 10 || a.b > 10),
      Bereich.textaufgaben => false, // word problems are not remembered
      Bereich.gemischt => a.merkbar,
    };
  }

  /// Name of the chapter for the travel stamp.
  static String kapitel(Bereich bereich, int? reihe) => reihe == null
      ? "Kopfrechnen: ${bereich.name}"
      : "Kopfrechnen: ${bereich.name} – ${reihe}er-Reihe";

  /// Chapter for the travel stamp: its key stays even if the name changes.
  static Kapitel stempelKapitel(Bereich bereich, int? reihe) => Kapitel(
      'rechnen:${bereich.name}${reihe == null ? '' : ':$reihe'}',
      kapitel(bereich, reihe));

  // --- tricky tasks: wrong ones come back in later rounds ---------------

  static List<String> schwierige = [];
  static const _key = 'rechnenSchwierig';

  static Future<void> laden() async {
    final prefs = await SharedPreferences.getInstance();
    schwierige = prefs.getStringList(_key) ?? [];
  }

  /// Wrong → remembered; right twice in a row → forgotten again.
  static final Map<String, int> _richtigInFolge = {};

  static Future<void> merken(Aufgabe a, {required bool richtig}) async {
    if (!a.merkbar) return; // word problems etc. are generated anew
    if (richtig) {
      final n = (_richtigInFolge[a.id] ?? 0) + 1;
      _richtigInFolge[a.id] = n;
      if (n >= 2) schwierige.remove(a.id);
    } else {
      _richtigInFolge[a.id] = 0;
      if (!schwierige.contains(a.id)) schwierige.add(a.id);
      if (schwierige.length > 60) schwierige.removeAt(0);
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_key, schwierige);
  }
}
