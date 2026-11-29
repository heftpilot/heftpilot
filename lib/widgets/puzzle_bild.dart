import 'dart:math';

import 'package:flutter/material.dart';
import 'package:heftpilot/utilities/erkundung.dart';
import 'package:heftpilot/utilities/runden.dart';
import 'package:heftpilot/utilities/staedte.dart';
import 'package:heftpilot/widgets/erkundung_seite.dart';

/// Colours of the picture by part of the world.
Color erdteilFarbe(Erdteil e) => switch (e) {
      Erdteil.europa => const Color(0xFF3B82F6),
      Erdteil.afrika => const Color(0xFFF59E0B),
      Erdteil.asien => const Color(0xFFEF4444),
      Erdteil.amerika => const Color(0xFF10B981),
      Erdteil.ozeanien => const Color(0xFF06B6D4),
    };

/// The order in which the six pieces appear, the same for a city every
/// time.
List<int> puzzleReihenfolge(String stadt) {
  final seed = stadt.codeUnits.fold<int>(7, (a, c) => (a * 31 + c) & 0x7fffffff);
  return List.generate(puzzleTeile, (i) => i)..shuffle(Random(seed));
}

/// The picture of a city drawn as a puzzle: its flag, its name, the
/// landmark and the place on the world map (marked), cut into
/// [puzzleTeile] pieces of which the first [teile] are uncovered. Every
/// city looks different because its place and flag are its own.
class PuzzleBild extends StatefulWidget {
  final Stadt stadt;
  final int teile;
  const PuzzleBild({super.key, required this.stadt, required this.teile});

  @override
  State<PuzzleBild> createState() => _PuzzleBildState();
}

class _PuzzleBildState extends State<PuzzleBild> {
  List<List<double>>? land;

  @override
  void initState() {
    super.initState();
    WeltKartenDaten.laden().then((l) {
      if (mounted) setState(() => land = l);
    }, onError: (_) {});
  }

  @override
  Widget build(BuildContext context) => AspectRatio(
        aspectRatio: 3 / 2,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: CustomPaint(
            painter: _PuzzlePainter(widget.stadt, widget.teile, land,
                Theme.of(context).colorScheme.surfaceContainerHighest),
          ),
        ),
      );
}

class _PuzzlePainter extends CustomPainter {
  final Stadt stadt;
  final int teile;
  final List<List<double>>? land;
  final Color decke;
  _PuzzlePainter(this.stadt, this.teile, this.land, this.decke);

  static const _spalten = 3, _zeilen = 2;

  @override
  void paint(Canvas canvas, Size size) {
    final farbe = erdteilFarbe(stadt.erdteil);
    final rect = Offset.zero & size;
    canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.lerp(farbe, Colors.white, 0.55)!,
              Color.lerp(farbe, Colors.white, 0.15)!,
            ],
          ).createShader(rect));

    // the place on the world map, marked
    final kh = size.height * 0.44, kb = kh * 2;
    final karte = Rect.fromLTWH((size.width - kb) / 2, size.height * 0.42, kb, kh);
    canvas.save();
    canvas.clipRect(karte);
    canvas.drawRect(karte, Paint()..color = const Color(0xFFBFDBFE));
    final flaeche = Paint()..color = const Color(0xFFD9E7C7);
    for (final ring in land ?? const <List<double>>[]) {
      final pfad = Path();
      for (var i = 0; i + 1 < ring.length; i += 2) {
        final (x, y) = kartePunkt(ring[i + 1], ring[i], kb, kh);
        i == 0
            ? pfad.moveTo(karte.left + x, karte.top + y)
            : pfad.lineTo(karte.left + x, karte.top + y);
      }
      pfad.close();
      canvas.drawPath(pfad, flaeche);
    }
    final (mx, my) = kartePunkt(stadt.breite, stadt.laenge, kb, kh);
    final marke = Offset(karte.left + mx, karte.top + my);
    canvas.drawCircle(marke, kh * 0.09, Paint()..color = Colors.white);
    canvas.drawCircle(marke, kh * 0.06, Paint()..color = const Color(0xFFDC2626));
    canvas.restore();

    void text(String t, double groesse, Offset mitte, {Color? c, bool fett = false}) {
      final tp = TextPainter(
        text: TextSpan(
            text: t,
            style: TextStyle(
                fontSize: groesse,
                color: c ?? Colors.white,
                fontWeight: fett ? FontWeight.bold : FontWeight.normal)),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: size.width * 0.92);
      tp.paint(canvas, mitte - Offset(tp.width / 2, tp.height / 2));
    }

    text(stadt.flagge, size.height * 0.26, Offset(size.width * 0.2, size.height * 0.2));
    text(stadt.name, size.height * 0.12,
        Offset(size.width * 0.62, size.height * 0.2), fett: true, c: Colors.black87);
    text(stadt.wahrzeichen, size.height * 0.08,
        Offset(size.width / 2, size.height * 0.92), c: Colors.black87);

    // covered pieces
    final offen = puzzleReihenfolge(stadt.name).take(teile).toSet();
    final bw = size.width / _spalten, bh = size.height / _zeilen;
    for (var i = 0; i < puzzleTeile; i++) {
      final f = Rect.fromLTWH((i % _spalten) * bw, (i ~/ _spalten) * bh, bw, bh);
      if (offen.contains(i)) continue;
      canvas.drawRect(f, Paint()..color = decke);
      text('?', bh * 0.5, f.center, c: Colors.black26, fett: true);
    }
    final linie = Paint()
      ..color = Colors.white54
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (var i = 1; i < _spalten; i++) {
      canvas.drawLine(Offset(i * bw, 0), Offset(i * bw, size.height), linie);
    }
    canvas.drawLine(Offset(0, bh), Offset(size.width, bh), linie);
  }

  @override
  bool shouldRepaint(_PuzzlePainter o) =>
      o.stadt != stadt || o.teile != teile || o.land != land || o.decke != decke;
}
