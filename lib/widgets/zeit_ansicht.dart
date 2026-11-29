import 'package:flutter/material.dart';
import 'package:heftpilot/utilities/nutzung.dart';
import 'package:heftpilot/utilities/nutzung_auswertung.dart';

/// Colours of the kinds: learning in colours, playing grey.
const artFarben = {
  Nutzung.karteikarten: Color(0xFF2563EB),
  Nutzung.schreiben: Color(0xFFF97316),
  Nutzung.pruefen: Color(0xFF16A34A),
  Nutzung.rechnen: Color(0xFF9333EA),
  Nutzung.video: Color(0xFFDC2626),
  ohneAufteilung: Color(0xFF64748B),
  Nutzung.spiel: Color(0xFFB0B7C3),
};

const _wochentage = ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So'];
const _wochentageLang = [
  'Montag',
  'Dienstag',
  'Mittwoch',
  'Donnerstag',
  'Freitag',
  'Samstag',
  'Sonntag'
];

String _min(int sekunden) => '${minuten(sekunden)} min';

String _datum(DateTime d) => '${d.day}.${d.month}.';

String wocheName(WocheNutzung w, DateTime heute) {
  final diese = DateTime(heute.year, heute.month, heute.day - (heute.weekday - 1));
  if (w.montag == diese) return 'Diese Woche';
  if (w.montag == DateTime(diese.year, diese.month, diese.day - 7)) {
    return 'Letzte Woche';
  }
  final sonntag = DateTime(w.montag.year, w.montag.month, w.montag.day + 6);
  return '${_datum(w.montag)}–${_datum(sonntag)}';
}

String tagName(TagNutzung t) {
  final d = DateTime.parse(t.tag);
  return '${_wochentageLang[d.weekday - 1]}, ${_datum(d)}';
}

Future<void> wocheOeffnen(BuildContext context, WocheNutzung w, DateTime heute) =>
    Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => WochenSeite(woche: w, heute: heute)));

Future<void> tagOeffnen(BuildContext context, TagNutzung t) => Navigator.of(context)
    .push(MaterialPageRoute<void>(builder: (_) => TagSeite(tag: t)));

/// Seven stacked bars, Monday to Sunday: learning by kind, playing grey on
/// top. A bar opens its day.
class TagesBalken extends StatelessWidget {
  final WocheNutzung woche;
  final double hoehe;
  const TagesBalken({super.key, required this.woche, this.hoehe = 110});

  @override
  Widget build(BuildContext context) {
    final meiste = woche.tage
        .fold<int>(60, (m, t) => t.lernen + t.spiel > m ? t.lernen + t.spiel : m);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final (i, t) in woche.tage.indexed)
          Expanded(
            child: InkWell(
              key: ValueKey('balken-${t.tag}'),
              onTap: () => tagOeffnen(context, t),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Column(
                  children: [
                    Text(t.lernen + t.spiel == 0 ? '' : '${minuten(t.lernen + t.spiel)}',
                        style: const TextStyle(fontSize: 11)),
                    SizedBox(
                      height: hoehe,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          for (final a in [Nutzung.spiel, ...lernReihe.reversed])
                            if ((t.jeArt[a] ?? 0) > 0)
                              Container(
                                height: hoehe * (t.jeArt[a]! / meiste),
                                color: artFarben[a],
                              ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(_wochentage[i], style: const TextStyle(fontSize: 12)),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// What the time of a week (or a day) went into.
class _ArtZeilen extends StatelessWidget {
  final Map<String, int> jeArt;
  const _ArtZeilen(this.jeArt);

  @override
  Widget build(BuildContext context) => Column(
        children: [
          for (final a in [...lernReihe, Nutzung.spiel])
            if ((jeArt[a] ?? 0) > 0)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    Container(width: 12, height: 12, color: artFarben[a]),
                    const SizedBox(width: 8),
                    Expanded(child: Text(artNamen[a]!)),
                    Text(_min(jeArt[a]!)),
                  ],
                ),
              ),
        ],
      );
}

class _FensterZeilen extends StatelessWidget {
  final Map<String, int> lernen;
  final Map<String, int> spiel;
  const _FensterZeilen(this.lernen, this.spiel);

  @override
  Widget build(BuildContext context) => Column(
        children: [
          for (final f in Nutzung.fenster)
            if ((lernen[f] ?? 0) + (spiel[f] ?? 0) > 0)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    Expanded(child: Text(fensterNamen[f]!)),
                    Text('Lernen ${_min(lernen[f] ?? 0)}'
                        '${(spiel[f] ?? 0) > 0 ? ' · Spiel ${_min(spiel[f]!)}' : ''}'),
                  ],
                ),
              ),
        ],
      );
}

Widget _abschnitt(BuildContext context, String titel, Widget inhalt) => Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(titel, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 4),
          inhalt,
        ],
      ),
    );

