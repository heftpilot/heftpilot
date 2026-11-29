import 'dart:math';

import 'package:flutter/material.dart';
import 'package:heftpilot/daten/inhalt.dart';
import 'package:heftpilot/utilities/breite.dart';
import 'package:heftpilot/utilities/vorlesen.dart';
import 'package:heftpilot/widgets/deko.dart';
import 'package:heftpilot/widgets/medien_anzeige.dart';

/// Text size by length: short texts large and bold, long ones smaller. A
/// line break counts like 30 characters.
(double, bool) kartenSchrift(String text) {
  final laenge = text.length + 29 * '\n'.allMatches(text).length;
  if (laenge <= 40) return (26, true);
  if (laenge <= 140) return (20, false);
  return (16, false);
}

/// One flashcard on exercise-book paper. Tap turns it over; dragged far
/// enough sideways it counts: left "noch üben" (always), right "weiß ich"
/// (only once it was turned to the answer).
class Karteikarte extends StatefulWidget {
  final Karte karte;

  /// Answers of other cards with the same question, joined with " · ".
  final String auchMoeglich;

  /// Turned to the answer (true) or back to the question.
  final void Function(bool antwort) onGedreht;

  /// Being dragged: -1 left, 1 right, 0 not (any more).
  final void Function(int richtung) onZiehen;

  /// Dragged far enough: right = "weiß ich".
  final void Function(bool rechts) onGeworfen;

  /// Whether "weiß ich" is allowed (turned once).
  final bool rechtsErlaubt;

  const Karteikarte({
    super.key,
    required this.karte,
    required this.auchMoeglich,
    required this.onGedreht,
    required this.onZiehen,
    required this.onGeworfen,
    required this.rechtsErlaubt,
  });

  /// Size from the screen: about half its height, its width minus 40; on a
  /// tablet up to 900 × 720, inside the column of the exercise.
  static Size groesse(BuildContext context) {
    final s = MediaQuery.sizeOf(context);
    if (Breite.istTablet(context)) {
      final breit = Breite.spalteFuer(context) - 40;
      return Size(breit.clamp(260, 900), (s.height * 0.5).clamp(300, 720));
    }
    return Size(
        (s.width - 40).clamp(260, 420), (s.height * 0.5).clamp(300, 520));
  }

  /// Text on a tablet card is a quarter larger.
  static double schriftFaktor(BuildContext context) =>
      Breite.istTablet(context) ? 1.25 : 1;

  @override
  State<Karteikarte> createState() => _KarteikarteState();
}

class _KarteikarteState extends State<Karteikarte>
    with TickerProviderStateMixin {
  late final _drehung = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 350));
  late final _verschiebung = AnimationController.unbounded(vsync: this);
  int _gezogen = 0;

  bool get _hinten => _drehung.value >= 0.5;

  @override
  void dispose() {
    _drehung.dispose();
    _verschiebung.dispose();
    super.dispose();
  }

  void _drehen() {
    final zurAntwort = _drehung.value < 0.5;
    zurAntwort ? _drehung.forward() : _drehung.reverse();
    widget.onGedreht(zurAntwort);
  }

  void _ziehen(DragUpdateDetails d) {
    _verschiebung.value += d.delta.dx;
    final r = _verschiebung.value.sign.toInt();
    if (r != _gezogen) {
      _gezogen = r;
      widget.onZiehen(r);
    }
  }

  Future<void> _loslassen(double breite) async {
    final dx = _verschiebung.value;
    final rechts = dx > 0;
    if (dx.abs() > 0.4 * breite && (!rechts || widget.rechtsErlaubt)) {
      await _verschiebung.animateTo(dx.sign * breite * 1.5,
          duration: const Duration(milliseconds: 200));
      widget.onGeworfen(rechts);
      return;
    }
    // springs back; the hint goes with it
    _gezogen = 0;
    widget.onZiehen(0);
    await _verschiebung.animateTo(0,
        duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
  }

  Widget _text(String text, {double faktor = 1}) {
    final (groesse, kurz) = kartenSchrift(text);
    return Text(
      text,
      textAlign: kurz ? TextAlign.center : TextAlign.left,
      style: TextStyle(
        fontSize: groesse * faktor * Karteikarte.schriftFaktor(context),
        fontWeight: kurz ? FontWeight.bold : FontWeight.normal,
        height: 1.35,
      ),
    );
  }

  Widget _seite(bool hinten) {
    final k = widget.karte;
    final inhalt = hinten
        ? [
            MedienAnzeige(k.medienHinten),
            // multiple choice: every right answer on its own line
            _text(k.mehrfach
                ? k.richtig.map((a) => '• $a').join('\n')
                : k.antworten.join(', ')),
            if (widget.auchMoeglich.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text('Auch möglich: ${widget.auchMoeglich}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 16)),
            ],
          ]
        : [MedienAnzeige(k.medienVorne), _text(k.frage)];
    return Heftpapier(
      innen: EdgeInsets.zero,
      child: Stack(
        children: [
          Positioned.fill(
            child: Padding(
              // room for the speaker on top, the margin line on the right
              padding: const EdgeInsets.fromLTRB(20, 44, 44, 16),
              child: Center(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: inhalt,
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 2,
            right: 2,
            child: IconButton(
              tooltip: 'Vorlesen',
              icon: const Icon(Icons.volume_up),
              onPressed: () => hinten
                  ? Vorlesen()
                      .sprechen(k.antworten.join(', '), seite: Seite.hinten)
                  : Vorlesen().sprechen(k.frage),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final groesse = Karteikarte.groesse(context);
    return Semantics(
        button: true,
        label: 'Karte umdrehen',
        child: GestureDetector(
          onTap: _drehen,
          onHorizontalDragUpdate: _ziehen,
          onHorizontalDragEnd: (_) => _loslassen(groesse.width),
          child: AnimatedBuilder(
            animation: Listenable.merge([_drehung, _verschiebung]),
            builder: (context, _) {
              final dx = _verschiebung.value;
              final winkel = _drehung.value * pi;
              return Transform.translate(
                offset: Offset(dx, 0),
                child: Transform.rotate(
                  angle: dx / groesse.width * 0.25,
                  child: Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()
                      ..setEntry(3, 2, 0.001)
                      ..rotateY(winkel),
                    child: SizedBox.fromSize(
                      size: groesse,
                      child: Material(
                        elevation: 8,
                        borderRadius: BorderRadius.circular(16),
                        clipBehavior: Clip.antiAlias,
                        // the back is drawn mirrored back, so its text reads right
                        child: _hinten
                            ? Transform(
                                alignment: Alignment.center,
                                transform: Matrix4.identity()..rotateY(pi),
                                child: _seite(true))
                            : _seite(false),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ));
  }
}
