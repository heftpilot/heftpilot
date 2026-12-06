import 'package:heftpilot/utilities/demo.dart';
import 'package:heftpilot/utilities/zugaenge.dart';

/// What the lists say about a class: the name of the class, with the class
/// folder when the name is not that already; the demo class by its own name.
String klassenText(KlassenEintrag e) {
  final k = e.zugang.klasse;
  if (Demo.istDemo(e.zugang)) return 'Demo-Klasse';
  return e.anzeige == k ? k : '${e.anzeige} · $k';
}
