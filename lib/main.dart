import 'dart:async';
import 'dart:io';

import 'package:app_links/app_links.dart';
import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:heftpilot/daten/datenbank_start.dart';
import 'package:heftpilot/daten/neuanfang.dart';
import 'package:heftpilot/rahmen.dart';
import 'package:heftpilot/utilities/breite.dart';
import 'package:heftpilot/utilities/darstellung.dart';
import 'package:heftpilot/utilities/demo.dart';
import 'package:heftpilot/utilities/design.dart';
import 'package:heftpilot/utilities/fehlerlog.dart';
import 'package:heftpilot/utilities/lernhilfe.dart';
import 'package:heftpilot/utilities/medien.dart';
import 'package:heftpilot/utilities/meldungen.dart';
import 'package:heftpilot/utilities/nutzung.dart';
import 'package:heftpilot/utilities/reise.dart';
import 'package:heftpilot/utilities/runden.dart';
import 'package:heftpilot/utilities/wochenplan.dart';
import 'package:heftpilot/utilities/uebungsuhr.dart';
import 'package:heftpilot/utilities/verbinden.dart';
import 'package:heftpilot/utilities/vorlesen.dart';
import 'package:heftpilot/utilities/wortkasten.dart';
import 'package:heftpilot/utilities/zugaenge.dart';
import 'package:heftpilot/vorschau/vorschau.dart';
import 'package:heftpilot/vorschau/vorschau_seite.dart';
import 'package:heftpilot/widgets/eltern_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // the browser: preview of a draft (`?basis=…`), nothing is kept
  final vorschau =
      kIsWeb ? Vorschau.imBrowser(Uri.base, release: kReleaseMode) : null;
  Vorschau.aktuell = vorschau;
  if (vorschau != null) Vorschau.nichtsSpeichern();
  // uncaught errors into a small log on the device (the browser has no files)
  if (!kIsWeb) Fehlerlog.installieren();
  datenbankEinrichten();
  // everything the first screen needs, before the first frame
  if (!kIsWeb) await Neuanfang.pruefen(); // the browser has no old database
  await Darstellung.laden();
  await Runden.laden();
  await Wochenplan.laden();
  await StatistikSeit.laden();
  await Nutzung.verdichten(); // details older than 12 weeks into weeks
  await Lernhilfe.laden(); // first: reading defaults and font depend on it
  await Medien.laden();
  await Meldungen.laden();
  if (vorschau != null) Medien.youtubeErlaubt = true; // moderators look
  await Vorlesen.tempoLaden();
  await Reise.laden();
  await Wortkasten.laden();
  final design = await Design.laden();
  LicenseRegistry.addLicense(_andikaLizenz);
  AppZeit.starten(); // time in front and sessions, not in the preview
  runApp(HeftpilotApp(design: design, vorschau: vorschau));
}

/// The font Andika is no package, so its licence (SIL OFL) is added to the
/// licence page by hand.
Stream<LicenseEntry> _andikaLizenz() async* {
  final text = await rootBundle.loadString('assets/fonts/OFL-Andika.txt');
  yield LicenseEntryWithLineBreaks(const ['Andika (Schrift)'], text);
}

/// Colours of the app icon.
class Farben {
  static const himmelblau = Color(0xFF2563EB);
  static const himmelblauHell = Color(0xFF8AB4FF);
  // plain look: calm slate instead of sky blue
  static const schiefer = Color(0xFF475569);
  static const schieferHell = Color(0xFFA8B5C8);
  static const orange = Color(0xFFF97316);
  static const gruen = Color(0xFF16A34A);
  static const papier = Color(0xFFFBF7EC);
  static const nacht = Color(0xFF0F1B33);
  static const nachtLeiste = Color(0xFF13244A);
  static const nachtKarte = Color(0xFF1B2D55);
  static const nachtFlaeche = Color(0xFF16264A);
}

class HeftpilotApp extends StatefulWidget {
  final ThemeMode design;

  /// The preview in the browser: its own first page, a band on top.
  final Vorschau? vorschau;
  const HeftpilotApp(
      {super.key, this.design = ThemeMode.system, this.vorschau});

