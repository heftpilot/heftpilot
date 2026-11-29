import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:heftpilot/utilities/vorlesen.dart';

/// Visual building blocks in the style of the app icon: sky, clouds,
/// paper plane, exercise-book paper.

const himmelOben = Color(0xFF2563EB);
const himmelUnten = Color(0xFF60A5FA);
const fliegerOrange = Color(0xFFF97316);

/// Symbol for a list, from the subject at the start of its title.
String fachSymbol(String titel) {
  final t = titel.toLowerCase();
  if (t.contains('englisch')) return '🇬🇧';
  if (t.contains('französisch')) return '🇫🇷';
  if (t.startsWith('geographie')) return '🌍';
  if (t.startsWith('mathe')) return '➗';
  if (t.startsWith('kopfrechnen')) return '🧮';
  if (t.startsWith('biologie')) return '🌱';
  if (t.startsWith('natur')) return '🔬';
  if (t.startsWith('deutsch')) return '📖';
  if (t.startsWith('musik')) return '🎵';
  return '📘';
}

/// A simple paper plane, pointing right; [farbe] for the wings.
class FliegerPainter extends CustomPainter {
  final Color farbe;
  const FliegerPainter({this.farbe = fliegerOrange});

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final oben = Path()
      ..moveTo(w, h * 0.45)
      ..lineTo(0, 0)
      ..lineTo(w * 0.32, h * 0.55)
      ..close();
    final unten = Path()
      ..moveTo(w, h * 0.45)
      ..lineTo(w * 0.32, h * 0.55)
      ..lineTo(w * 0.42, h)
      ..close();
    canvas.drawPath(oben, Paint()..color = farbe);
    canvas.drawPath(unten,
        Paint()..color = Color.lerp(farbe, Colors.black, 0.25)!);
  }

  @override
  bool shouldRepaint(FliegerPainter old) => old.farbe != farbe;
}

class Flieger extends StatelessWidget {
  final double groesse;
  final double winkel;
  const Flieger({super.key, this.groesse = 28, this.winkel = 0});

  @override
  Widget build(BuildContext context) => Transform.rotate(
        angle: winkel,
        child: CustomPaint(
            size: Size(groesse, groesse * 0.8),
            painter: const FliegerPainter()),
      );
}

class Wolke extends StatelessWidget {
  final double breite;
  final double deckkraft;
  const Wolke({super.key, this.breite = 90, this.deckkraft = 0.9});

  @override
  Widget build(BuildContext context) {
    final farbe = Colors.white.withValues(alpha: deckkraft);
    final h = breite * 0.45;
    return SizedBox(
      width: breite,
      height: h,
      child: Stack(children: [
        Positioned(
            left: 0, bottom: 0, width: breite * 0.5, height: h * 0.6,
            child: DecoratedBox(
                decoration: BoxDecoration(color: farbe, shape: BoxShape.circle))),
        Positioned(
            left: breite * 0.22, top: 0, width: breite * 0.5, height: h * 0.85,
            child: DecoratedBox(
                decoration: BoxDecoration(color: farbe, shape: BoxShape.circle))),
        Positioned(
            right: 0, bottom: 0, width: breite * 0.5, height: h * 0.62,
            child: DecoratedBox(
                decoration: BoxDecoration(color: farbe, shape: BoxShape.circle))),
        Positioned(
            left: breite * 0.15, right: breite * 0.15, bottom: 0, height: h * 0.4,
            child: DecoratedBox(
                decoration: BoxDecoration(
                    color: farbe, borderRadius: BorderRadius.circular(h)))),
      ]),
    );
  }
}

/// Sky header for the start page: gradient, clouds, a plane on a dashed
/// trail, and whatever [child] shows on top.
class HimmelKopf extends StatelessWidget {
  final Widget child;
  const HimmelKopf({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [himmelOben, himmelUnten],
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      child: Stack(
        children: [
          const Positioned(right: -10, top: 18, child: Wolke(breite: 110, deckkraft: 0.5)),
          const Positioned(left: 30, bottom: 14, child: Wolke(breite: 70, deckkraft: 0.35)),
          Positioned(
            right: 24,
            bottom: 26,
            child: CustomPaint(
              size: const Size(120, 50),
              painter: _SpurPainter(),
            ),
          ),
          const Positioned(right: 18, bottom: 64, child: Flieger(groesse: 34, winkel: -0.35)),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            child: child,
          ),
        ],
      ),
    );
  }
}

