import 'package:flutter/material.dart';
import 'package:heftpilot/daten/gliederung.dart';
import 'package:heftpilot/daten/inhalt.dart';
import 'package:heftpilot/daten/listenstand.dart';
import 'package:heftpilot/widgets/deko.dart';
import 'package:heftpilot/widgets/listen_kachel.dart';

/// A list as a compact row: progress, stamp, "Neu" mark, star for pinning.
class ListenZeile extends StatelessWidget {
  final Liste liste;
  final Listenstand? stand;
  final bool favorit;
  final bool neu;
  final double einzug;
  final VoidCallback onTap;
  final VoidCallback onFavorit;

  const ListenZeile({
    super.key,
    required this.liste,
    required this.stand,
    required this.favorit,
    required this.neu,
    required this.onTap,
    required this.onFavorit,
    this.einzug = 0,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final farbe = fachFarbe(liste.titel);
    final s = stand;
    final abzeichen = listenAbzeichen(s);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.fromLTRB(16 + einzug, 4, 4, 4),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(TextSpan(children: [
                    TextSpan(
                        text: liste.anzeigeTitel,
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    if (neu)
                      WidgetSpan(
                        alignment: PlaceholderAlignment.middle,
                        child: Container(
                          margin: const EdgeInsets.only(left: 8),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 1),
                          decoration: BoxDecoration(
                              color: fliegerOrange,
                              borderRadius: BorderRadius.circular(8)),
                          child: const Text('Neu',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold)),
                        ),
                      ),
                  ])),
                  if (abzeichen != null)
                    Text(abzeichen,
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: farbe)),
                  if (s != null && !s.geschafft)
                    Padding(
                      padding: const EdgeInsets.only(top: 4, right: 12),
                      child: LinearProgressIndicator(
                        value: s.wegZumStempel,
                        minHeight: 4,
                        borderRadius: BorderRadius.circular(2),
                        color: farbe,
                        backgroundColor: farbe.withValues(alpha: 0.15),
                      ),
                    ),
                ],
              ),
            ),
            IconButton(
              tooltip: favorit ? 'Nicht mehr oben' : 'Oben anheften',
              onPressed: onFavorit,
              icon: Icon(favorit ? Icons.star : Icons.star_border,
                  color: favorit ? Colors.amber[700] : theme.hintColor),
            ),
          ],
        ),
      ),
    );
  }
}

/// The outline of all lists: subject → exercise book → topic → lists, each
/// level foldable. A level with only one entry is left out.
class GliederungAnsicht extends StatelessWidget {
  final List<FachKnoten> faecher;
  final Set<String> offen;
  final Map<int, Listenstand> staende;
  final Set<String> favoriten;
  final Set<String> neu;
  final void Function(String id) onUmschalten;
  final void Function(Liste) onOeffnen;
  final void Function(Liste) onFavorit;
  final void Function(FachKnoten, HeftKnoten) onHeftAusblenden;
  final VoidCallback onAusgeblendetZeigen;

  /// The row of "Kopfrechnen": it stands in the maths subject (or in a
  /// maths subject of its own when there is none). Null when the arithmetic
  /// is pinned as a favourite and stands up there instead.
  final Widget? rechnenZeile;

  /// Wide screen: the subjects as tabs, only the chosen one shown, its
  /// books and topics all open (no long scrolling through many subjects).
  final bool reiter;

  /// Id of the chosen subject tab (the first one when null or unknown).
  final String? gewaehlt;
  final void Function(String id)? onWaehlen;

  const GliederungAnsicht({
    super.key,
    required this.faecher,
    required this.offen,
    required this.staende,
    required this.favoriten,
    required this.neu,
    required this.onUmschalten,
    required this.onOeffnen,
    required this.onFavorit,
    required this.onHeftAusblenden,
    required this.onAusgeblendetZeigen,
    this.rechnenZeile,
    this.reiter = false,
    this.gewaehlt,
    this.onWaehlen,
  });

  /// Id of the subject row made for the arithmetic when no maths subject
  /// exists.
  static const rechnenFachId = 'f:__mathe';

  /// "Mathe", "Mathematik" …
  static bool istMathe(FachKnoten f) => f.titel.toLowerCase().startsWith('mathe');