  /// For pages that change the look of the whole app (design, learning
  /// aid).
  static HeftpilotAppState? of(BuildContext context) =>
      context.findAncestorStateOfType<HeftpilotAppState>();

  @override
  State<HeftpilotApp> createState() => HeftpilotAppState();
}

class HeftpilotAppState extends State<HeftpilotApp> {
  late ThemeMode design = widget.design;
  final navigatorKey = GlobalKey<NavigatorState>();
  StreamSubscription<Uri>? _links;
  VerbindenCode? _letzterCode;
  String? _letzteSeite;
  StartCode? _letzterStart;

  @override
  void initState() {
    super.initState();
    // links `heftpilot://verbinden?…` (phones only)
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      _linksHoeren();
      _zwischenablagePruefen();
    }
  }

  @override
  void dispose() {
    _links?.cancel();
    super.dispose();
  }

  Future<void> _linksHoeren() async {
    try {
      final links = AppLinks();
      _links = links.uriLinkStream.listen(_linkOeffnen);
      final erster = await links.getInitialLink();
      if (erster != null) _linkOeffnen(erster);
    } on Exception {
      // no link support: connecting by QR code or by hand still works
    }
  }

  void _startOeffnen(StartCode start) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      navigatorKey.currentState?.push(textSeite(ElternPage(start: start)));
    });
  }

  /// First start without any access: the landing page of heftpilot.de may
  /// have put `heftpilot-code:<code>` in the clipboard before the store.
  /// Only a clipboard with exactly this prefix is used, once.
  Future<void> _zwischenablagePruefen() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool('zwischenablage_geprueft') == true) return;
    await prefs.setBool('zwischenablage_geprueft', true);
    if ((await Zugaenge.laden()).any((e) => !Demo.istDemo(e.zugang))) return;
    final daten = await Clipboard.getData(Clipboard.kTextPlain);
    final start = startAusZwischenablage(daten?.text);
    if (start == null) return;
    await Clipboard.setData(const ClipboardData(text: ''));
    if (mounted) _startOeffnen(start);
  }

  /// A code from a link opens the parents' area (PIN first) and is handed
  /// in there. The same code is taken only once.
  void _linkOeffnen(Uri link) {
    // a page of the account (a mail: "approve this entry"): the parents'
    // area opens it after the PIN
    final seite = kontoWeiterAusLink(link);
    if (seite != null) {
      if (seite == _letzteSeite) return;
      _letzteSeite = seite;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        navigatorKey.currentState
            ?.push(textSeite(ElternPage(konto: seite)))
            .then((_) => _letzteSeite = null);
      });
      return;
    }
    final start = startAusLink(link);
    if (start != null) {
      if (start == _letzterStart) return;
      _letzterStart = start;
      _startOeffnen(start);
      return;
    }
    final code = verbindenAusLink(link);
    if (code == null || code == _letzterCode) return;
    _letzterCode = code;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      navigatorKey.currentState?.push(textSeite(ElternPage(verbinden: code)));
    });
  }

  /// Saves the choice and applies it at once.
  Future<void> designSetzen(ThemeMode modus) async {
    await Design.speichern(modus);
    if (mounted) setState(() => design = modus);
  }

  /// Draws the whole app again, e.g. after switching the learning aid
  /// (font, line height).
  void neuZeichnen() => setState(() {});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navigatorKey,
      title: 'Heftpilot',
      debugShowCheckedModeBanner: false,
      locale: const Locale('de', 'DE'),
      supportedLocales: const [Locale('de', 'DE')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      themeMode: design,
      theme: thema(Brightness.light,
          lernhilfe: Lernhilfe.aktiv, sachlich: Darstellung.sachlich),
      darkTheme: thema(Brightness.dark,
          lernhilfe: Lernhilfe.aktiv, sachlich: Darstellung.sachlich),
      home: widget.vorschau == null
          ? const Rahmen()
          : VorschauSeite(vorschau: widget.vorschau!),
      builder: (context, kind) {
        final seite = kind ?? const SizedBox();
        // every touch is input: clocks stop 15 minutes after the last one
        return Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: (_) => Eingabe.jetzt(),
          child: widget.vorschau == null ? seite : VorschauBand(child: seite),
        );
      },
    );
  }
}

