import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:heftpilot/utilities/erkundung.dart';
import 'package:heftpilot/utilities/nutzung.dart';
import 'package:heftpilot/utilities/staedte.dart';

/// Outlines of the land, equirectangular, from Natural Earth (public
/// domain): rings of longitude/latitude pairs.
class WeltKartenDaten {
  static Future<List<List<double>>>? _geladen;

  static Future<List<List<double>>> laden() => _geladen ??= () async {
        final text = await rootBundle.loadString('assets/weltkarte.json');
        return [
          for (final ring in jsonDecode(text) as List)
            [for (final w in ring as List) (w as num).toDouble()]
        ];
      }()
        // a load that failed is not remembered: the next question tries again
        ..catchError((Object _) {
          _geladen = null;
          return <List<double>>[];
        });
}

/// The world map to tap on. [richtig] and [getippt] are marked once the
/// question is answered.
class WeltKarte extends StatelessWidget {
  final List<List<double>> land;
  final void Function(double breite, double laenge)? onTipp;
  final Stadt? richtig;
  final (double, double)? getippt;

  /// The part of the Earth shown (the world, or Europe zoomed in).
  final KartenAusschnitt ausschnitt;
  const WeltKarte(
      {super.key,
      required this.land,
      this.onTipp,
      this.richtig,
      this.getippt,
      this.ausschnitt = KartenAusschnitt.welt});

  @override
  Widget build(BuildContext context) => AspectRatio(
        aspectRatio: ausschnitt.seitenverhaeltnis,
        child: LayoutBuilder(
          builder: (context, c) => GestureDetector(
            onTapDown: onTipp == null
                ? null
                : (d) {
                    final (b, l) = ausschnitt.koordinaten(d.localPosition.dx,
                        d.localPosition.dy, c.maxWidth, c.maxHeight);
                    onTipp!(b, l);
                  },
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: CustomPaint(
                painter: _KartenPainter(land, richtig, getippt, ausschnitt),
              ),
            ),
          ),
        ),
      );
}

class _KartenPainter extends CustomPainter {
  final List<List<double>> land;
  final Stadt? richtig;
  final (double, double)? getippt;
  final KartenAusschnitt ausschnitt;
  _KartenPainter(this.land, this.richtig, this.getippt, this.ausschnitt);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFFBFDBFE));
    final flaeche = Paint()..color = const Color(0xFFD9E7C7);
    final rand = Paint()
      ..color = const Color(0xFF7C9A5B)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;
    for (final ring in land) {
      final pfad = Path();
      for (var i = 0; i + 1 < ring.length; i += 2) {
        final (x, y) =
            ausschnitt.punkt(ring[i + 1], ring[i], size.width, size.height);
        i == 0 ? pfad.moveTo(x, y) : pfad.lineTo(x, y);
      }
      pfad.close();
      canvas.drawPath(pfad, flaeche);
      canvas.drawPath(pfad, rand);
    }
    void punkt((double, double) bl, Color f) {
      final (x, y) = ausschnitt.punkt(bl.$1, bl.$2, size.width, size.height);
      canvas.drawCircle(Offset(x, y), 7, Paint()..color = Colors.white);
      canvas.drawCircle(Offset(x, y), 5, Paint()..color = f);
    }

    final g = getippt;
    if (g != null) punkt(g, const Color(0xFFF97316));
    final r = richtig;
    if (r != null) punkt((r.breite, r.laenge), const Color(0xFF16A34A));
  }

  @override
  bool shouldRepaint(_KartenPainter o) =>
      o.richtig != richtig ||
      o.getippt != getippt ||
      o.land != land ||
      o.ausschnitt != ausschnitt;
}

/// Questions of one round of the game.
const fragenProRunde = 3;

/// A game has one round, and one more on request: not longer.
const maxSpielRunden = 2;

/// The game after a round: questions about any cities and countries in any
/// order. One round has [fragenProRunde] questions; then the child may play
/// one more round or stop. "Beenden" is there at any time; no countdown, no
/// pressure.
class ErkundungSeite extends StatefulWidget {
  /// For tests: the same questions every time.
  final Random? zufall;
  const ErkundungSeite({super.key, this.zufall});

  @override
  State<ErkundungSeite> createState() => _ErkundungSeiteState();
}

class _ErkundungSeiteState extends State<ErkundungSeite> {
  late final Erkundung erkundung = Erkundung(zufall: widget.zufall);
  List<List<double>>? land;
  late Frage frage;
  int nr = 0;
  int richtig = 0;

  /// 1 or 2; at the end of a round the summary shows.
  int runde = 1;
  bool rundeVorbei = false;

  // answer of the current question
  Stadt? gewaehlt;
  (double, double)? getippt;
  bool? stimmt;
  final _uhr = Nutzungsuhr(Nutzung.spiel);

  @override
  void dispose() {
    _uhr.ende();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    frage = erkundung.frage();
    WeltKartenDaten.laden().then((l) {
      if (mounted) setState(() => land = l);
    });
  }