/// Sums of a week: kinds, share of learning, times of day, sessions, videos.
class WochenSumme extends StatelessWidget {
  final WocheNutzung woche;
  const WochenSumme({super.key, required this.woche});

  @override
  Widget build(BuildContext context) {
    final w = woche;
    if (w.gesamt == 0) {
      return const Text('In dieser Woche wurde die App noch nicht genutzt.');
    }
    final durchschnitt = w.sitzungen == 0 ? 0 : w.sitzungSekunden ~/ w.sitzungen;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Lernen ${_min(w.lernen)} · Spiel ${_min(w.spiel)} · App '
            'gesamt ${_min(w.gesamt)} · ${w.lernAnteil} % Lernen'),
        const SizedBox(height: 8),
        _ArtZeilen(w.jeArt),
        if (!w.nurSumme) ...[
          _abschnitt(context, 'Tageszeit',
              _FensterZeilen(w.lernenJeFenster, w.spielJeFenster)),
          if (w.sitzungen > 0)
            _abschnitt(
                context,
                'Sitzungen',
                Text('${w.sitzungen} ${w.sitzungen == 1 ? 'Sitzung' : 'Sitzungen'} · '
                    'im Schnitt ${_min(durchschnitt)} · längste '
                    '${_min(w.laengsteSitzung)}')),
          if (w.videosGeoeffnet > 0)
            _abschnitt(
                context,
                'Videos',
                Text('${w.videosGeoeffnet} geöffnet · ${w.videosAngesehen} '
                    'angesehen · ${_min(w.videoSekunden)}')),
        ],
      ],
    );
  }
}

/// A week with its days; a day opens with its details.
class WochenSeite extends StatelessWidget {
  final WocheNutzung woche;
  final DateTime heute;
  const WochenSeite({super.key, required this.woche, required this.heute});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(wocheName(woche, heute))),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TagesBalken(woche: woche),
                  const SizedBox(height: 12),
                  WochenSumme(woche: woche),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 12, 8, 4),
            child: Text('Tage', style: theme.textTheme.titleMedium),
          ),
          for (final t in woche.tage)
            Card(
              child: ListTile(
                title: Text(tagName(t)),
                subtitle: Text(t.leer
                    ? 'nicht genutzt'
                    : 'Lernen ${_min(t.lernen)} · Spiel ${_min(t.spiel)}'
                        '${t.runden > 0 ? ' · ${t.runden} ${t.runden == 1 ? 'Runde' : 'Runden'}' : ''}'),
                trailing: t.leer ? null : const Icon(Icons.chevron_right),
                onTap: t.leer ? null : () => tagOeffnen(context, t),
              ),
            ),
        ],
      ),
    );
  }
}

/// One day: kinds, times of day, sessions, videos, rounds.
class TagSeite extends StatelessWidget {
  final TagNutzung tag;
  const TagSeite({super.key, required this.tag});

  @override
  Widget build(BuildContext context) {
    final t = tag;
    final s = t.sitzungen;
    final v = t.videos;
    return Scaffold(
      appBar: AppBar(title: Text(tagName(t))),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: t.leer
                  ? const Text('An diesem Tag wurde die App nicht genutzt.')
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Lernen ${_min(t.lernen)} · Spiel ${_min(t.spiel)} · '
                            'App gesamt ${_min(t.gesamt)}'),
                        const SizedBox(height: 8),
                        _ArtZeilen(t.jeArt),
                        _abschnitt(context, 'Tageszeit',
                            _FensterZeilen(t.lernenJeFenster, t.spielJeFenster)),
                        if (s != null && s.anzahl > 0)
                          _abschnitt(
                              context,
                              'Sitzungen',
                              Text('${s.anzahl} '
                                  '${s.anzahl == 1 ? 'Sitzung' : 'Sitzungen'} · '
                                  'zusammen ${_min(s.sekunden)} · längste '
                                  '${_min(s.laengste)}')),
                        if (v != null && v.geoeffnet > 0)
                          _abschnitt(
                              context,
                              'Videos',
                              Text('${v.geoeffnet} geöffnet · ${v.angesehen} '
                                  'angesehen · ${_min(v.sekunden)}')),
                        if (t.runden > 0)
                          _abschnitt(context, 'Runden',
                              Text('${t.runden} ${t.runden == 1 ? 'Runde' : 'Runden'}')),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
