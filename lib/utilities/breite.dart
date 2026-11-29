import 'package:flutter/material.dart';

/// Widths for tablets and phones in landscape (logical pixels).
class Breite {
  /// From this width the bar at the bottom becomes a rail at the side.
  static const rail = 700.0;

  /// From this width of the content area the start page shows two columns.
  static const zweiSpalten = 900.0;

  /// Width of a page that holds one column of text and tiles.
  static const spalte = 720.0;

  /// On a tablet, lists and exercises are wider: up to this, and at most
  /// the window less 32 at each side.
  static const uebung = 1000.0;

  /// Width of the column of a page: [spalte] on phones and for text pages
  /// (settings, parents' area), wider for lists and exercises on a tablet.
  static double spalteFuer(BuildContext context, {bool text = false}) {
    if (text || !istTablet(context)) return spalte;
    final w = MediaQuery.sizeOf(context).width - 64;
    return w < spalte ? spalte : (w > uebung ? uebung : w);
  }

  /// From this shortest side the device is a tablet (not a phone turned
  /// sideways): larger flashcards, answers in two columns.
  static const tablet = 600.0;

  static bool istTablet(BuildContext context) =>
      MediaQuery.sizeOf(context).shortestSide >= tablet;

  /// A tablet in landscape: a list shows its cards in a second column.
  static bool zweiSpaltig(BuildContext context) {
    final s = MediaQuery.sizeOf(context);
    return istTablet(context) && s.width > s.height && s.width >= zweiSpalten;
  }
}

/// Children in pairs side by side, each pair as high as the higher one.
class Paare extends StatelessWidget {
  final List<Widget> children;
  final double abstand;
  const Paare({super.key, required this.children, this.abstand = 10});

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i += 2)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: children[i]),
                  SizedBox(width: abstand),
                  Expanded(
                      child: i + 1 < children.length
                          ? children[i + 1]
                          : const SizedBox()),
                ],
              ),
            ),
        ],
      );
}

/// A page in one column ([Breite.spalteFuer]): on a wide screen it is
/// centred with the background of the app at its sides.
class Spalte extends StatelessWidget {
  final Widget child;

  /// A text page: the narrow column of [Breite.spalte] on a tablet too.
  final bool text;
  const Spalte({super.key, required this.child, this.text = false});

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: Theme.of(context).scaffoldBackgroundColor,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(
                maxWidth: Breite.spalteFuer(context, text: text)),
            child: child,
          ),
        ),
      );
}

/// Name of the route of the main areas: it is not put into a column.
const rahmenRoute = 'rahmen';

/// Name of a pushed route that lays itself out (a list: two columns on a
/// tablet in landscape, else its own [Spalte]).
const breitRoute = 'breit';

/// Name of a pushed text page (settings, parents' area): the narrow column.
const textRoute = 'text';

/// The route to a text page, see [textRoute].
MaterialPageRoute<T> textSeite<T>(Widget seite) => MaterialPageRoute<T>(
    settings: const RouteSettings(name: textRoute), builder: (_) => seite);

/// Wraps what is pushed over the main areas (lists, rounds, parents' area)
/// in a [Spalte]; the main areas themselves (the first route, or one named
/// [rahmenRoute]) use the whole width.
class SpaltenUebergang extends PageTransitionsBuilder {
  final PageTransitionsBuilder innen;
  const SpaltenUebergang(this.innen);

  @override
  Widget buildTransitions<T>(
      PageRoute<T> route,
      BuildContext context,
      Animation<double> animation,
      Animation<double> secondaryAnimation,
      Widget child) {
    final breit = route.isFirst ||
        route.settings.name == rahmenRoute ||
        route.settings.name == breitRoute;
    return innen.buildTransitions<T>(route, context, animation,
        secondaryAnimation,
        breit
            ? child
            : Spalte(text: route.settings.name == textRoute, child: child));
  }
}