  bool get beantwortet => stimmt != null;

  void _waehlen(Stadt s) {
    if (beantwortet) return;
    final ok = frage.istRichtig(s);
    setState(() {
      gewaehlt = s;
      stimmt = ok;
      if (ok) richtig++;
    });
  }

  void _tippen(double b, double l) {
    if (beantwortet) return;
    final ok = kartePunktRichtig(frage.stadt, b, l);
    setState(() {
      getippt = (b, l);
      stimmt = ok;
      if (ok) richtig++;
    });
  }

  void _weiter() {
    if ((nr + 1) % fragenProRunde == 0) {
      // end of a round: one more round or stop
      setState(() => rundeVorbei = true);
      return;
    }
    _naechsteFrage();
  }

  void _naechsteFrage() {
    setState(() {
      rundeVorbei = false;
      nr++;
      frage = erkundung.frage();
      gewaehlt = null;
      getippt = null;
      stimmt = null;
    });
  }

  String get _titel => switch (frage.art) {
        FrageArt.flagge => 'Welche Flagge gehört zu ${frage.stadt.name}?',
        FrageArt.wahrzeichen => 'Was kannst du in ${frage.stadt.name} sehen?',
        FrageArt.karte => 'Tippe auf die Karte: Wo liegt ${frage.stadt.name}?',
      };

  Widget _option(Stadt s) {
    final theme = Theme.of(context);
    final richtigeOption = beantwortet && frage.istRichtig(s);
    final falscheWahl = beantwortet && gewaehlt == s && !richtigeOption;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(60),
          disabledForegroundColor: theme.colorScheme.onSurface,
          backgroundColor: richtigeOption
              ? Colors.green.withValues(alpha: 0.25)
              : falscheWahl
                  ? Colors.red.withValues(alpha: 0.25)
                  : null,
        ),
        onPressed: beantwortet ? null : () => _waehlen(s),
        child: Text(frage.optionText(s),
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: frage.art == FrageArt.flagge ? 34 : 18)),
      ),
    );
  }

  Widget _rueckmeldung() {
    final ok = stimmt!;
    final ziel = frage.stadt;
    // the answer always says which country it is: right or wrong
    final aufloesung = switch (frage.art) {
      FrageArt.flagge => '${ziel.flagge} ist die Flagge von ${ziel.land} '
          '(${ziel.name}).',
      FrageArt.wahrzeichen => '${ziel.wahrzeichen} gehört zu ${ziel.name} '
          'in ${ziel.land}.',
      FrageArt.karte => '${ziel.name} liegt in ${ziel.land} (grün markiert).',
    };
    final text = ok ? 'Richtig! 😊\n$aufloesung' : 'Nicht ganz.\n$aufloesung';
    return Column(
      children: [
        Text(text,
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: ok ? Colors.green[800] : Colors.orange[800])),
        const SizedBox(height: 12),
        FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          onPressed: _weiter,
          icon: const Icon(Icons.arrow_forward),
          label: const Text('Weiter', style: TextStyle(fontSize: 17)),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (rundeVorbei) {
      final nochEine = runde < maxSpielRunden;
      return Scaffold(
        appBar: AppBar(title: const Text('Stadt-Erkundung')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('🌍', style: TextStyle(fontSize: 64)),
                const SizedBox(height: 12),
                Text('$richtig von ${nr + 1} richtig',
                    style: const TextStyle(
                        fontSize: 26, fontWeight: FontWeight.bold)),
                const SizedBox(height: 24),
                if (nochEine) ...[
                  FilledButton(
                      onPressed: () {
                        runde++;
                        _naechsteFrage();
                      },
                      child: const Text('Noch eine Runde')),
                  const SizedBox(height: 8),
                ],
                (nochEine ? OutlinedButton.new : FilledButton.new)(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Fertig')),
              ],
            ),
          ),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('Stadt-Erkundung'),
        actions: [
          // the game can be stopped at any time
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Colors.white),
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Beenden'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Text('Frage ${nr + 1}',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 6),
          Text(_titel,
              textAlign: TextAlign.center,
              style:
                  const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          if (frage.art == FrageArt.karte) ...[
            if (ausschnittFuer(frage.stadt) != KartenAusschnitt.welt)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text('Karte von ${ausschnittFuer(frage.stadt).name}',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall),
              ),
            if (land == null)
              const Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(child: CircularProgressIndicator()))
            else
              WeltKarte(
                land: land!,
                ausschnitt: ausschnittFuer(frage.stadt),
                onTipp: beantwortet ? null : _tippen,
                richtig: beantwortet ? frage.stadt : null,
                getippt: getippt,
              ),
          ] else
            for (final s in frage.optionen) _option(s),
          const SizedBox(height: 12),
          if (beantwortet) _rueckmeldung(),
        ],
      ),
    );
  }
}
