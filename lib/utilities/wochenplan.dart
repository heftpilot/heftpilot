import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/daten/gliederung.dart';
import 'package:heftpilot/daten/inhalt.dart';
import 'package:heftpilot/daten/listenstand.dart';
import 'package:heftpilot/utilities/wortkasten.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One line of the weekly plan: a list and where it came from.
class PlanEintrag {
  final Liste liste;

  /// The id of the plan of a moderator, or [Wochenplan.eigenId].
  final String planId;
  final bool geuebt;
  const PlanEintrag(this.liste, this.planId, this.geuebt);

  /// A line of the parents' own plan (otherwise of the plan of the class).
  bool get vonEltern => planId == Wochenplan.eigenId;
}

/// How far the child is in a list of the plan: cards ever practised, and
/// of those the ones that are sure.
class PlanFortschritt {
  final int gesamt;
  final int geuebt;
  final int sicher;
  const PlanFortschritt(this.gesamt, this.geuebt, this.sicher);
  bool get begonnen => geuebt > 0;
}

/// The weekly plan: lists in a fixed order that the children go through.
/// A moderator puts it on the server (a highlight with the plan mark), the
/// parents may add their own on the device. The device only remembers which
/// lists were practised (a round with 75 % right); "Los geht's" then starts
/// with the first one not practised yet.
class Wochenplan {
  static const eigenId = 'eigen';
  static const _eigenKey = 'plan_eigen';
  static const _geuebtKey = 'plan_geuebt';
  static const _gewichteKey = 'plan_gewichte';

  /// Keys of the lists of the parents' own plan, in order.
  static List<String> eigen = [];

  /// "<week>|<list key>" of the lists practised. The week is "w<Monday>"
  /// for the plans of the moderators (it comes from the end date of the plan,
  /// so a plan deleted and created again in the same week keeps its
  /// progress) and "e<Monday>" for the parents' own plan.
  static Set<String> geuebt = {};

  /// The week of [d]: its Monday as text, for the key of [geuebt].
  static String woche(DateTime d) {
    final tag = DateTime(d.year, d.month, d.day);
    return _tagText(tag.subtract(Duration(days: tag.weekday - 1)));
  }

  static String _tagText(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// The week a plan runs in: from its end date.
  static String wocheDes(Hervorhebung h, DateTime jetzt) =>
      'w${woche(DateTime.tryParse(h.bis) ?? jetzt)}';

  static String wocheEigen(DateTime jetzt) => 'e${woche(jetzt)}';

  /// Per plan: lessons per week by subject (package), from the server.
  static Map<String, Map<String, int>> gewichte = {};

  static Future<void> laden() async {
    final prefs = await SharedPreferences.getInstance();
    eigen = prefs.getStringList(_eigenKey) ?? [];
    geuebt = (prefs.getStringList(_geuebtKey) ?? const []).toSet();
    await _umrechnen(prefs);
    try {
      final j = jsonDecode(prefs.getString(_gewichteKey) ?? '{}') as Map;
      gewichte = {
        for (final e in j.entries)
          '${e.key}': {
            for (final f in (e.value as Map).entries)
              '${f.key}': (f.value as num).toInt()
          }
      };
    } on Object {
      gewichte = {};
    }
  }

  /// Entries of the older format "<planId>|<key>" become "<week>|<key>" as long
  /// as the plan is still known; those of unknown plans lapse.
  static Future<void> _umrechnen(SharedPreferences prefs) async {
    bool alt(String e) {
      final k = e.split('|').first;
      return !RegExp(r'^[we]\d{4}-\d{2}-\d{2}$').hasMatch(k);
    }

    if (!geuebt.any(alt)) return;
    final jetzt = DateTime.now();
    var plaene = <String, Hervorhebung>{};
    try {
      plaene = {
        for (final h in await Ablage.hervorhebungen())
          if (h.plan) h.id: h
      };
    } on Object {
      // not readable now: the old entries lapse
    }
    final neu = <String>{};
    for (final e in geuebt) {
      if (!alt(e)) {
        neu.add(e);
        continue;
      }
      final i = e.indexOf('|');
      if (i < 0) continue;
      final id = e.substring(0, i);
      final liste = e.substring(i + 1);
      if (id == eigenId) {
        neu.add('${wocheEigen(jetzt)}|$liste');
      } else if (plaene[id] != null) {
        neu.add('${wocheDes(plaene[id]!, jetzt)}|$liste');
      }
    }
    geuebt = neu;
    await prefs.setStringList(_geuebtKey, geuebt.toList());
  }

  /// Kept from the catalogue: the weights of the plans (kept apart from the
  /// highlights, whose table stays as it was).
  static Future<void> gewichteMerken(List<Hervorhebung> liste) async {
    gewichte = {
      for (final h in liste)
        if (h.plan && h.gewichte.isNotEmpty) h.id: h.gewichte
    };
    await (await SharedPreferences.getInstance())
        .setString(_gewichteKey, jsonEncode(gewichte));
  }

  /// How much of a list is still to do: cards not sure yet or due again,
  /// 0 (all sure) to 1; 0 for a list without cards.
  static PlanFortschritt fortschritt(Listenstand s) => PlanFortschritt(
      s.karten.length,
      s.karten.where((k) => !Wortkasten.neu(k)).length,
      Wortkasten.sicherAnzahl(s.karten));

  static double bedarf(Listenstand s) {
    if (s.karten.isEmpty) return 0;
    final n = s.karten.where((k) => !Wortkasten.sicher(k) || Wortkasten.faellig(k));
    return (n.length / s.karten.length).clamp(0.0, 1.0);
  }

  /// The next list of the plan: of those not practised yet the one with the
  /// highest value. A subject counts by its lessons per week (twice when a
  /// test is near), the share it already had this week is taken off, and a
  /// list counts more the more the child still has to do in it. At a tie
  /// the order of the plan decides.
  static PlanEintrag? waehlen(List<PlanEintrag> e,
      {Map<int, double> bedarf = const {}, Set<String> testPakete = const {}}) {
    String fach(PlanEintrag x) => x.liste.paket ?? '';
    double gewicht(PlanEintrag x) {
      // a line of the parents has no weights of its own: those of the class
      int? stunden = gewichte[x.planId]?[fach(x)];
      for (final g in gewichte.values) {
        stunden ??= g[fach(x)];
      }
      final n = (stunden ?? 1).clamp(1, 1000);
      return n * (testPakete.contains(fach(x)) ? 2.0 : 1.0);
    }

    final summe = <String, double>{};
    for (final x in e) {
      summe[fach(x)] = gewicht(x);
    }
    final gesamt = summe.values.fold(0.0, (a, b) => a + b);
    final fertig = <String, int>{};
    var fertigGesamt = 0;
    for (final x in e) {
      if (x.geuebt) {
        fertig[fach(x)] = (fertig[fach(x)] ?? 0) + 1;
        fertigGesamt++;
      }
    }
    PlanEintrag? beste;
    var bestWert = -1.0;
    for (final x in e) {
      if (x.geuebt) continue;
      final soll = gesamt == 0 ? 1.0 : summe[fach(x)]! / gesamt;
      final ist = fertigGesamt == 0 ? 0.0 : (fertig[fach(x)] ?? 0) / fertigGesamt;
      final fehlt = soll - ist;
      final wert = (soll + (fehlt > 0 ? fehlt : 0)) *
          (0.5 + (bedarf[x.liste.nr] ?? 0.5));
      if (wert > bestWert) {
        beste = x;
        bestWert = wert;
      }
    }
    return beste;
  }


  /// Counts up when the plan changes (the parents' own plan), so the home
  /// page works out its line again.
  static final ValueNotifier<int> geaendert = ValueNotifier(0);

  static Future<void> eigenSetzen(List<String> schluessel) async {
    eigen = [...schluessel];
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_eigenKey, eigen);
    // a new plan starts with nothing practised
    geuebt.removeWhere((e) => e.startsWith('e'));
    await prefs.setStringList(_geuebtKey, geuebt.toList());
    geaendert.value++;
  }