  Widget _kopfZeile(String id, String text,
      {required double einzug,
      required int anzahl,
      String? symbol,
      Color? farbe,
      String? unterzeile,
      VoidCallback? onUnterzeile,
      Widget? menue,
      bool faltbar = true,
      bool fett = true}) {
    final auf = offen.contains(id);
    return Material(
      color: farbe?.withValues(alpha: 0.10),
      child: InkWell(
        onTap: faltbar ? () => onUmschalten(id) : null,
        child: Container(
          decoration: farbe == null
              ? null
              : BoxDecoration(
                  border: Border(left: BorderSide(color: farbe, width: 5))),
          padding: EdgeInsets.fromLTRB(12 + einzug, 8, 4, 8),
          child: Row(
            children: [
              if (symbol != null) ...[
                Text(symbol, style: const TextStyle(fontSize: 24)),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(text,
                        style: TextStyle(
                            fontSize: fett ? 17 : 15,
                            fontWeight:
                                fett ? FontWeight.bold : FontWeight.w600)),
                    if (unterzeile != null)
                      GestureDetector(
                        onTap: onUnterzeile,
                        child: Text(unterzeile,
                            style: const TextStyle(
                                fontSize: 12,
                                decoration: TextDecoration.underline)),
                      ),
                  ],
                ),
              ),
              Text('$anzahl', style: const TextStyle(fontSize: 12)),
              if (menue != null) menue,
              if (faltbar) Icon(auf ? Icons.expand_less : Icons.expand_more),
              const SizedBox(width: 4),
            ],
          ),
        ),
      ),
    );
  }

  Widget _liste(Liste l, double einzug) => ListenZeile(
        key: ValueKey('liste-${l.nr}'),
        liste: l,
        stand: staende[l.nr],
        favorit: favoriten.contains(l.schluessel),
        neu: neu.contains(l.schluessel),
        einzug: einzug,
        onTap: () => onOeffnen(l),
        onFavorit: () => onFavorit(l),
      );

  /// [alle]: everything open and not foldable (tab mode).
  bool _auf(String id, bool alle) => alle || offen.contains(id);

  List<Widget> _themen(FachKnoten f, HeftKnoten h, double einzug,
      {bool alle = false}) {
    if (h.themenEbeneWeg) {
      return [for (final l in h.alleListen) _liste(l, einzug)];
    }
    final zeilen = <Widget>[];
    for (final t in h.themen) {
      final id = themaId(f, h, t);
      zeilen.add(_kopfZeile(id, t.name,
          einzug: einzug,
          anzahl: t.listen.length,
          fett: false,
          faltbar: !alle));
      if (_auf(id, alle)) {
        zeilen.addAll([for (final l in t.listen) _liste(l, einzug + 12)]);
      }
    }
    return zeilen;
  }

  List<Widget> _fach(FachKnoten f,
      {bool mitRechnen = false, bool alle = false}) {
    final id = fachId(f);
    final zeilen = <Widget>[
      if (!alle)
        _kopfZeile(id, f.titel,
          einzug: 0,
          anzahl: f.alleListen.length + (mitRechnen ? 1 : 0),
          symbol: fachSymbol(f.titel),
          farbe: fachFarbe(f.titel),
          unterzeile: f.ausgeblendet == 0
              ? null
              : (f.ausgeblendet == 1
                  ? '1 Heft ausgeblendet'
                  : '${f.ausgeblendet} Hefte ausgeblendet'),
          onUnterzeile: onAusgeblendetZeigen),
    ];
    if (!_auf(id, alle)) return zeilen;
    if (mitRechnen) zeilen.add(rechnenZeile!);
    if (f.heftEbeneWeg) {
      for (final h in f.hefte) {
        zeilen.addAll(_themen(f, h, alle ? 0 : 12, alle: alle));
      }
      return zeilen;
    }
    for (final h in f.hefte) {
      final hid = heftId(f, h);
      zeilen.add(_kopfZeile(hid, h.name,
          einzug: alle ? 0 : 12,
          anzahl: h.alleListen.length,
          fett: false,
          faltbar: !alle,
          menue: h.heft == null
              ? null
              : PopupMenuButton<String>(
                  tooltip: 'Heft',
                  icon: const Icon(Icons.more_vert, size: 20),
                  onSelected: (_) => onHeftAusblenden(f, h),
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'aus', child: Text('Heft ausblenden')),
                  ],
                )));
      if (_auf(hid, alle)) {
        zeilen.addAll(_themen(f, h, alle ? 12 : 24, alle: alle));
      }
    }
    return zeilen;
  }

  /// A maths subject made only for the arithmetic.
  List<Widget> _nurRechnen() => [
        _kopfZeile(rechnenFachId, 'Mathematik',
            einzug: 0,
            anzahl: 1,
            symbol: fachSymbol('Mathematik'),
            farbe: fachFarbe('Mathematik')),
        if (offen.contains(rechnenFachId)) rechnenZeile!,
      ];

  /// Tab mode: a row of subjects, below it the chosen one.
  Widget _reiter(FachKnoten? mathe) {
    final tabs = <(String, String, String, FachKnoten?)>[
      for (final f in faecher) (fachId(f), f.titel, fachSymbol(f.titel), f),
      if (rechnenZeile != null && mathe == null)
        (rechnenFachId, 'Mathematik', fachSymbol('Mathematik'), null),
    ];
    if (tabs.isEmpty) return const SizedBox.shrink();
    final gew = tabs.where((t) => t.$1 == gewaehlt).firstOrNull ?? tabs.first;
    final fach = gew.$4;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
          child: Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final t in tabs)
                ChoiceChip(
                  key: ValueKey('reiter-${t.$1}'),
                  label: Text('${t.$3} ${t.$2}'),
                  selected: t.$1 == gew.$1,
                  onSelected: (_) => onWaehlen?.call(t.$1),
                ),
            ],
          ),
        ),
        if (fach == null)
          rechnenZeile!
        else ...[
          if (fach.ausgeblendet > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: GestureDetector(
                onTap: onAusgeblendetZeigen,
                child: Text(
                    fach.ausgeblendet == 1
                        ? '1 Heft ausgeblendet'
                        : '${fach.ausgeblendet} Hefte ausgeblendet',
                    style: const TextStyle(
                        fontSize: 12, decoration: TextDecoration.underline)),
              ),
            ),
          ..._fach(fach,
              mitRechnen: rechnenZeile != null && identical(fach, mathe),
              alle: true),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    // the arithmetic goes into the first maths subject
    final mathe = faecher.where(istMathe).firstOrNull;
    if (reiter) return _reiter(mathe);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final f in faecher)
          ..._fach(f, mitRechnen: rechnenZeile != null && identical(f, mathe)),
        if (rechnenZeile != null && mathe == null) ..._nurRechnen(),
      ],
    );
  }
}