class _SpurPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final pfad = Path()
      ..moveTo(0, s.height)
      ..quadraticBezierTo(s.width * 0.6, s.height, s.width * 0.88, s.height * 0.1);
    final stift = Paint()
      ..color = Colors.white.withValues(alpha: 0.8)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    for (final m in pfad.computeMetrics()) {
      for (double d = 0; d < m.length; d += 12) {
        canvas.drawPath(m.extractPath(d, min(d + 6, m.length)), stift);
      }
    }
  }

  @override
  bool shouldRepaint(_SpurPainter old) => false;
}

/// Progress bar with a paper plane flying along; the plane makes a little
/// hop every time [wert] grows.
///
/// With [stuecke] (one entry per card: 0 not yet, 1 right, 2 wrong) the bar
/// is cut into one piece per card, green or red as soon as the card is
/// answered, and a new piece gives a short buzz in the hand.
class FlugBalken extends StatefulWidget {
  final double wert; // 0..1
  final String text;
  final List<int>? stuecke;
  const FlugBalken(
      {super.key, required this.wert, required this.text, this.stuecke});

  @override
  State<FlugBalken> createState() => _FlugBalkenState();
}

class _FlugBalkenState extends State<FlugBalken>
    with SingleTickerProviderStateMixin {
  late final AnimationController _huepfer = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 450));

  @override
  void didUpdateWidget(FlugBalken old) {
    super.didUpdateWidget(old);
    if (widget.wert > old.wert) _huepfer.forward(from: 0);
    final neu = widget.stuecke, alt = old.stuecke;
    if (neu != null && alt != null) {
      int zaehle(List<int> l, int v) => l.where((x) => x == v).length;
      if (zaehle(neu, 2) > zaehle(alt, 2)) {
        _summen(HapticFeedback.mediumImpact);
      } else if (zaehle(neu, 1) > zaehle(alt, 1)) {
        _summen(HapticFeedback.lightImpact);
      }
    }
  }

  void _summen(Future<void> Function() f) {
    try {
      f().catchError((_) {});
    } catch (_) {}
  }

  @override
  void dispose() {
    _huepfer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final spur = Theme.of(context).colorScheme.primary.withValues(alpha: 0.18);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 34,
            child: LayoutBuilder(builder: (context, c) {
              return TweenAnimationBuilder<double>(
                tween: Tween(end: widget.wert.clamp(0.0, 1.0)),
                duration: const Duration(milliseconds: 450),
                curve: Curves.easeOut,
                builder: (context, w, _) => Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      left: 0, right: 0, bottom: 6,
                      child: Container(
                        height: 8,
                        decoration: BoxDecoration(
                            color: spur, borderRadius: BorderRadius.circular(4)),
                      ),
                    ),
                    if (widget.stuecke == null)
                      Positioned(
                        left: 0, bottom: 6,
                        width: max(8.0, (c.maxWidth) * w),
                        child: Container(
                          height: 8,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                                colors: [himmelUnten, himmelOben]),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      )
                    else
                      Positioned(
                        left: 0, right: 0, bottom: 6,
                        child: Row(children: [
                          for (final x in widget.stuecke!)
                            Expanded(
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 300),
                                height: 8,
                                margin:
                                    const EdgeInsets.symmetric(horizontal: 1),
                                decoration: BoxDecoration(
                                  color: switch (x) {
                                    1 => const Color(0xFF22C55E),
                                    2 => const Color(0xFFEF4444),
                                    _ => Colors.transparent,
                                  },
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            ),
                        ]),
                      ),
                    AnimatedBuilder(
                      animation: _huepfer,
                      builder: (context, _) => Positioned(
                        left: (c.maxWidth - 30) * w,
                        bottom: 12 + 10 * sin(pi * _huepfer.value),
                        child: const Flieger(groesse: 30, winkel: -0.15),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ),
          Text(widget.text, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

/// Exercise-book paper: ruled lines and a margin line, light or dark.
class HeftpapierPainter extends CustomPainter {
  final bool dunkel;
  const HeftpapierPainter({this.dunkel = false});

  @override
  void paint(Canvas canvas, Size s) {
    canvas.drawRect(Offset.zero & s,
        Paint()..color = dunkel ? const Color(0xFF1E2C50) : const Color(0xFFFFFCF2));
    final linie = Paint()
      ..color = (dunkel ? const Color(0xFF5B7BC4) : const Color(0xFF93C5FD))
          .withValues(alpha: dunkel ? 0.35 : 0.7)
      ..strokeWidth = 1.2;
    for (double y = 44; y < s.height - 8; y += 32) {
      canvas.drawLine(Offset(0, y), Offset(s.width, y), linie);
    }
    canvas.drawLine(
        Offset(s.width - 34, 0),
        Offset(s.width - 34, s.height),
        Paint()
          ..color = const Color(0xFFF87171).withValues(alpha: dunkel ? 0.35 : 0.6)
          ..strokeWidth = 1.5);
  }

  @override
  bool shouldRepaint(HeftpapierPainter old) => old.dunkel != dunkel;
}

class Heftpapier extends StatelessWidget {
  final Widget child;
  final EdgeInsets innen;
  const Heftpapier(
      {super.key, required this.child, this.innen = const EdgeInsets.all(20)});

  @override
  Widget build(BuildContext context) {
    final dunkel = Theme.of(context).brightness == Brightness.dark;
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: CustomPaint(
        painter: HeftpapierPainter(dunkel: dunkel),
        child: Padding(padding: innen, child: child),
      ),
    );
  }
}

/// The plane glides in from the top left and lands on a dashed runway.
class Landung extends StatelessWidget {
  const Landung({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 90,
      child: LayoutBuilder(builder: (context, c) {
        return TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 1600),
          curve: Curves.easeOutCubic,
          builder: (context, t, _) {
            final x = 10 + (c.maxWidth / 2 - 30) * t;
            final y = 10 + 50 * t;
            return Stack(children: [
              Positioned(
                left: c.maxWidth * 0.2,
                right: c.maxWidth * 0.2,
                bottom: 8,
                child: CustomPaint(
                    size: const Size(double.infinity, 4), painter: _PistePainter()),
              ),
              Positioned(
                left: x,
                top: y,
                child: Flieger(groesse: 48, winkel: 0.45 * (1 - t)),
              ),
            ]);
          },
        );
      }),
    );
  }
}

class _PistePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()
      ..color = Colors.grey.withValues(alpha: 0.6)
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    for (double x = 0; x < s.width; x += 22) {
      canvas.drawLine(Offset(x, 0), Offset(min(x + 12, s.width), 0), p);
    }
  }

  @override
  bool shouldRepaint(_PistePainter old) => false;
}


/// App-bar button: switches automatic reading on/off at once (🔊 / 🔇).
class VorlesenKnopf extends StatefulWidget {
  const VorlesenKnopf({super.key});

  @override
  State<VorlesenKnopf> createState() => _VorlesenKnopfState();
}

class _VorlesenKnopfState extends State<VorlesenKnopf> {
  @override
  Widget build(BuildContext context) {
    final an = Vorlesen.autoAn;
    return IconButton(
      tooltip: an ? "Automatisch vorlesen aus" : "Automatisch vorlesen an",
      icon: Icon(an ? Icons.volume_up : Icons.volume_off),
      onPressed: () async {
        await Vorlesen.autoAnSetzen(!an);
        if (!context.mounted) return;
        setState(() {});
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(
            duration: const Duration(seconds: 2),
            content: Text(Vorlesen.autoAn
                ? "Automatisch vorlesen ist an"
                : "Automatisch vorlesen ist aus – 🔊 an den Karten geht weiter"),
          ));
      },
    );
  }
}