  /// The plan lines in order: the own plan of the parents first, then the
  /// plans of the class (the next end date first). A list in both comes once,
  /// as a line of the parents (it counts as done when it was practised in
  /// either).
  static List<PlanEintrag> eintraege(List<Hervorhebung> aktive, List<Liste> alle,
      {DateTime? jetzt}) {
    final heute = jetzt ?? DateTime.now();
    final plaene = [for (final h in aktive) if (h.plan) h]
      ..sort((a, b) => a.bis.compareTo(b.bis));
    // the week a list of the class is counted in
    final klasse = <int, String>{};
    for (final h in plaene) {
      for (final l in h.geordnet(alle)) {
        klasse.putIfAbsent(l.nr, () => wocheDes(h, heute));
      }
    }
    final gesehen = <int>{};
    final ergebnis = <PlanEintrag>[];
    for (final k in eigen) {
      for (final l in alle) {
        if (l.schluessel != k || !gesehen.add(l.nr)) continue;
        final wk = klasse[l.nr];
        final fertig = geuebt.contains('${wocheEigen(heute)}|${l.schluessel}') ||
            (wk != null && geuebt.contains('$wk|${l.schluessel}'));
        ergebnis.add(PlanEintrag(l, eigenId, fertig));
      }
    }
    for (final h in plaene) {
      final w = wocheDes(h, heute);
      for (final l in h.geordnet(alle)) {
        if (!gesehen.add(l.nr)) continue;
        ergebnis.add(PlanEintrag(l, h.id, geuebt.contains('$w|${l.schluessel}')));
      }
    }
    return ergebnis;
  }

  /// "Wochenplan: 2 von 5 geübt", empty without a plan.
  /// [alt]: the plan of last week (days of grace).
  static String zeile(List<PlanEintrag> e, {bool alt = false}) {
    if (e.isEmpty) return '';
    final name = alt ? 'Plan der letzten Woche' : 'Wochenplan';
    return naechster(e) == null
        ? '$name geschafft ✅'
        : '$name: ${e.where((x) => x.geuebt).length} von ${e.length} geübt';
  }

  static PlanEintrag? naechster(List<PlanEintrag> e) {
    for (final x in e) {
      if (!x.geuebt) return x;
    }
    return null;
  }

  /// A round of [liste] was done well: it counts in every plan it is in.
  static Future<void> markieren(Liste liste) async {
    await laden();
    final jetzt = DateTime.now();
    var neu = false;
    for (final h in await Ablage.hervorhebungen()) {
      if (h.plan &&
          (h.aktivAm(jetzt) || h.nachfristAm(jetzt)) &&
          h.betrifft(liste)) {
        neu |= geuebt.add('${wocheDes(h, jetzt)}|${liste.schluessel}');
      }
    }
    if (eigen.contains(liste.schluessel)) {
      neu |= geuebt.add('${wocheEigen(jetzt)}|${liste.schluessel}');
    }
    if (neu) {
      await (await SharedPreferences.getInstance())
          .setStringList(_geuebtKey, geuebt.toList());
    }
  }
}