/// The look of the app; with the learning aid in the clear font Andika and
/// with 15 % more line height.
ThemeData thema(Brightness helligkeit,
    {required bool lernhilfe, bool sachlich = false}) {
  final dunkel = helligkeit == Brightness.dark;
  final akzent = sachlich ? Farben.schiefer : Farben.himmelblau;
  final akzentHell = sachlich ? Farben.schieferHell : Farben.himmelblauHell;
  final schema = ColorScheme.fromSeed(
    seedColor: akzent,
    brightness: helligkeit,
  ).copyWith(
    primary: dunkel ? akzentHell : akzent,
    secondary: Farben.orange,
    onSecondary: Colors.white,
    tertiary: Farben.gruen,
    onTertiary: Colors.white,
    surface: dunkel ? Farben.nacht : Farben.papier,
    surfaceContainerLow: dunkel ? Farben.nachtFlaeche : Colors.white,
    surfaceContainer: dunkel ? Farben.nachtFlaeche : Colors.white,
  );
  final leiste = dunkel ? Farben.nachtLeiste : akzent;
  // buttons: orange when playful, the calm accent when plain
  final betont = sachlich ? akzent : Farben.orange;
  final karte = dunkel ? Farben.nachtKarte : Colors.white;

  var basis = ThemeData(
    useMaterial3: true,
    brightness: helligkeit,
    colorScheme: schema,
    fontFamily: lernhilfe ? 'Andika' : null,
  );
  if (lernhilfe) {
    TextStyle? hoeher(TextStyle? s) =>
        s?.copyWith(height: (s.height ?? 1.2) * 1.15);
    final t = basis.textTheme;
    basis = basis.copyWith(
      textTheme: t.copyWith(
        displayLarge: hoeher(t.displayLarge),
        displayMedium: hoeher(t.displayMedium),
        displaySmall: hoeher(t.displaySmall),
        headlineLarge: hoeher(t.headlineLarge),
        headlineMedium: hoeher(t.headlineMedium),
        headlineSmall: hoeher(t.headlineSmall),
        titleLarge: hoeher(t.titleLarge),
        titleMedium: hoeher(t.titleMedium),
        titleSmall: hoeher(t.titleSmall),
        bodyLarge: hoeher(t.bodyLarge),
        bodyMedium: hoeher(t.bodyMedium),
        bodySmall: hoeher(t.bodySmall),
        labelLarge: hoeher(t.labelLarge),
        labelMedium: hoeher(t.labelMedium),
        labelSmall: hoeher(t.labelSmall),
      ),
    );
  }

  return basis.copyWith(
    scaffoldBackgroundColor: schema.surface,
    appBarTheme: AppBarTheme(
      backgroundColor: leiste,
      foregroundColor: Colors.white,
      iconTheme: const IconThemeData(color: Colors.white),
      actionsIconTheme: const IconThemeData(color: Colors.white),
      centerTitle: true,
    ),
    cardTheme: CardThemeData(
      color: karte,
      // plain look: flat cards with a thin line and smaller corners
      elevation: sachlich ? 0 : 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(sachlich ? 8 : 16),
        side: sachlich
            ? BorderSide(
                color: dunkel ? Colors.white24 : Colors.black12, width: 1)
            : BorderSide.none,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: betont,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(sachlich ? 8 : 14)),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: betont,
      foregroundColor: Colors.white,
    ),
    // pages pushed over the main areas stay in one column on a wide screen
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: SpaltenUebergang(ZoomPageTransitionsBuilder()),
      TargetPlatform.iOS: SpaltenUebergang(CupertinoPageTransitionsBuilder()),
      TargetPlatform.windows: SpaltenUebergang(ZoomPageTransitionsBuilder()),
      TargetPlatform.linux: SpaltenUebergang(ZoomPageTransitionsBuilder()),
      TargetPlatform.macOS: SpaltenUebergang(CupertinoPageTransitionsBuilder()),
    }),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: dunkel ? Farben.nachtLeiste : Colors.white,
      indicatorColor: betont.withValues(alpha: 0.25),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: dunkel ? Farben.nachtLeiste : Colors.white,
      indicatorColor: betont.withValues(alpha: 0.25),
      labelBehavior: NavigationDestinationLabelBehavior.onlyShowSelected,
    ),
  );
}
