import 'dart:math';

import 'package:flutter/material.dart';
import 'package:heftpilot/utilities/reise.dart';

/// A round passport stamp, slightly rotated like a real one.
class StempelWidget extends StatelessWidget {
  final Stempel stempel;
  final double groesse;
  const StempelWidget({super.key, required this.stempel, this.groesse = 130});

  static const _farben = [
    Color(0xFF2563EB),
    Color(0xFFDC2626),
    Color(0xFF16A34A),
    Color(0xFF9333EA),
    Color(0xFFEA580C),
  ];

  @override
  Widget build(BuildContext context) {
    final h = stempel.stadt.codeUnits.fold<int>(0, (a, c) => a * 31 + c);
    final farbe = _farben[h.abs() % _farben.length];
    final winkel = ((h.abs() % 21) - 10) * pi / 180;
    final d = stempel.datum;
    return Transform.rotate(
      angle: winkel,
      child: Container(
        width: groesse,
        height: groesse,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: farbe, width: 4),
        ),
        child: Container(
          margin: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: farbe.withValues(alpha: 0.6), width: 1.5),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(stempel.flagge, style: TextStyle(fontSize: groesse * 0.22)),
              Text(
                stempel.stadt.toUpperCase(),
                textAlign: TextAlign.center,
                maxLines: 2,
                style: TextStyle(
                  color: farbe,
                  fontWeight: FontWeight.bold,
                  fontSize: groesse * 0.11,
                  letterSpacing: 1,
                ),
              ),
              Text(
                "${d.day}.${d.month}.${d.year}",
                style: TextStyle(color: farbe, fontSize: groesse * 0.085),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
