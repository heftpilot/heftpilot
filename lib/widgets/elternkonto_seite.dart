import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:heftpilot/utilities/breite.dart';
import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/daten/inhalt.dart';
import 'package:heftpilot/utilities/elternkonto.dart';
import 'package:heftpilot/utilities/inhalte.dart';
import 'package:heftpilot/widgets/meine_klassen.dart' show klassenText;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:heftpilot/utilities/probe.dart';
import 'package:heftpilot/utilities/verbinden.dart';
import 'package:heftpilot/widgets/listen_seite.dart';
import 'package:heftpilot/widgets/probe_seite.dart';
import 'package:heftpilot/widgets/medien_anzeige.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';

/// The parents' account of the content server in a web view (parents' area,
/// behind the PIN; not in the browser preview). Only the account's own
/// site opens here; other sites, mail and downloads go to the system
/// browser or the mail app.
class ElternkontoSeite extends StatefulWidget {
  /// The account's start page, e.g. `https://www.heftpilot.de/konto/`.
  final Uri start;

  /// A link `heftpilot://verbinden?…` in the account: this page closes and
  /// the parents' area connects with the code.
  final void Function(VerbindenCode)? onVerbinden;

  /// Page to open after signing in, relative to [start] (e.g.
  /// `entwuerfe/<id>`: the draft to approve); null: the page the parents
  /// were last on (within 12 hours, scrolled as they left it), else the
  /// start page.
  final String? weiter;
  /// The access of the app; with it the account signs in by itself.
  final ServerZugang? zugang;
  const ElternkontoSeite(
      {super.key,
      required this.start,
      this.zugang,
      this.onVerbinden,
      this.weiter});

  @override
  State<ElternkontoSeite> createState() => _ElternkontoSeiteState();
}

class _ElternkontoSeiteState extends State<ElternkontoSeite>
    with WidgetsBindingObserver {
  late final WebViewController web;
  int fortschritt = 0;
  bool zurueckMoeglich = false;
  bool laedt = false;

  /// The page itself could not be loaded (no network, server away).
  bool keineVerbindung = false;
  Uri? adresse;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(NavigationDelegate(
        onNavigationRequest: (r) {
          // the page is left (or something opens over it): keep how far it
          // was scrolled
          if (r.isMainFrame) _scrollMerken();
          switch (Elternkonto.ziel(r.url,
              start: widget.start, hauptseite: r.isMainFrame)) {
            case KontoZiel.app:
              return NavigationDecision.navigate;
            case KontoZiel.aussen:
              aussenOeffnen(Uri.parse(r.url));
            case KontoZiel.verbinden:
              final code = verbindenAusLink(Uri.parse(r.url));
              if (code != null) {
                Navigator.of(context).pop();
                widget.onVerbinden?.call(code);
              }
            case KontoZiel.teilen:
              _teilenStarten(r.url);
            case KontoZiel.probe:
              // the page stays: the exercise opens on top of it, and "back"
              // leads to the same place (the draft with "Freigeben")
              final link = probeAusLink(Uri.parse(r.url));
              if (link != null) _probeOeffnen(link);
            case KontoZiel.nichts:
          }
          return NavigationDecision.prevent;
        },
        onProgress: (p) {
          if (mounted) setState(() => fortschritt = p);
        },
        // a form sent with a photo (POST) shows no progress while the file
        // goes up: the page counts as loading from its start to its end
        onPageStarted: (_) {
          if (mounted) {
            setState(() {
              laedt = true;
              keineVerbindung = false;
            });
          }
        },
        onWebResourceError: (e) {
          if (!mounted) return;
          // only a failed page counts, not a picture or a frame on it
          final hauptseite = e.isForMainFrame ?? true;
          if (hauptseite) {
            // no network: the remembered page stays kept for next time,
            // only its scroll position is not restored now
            _gemerktLaedt = null;
            _scrollZiel = null;
          }
          setState(() {
            laedt = false;
            if (hauptseite) keineVerbindung = true;
          });
        },
        // the remembered page answers with an error (gone, no longer
        // allowed): forget it and start on the overview
        onHttpError: (e) {
          final ziel = _gemerktLaedt;
          final uri = e.response?.uri ?? e.request?.uri;
          if (ziel == null ||
              uri == null ||
              (e.response?.statusCode ?? 0) < 400 ||
              !Elternkonto.gleicheSeite(uri, ziel)) {
            return;
          }
          _gemerktLaedt = null;
          _scrollZiel = null;
          _verworfen = ziel;
          _stelleVergessen();
          web.loadRequest(widget.start);
        },
        onUrlChange: (c) {
          _folge++;
          _stelleMerken(c.url);
          standLesen();
        },
        onPageFinished: (url) {
          if (mounted) setState(() => laedt = false);
          final danach = _danach;
          if (danach != null) {
            _danach = null;
            web.loadRequest(danach);
          } else {
            _scrollWiederherstellen(url);
          }
          _stelleMerken(url);
          standLesen();
          web.runJavaScript(_teilenSkript);
        },
      ))
      ..addJavaScriptChannel('HeftpilotTeilen',
          onMessageReceived: (m) => _teilenAnkunft(m.message));
    final p = web.platform;
    if (p is AndroidWebViewController) {
      p.setOnShowFileSelector(dateienWaehlen);
      // the full-screen button of the app preview's videos
      p.setCustomWidgetCallbacks(
        onShowCustomWidget: (ansicht, versteckt) {
          final route = MaterialPageRoute<void>(
              settings: const RouteSettings(name: breitRoute),
              builder: (_) => WebVollbild(ansicht, versteckt));
          _vollbild = route;
          Navigator.of(context).push(route);
        },
        onHideCustomWidget: () {
          final route = _vollbild;
          _vollbild = null;
          if (route != null && route.isActive) {
            Navigator.of(context).removeRoute(route);
          }
        },
      );
    } else if (p is WebKitWebViewController) {
      p.setAllowsBackForwardNavigationGestures(true);
    }
    laden();
  }

  MaterialPageRoute<void>? _vollbild;

  /// The page to go to once the automatic sign-in has landed.
  Uri? _danach;

  /// A link `heftpilot://probe?…`: loads the draft and puts the exercise
  /// over this page (one list: the list itself, else the area with the
  /// drafts).
  Future<void> _probeOeffnen(ProbeLink link) async {
    final meldungen = ScaffoldMessenger.of(context);
    // a draft of another class of this device: switch to it first, after
    // asking (the lists of the active class go while it is parked)
    final r = await Probe.klasseZumLink(link);
    if (!mounted) return;
    if (r.fehler != null) {
      meldungen.showSnackBar(
          SnackBar(content: Text(r.fehler!), duration: const Duration(seconds: 8)));
      return;
    }
    var zugangJetzt = widget.zugang;
    if (r.wechseln case final ziel?) {
      final ja = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('Zur ${klassenText(ziel)} wechseln?'),
          content: const Text('Der Entwurf gehört zu dieser Klasse. Die '
              'aktive Klasse wird dafür gewechselt; danach kannst du in '
              '„Meine Klassen“ zurückwechseln.'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Abbrechen')),
            FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Wechseln')),
          ],
        ),
      );
      if (ja != true || !mounted) return;
      meldungen.showSnackBar(const SnackBar(
          content: Text('Klasse wird geladen …'),
          duration: Duration(seconds: 30)));
      try {
        await Inhalte.klasseWechseln(ziel.kennung);
      } on InhalteFehler catch (e) {
        meldungen
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(
              content: Text('Die Klasse wurde nicht gewechselt: ${e.text}'),
              duration: const Duration(seconds: 8)));
        return;
      }
      zugangJetzt = await Inhalte.zugang();
    }
    meldungen.showSnackBar(const SnackBar(
        content: Text('Entwurf wird geladen …'),
        duration: Duration(seconds: 30)));
    try {
      await Probe.laden(link);
    } on InhalteFehler catch (e) {
      meldungen
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
            content: Text(e.text), duration: const Duration(seconds: 8)));
      return;
    }
    meldungen.hideCurrentSnackBar();
    final listen = [
      for (final l in await Ablage.probeListen())
        if (l.paket?.startsWith('${Liste.probePraefix}${link.entwurf}.') ??
            false)
          l
    ];
    if (!mounted) return;
    await Navigator.of(context).push(listen.length == 1
        ? ListenSeite.route(listen.first)
        : textSeite(ProbeSeite(zugang: zugangJetzt)));
  }

  Future<void> laden() async {
    String version;
    try {
      version = (await PackageInfo.fromPlatform()).version;
    } on Object {
      version = 'unbekannt';
    }
    String? bisher;
    try {
      bisher = await web.getUserAgent();
    } on Object {
      bisher = null;
    }
    await web.setUserAgent(Elternkonto.kennung(bisher, version));
    await _sitzungPruefen();
    // the app signs in by itself: its access goes in the header, to the
    // entry of the account only (the server then sets the session cookie)
    final z = widget.zugang;
    final anmelden = Elternkonto.anmeldeAdresse(z, widget.start);
    // a link from the app wins; else the page the parents were last on
    // (within 12 hours), else the start page
    final erste = Elternkonto.ersteSeite(
        start: widget.start,
        weiter: widget.weiter,
        gemerkt: widget.weiter == null ? await _stelleLesen() : null,
        jetzt: DateTime.now());
    final weiter = erste?.adresse;
    if (erste?.scrollY case final y?) {
      _gemerktLaedt = erste!.adresse;
      _scrollZiel = y;
    }
    if (anmelden != null && z != null) {
      // after the sign-in page the wanted page follows (see onPageFinished)
      _danach = weiter;
      await web.loadRequest(anmelden, headers: z.kopf);
    } else {
      await web.loadRequest(weiter ?? widget.start);
    }
  }

  /// Buttons of the account with `data-app-teilen` (and links to the two
  /// shareable files) hand a file on: the page fetches it itself, with its own
  /// session cookie (the system browser is not signed in), and sends it to
  /// the app as text, which opens the share sheet.
  static const _teilenSkript = r'''
(function () {
  if (window.hpTeilen) return;
  window.hpTeilen = function (url) {
    fetch(url, { credentials: 'include' }).then(function (r) {
      if (!r.ok) throw new Error('Fehler ' + r.status);
      var kopf = r.headers.get('Content-Disposition') || '';
      var typ = r.headers.get('Content-Type') || '';
      return r.blob().then(function (b) {
        var fr = new FileReader();
        fr.onload = function () {
          var d = String(fr.result);
          HeftpilotTeilen.postMessage(JSON.stringify(
            { kopf: kopf, typ: typ, daten: d.substring(d.indexOf(',') + 1) }));
        };
        fr.readAsDataURL(b);
      });
    }).catch(function (e) {
      HeftpilotTeilen.postMessage(JSON.stringify({ fehler: String(e) }));
    });
  };
  document.addEventListener('click', function (e) {
    var a = e.target && e.target.closest ? e.target.closest('a[data-app-teilen]') : null;
    if (!a) return;
    e.preventDefault();
    window.hpTeilen(a.href);
  }, true);
})();
''';

  /// A navigation to one of the shareable files: the page fetches it.
  void _teilenStarten(String url) {
    web.runJavaScript('window.hpTeilen && window.hpTeilen(${jsonEncode(url)})');
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Datei wird geholt …'),
          duration: Duration(seconds: 3)));
    }
  }

  /// The file arrived from the page: into a temporary file, then the share
  /// sheet (to a chat app of the parents' choice, or to save).
  Future<void> _teilenAnkunft(String nachricht) async {
    String? fehler;
    try {
      final j = jsonDecode(nachricht) as Map<String, dynamic>;
      if (j['fehler'] != null) {
        fehler = 'Die Datei ließ sich nicht holen (${j['fehler']}).';
      } else {
        final bytes = base64Decode('${j['daten']}');
        final name =
            Elternkonto.dateiName(j['kopf'] as String?, j['typ'] as String?);
        final ordner = await getTemporaryDirectory();
        final datei = File('${ordner.path}/$name');
        await datei.writeAsBytes(bytes);
        if (!mounted) return;
        final box = context.findRenderObject() as RenderBox?;
        await Share.shareXFiles([XFile(datei.path)],
            sharePositionOrigin:
                box == null ? null : box.localToGlobal(Offset.zero) & box.size);
      }
    } on Object catch (e) {
      fehler = 'Die Datei ließ sich nicht teilen ($e).';
    }
    if (fehler != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(fehler)));
    }
  }

  /// The session in the web view belongs to the access it was made with:
  /// after connecting another class (or removing the access) the cookies of
  /// the earlier person must not stay.
  Future<void> _sitzungPruefen() async {
    final z = widget.zugang;
    final fuer = z == null ? '' : '${z.adresse}|${z.benutzer}';
    try {
      final prefs = await SharedPreferences.getInstance();
      final bisher = prefs.getString('konto_sitzung_fuer');
      if (bisher != null && bisher != fuer) {
        await WebViewCookieManager().clearCookies();
      }
      await prefs.setString('konto_sitzung_fuer', fuer);
    } on Object {
      // without it the sign-in simply asks again
    }
  }

  // ------------------------------------------- last page and scroll position

  /// Key of the remembered page; null without an access (then the page is
  /// only for signing in or connecting, nothing to come back to).
  String? get _schluessel => widget.zugang == null
      ? null
      : Elternkonto.stelleSchluessel(widget.start, widget.zugang);

  /// The remembered page being opened (until it has finished loading).
  Uri? _gemerktLaedt;

  /// How far to scroll the remembered page once it has loaded.
  double? _scrollZiel;

  /// A remembered page that answered with an error: not kept again.
  Uri? _verworfen;

  /// The page last written, so that the same page is not written twice.
  Uri? _zuletztGemerkt;

  /// Counts the address changes: a scroll position read for an earlier page
  /// is not written over a newer one.
  int _folge = 0;

  Future<KontoStelle?> _stelleLesen() async {
    final schluessel = _schluessel;
    if (schluessel == null) return null;
    try {
      final prefs = await SharedPreferences.getInstance();
      return KontoStelle.fromJson(prefs.getString(schluessel));
    } on Object {
      return null;
    }
  }

  /// Keeps [url] as the page to reopen (if it is one, see
  /// [Elternkonto.merkbar]), with [scrollY]; without it from the top, and a
  /// page just written is not written again.
  Future<void> _stelleMerken(String? url, {double? scrollY}) async {
    final schluessel = _schluessel;
    final uri = url == null ? null : Uri.tryParse(url);
    if (schluessel == null || uri == null) return;
    final adresse = Elternkonto.merkbar(uri, widget.start);
    if (adresse == null) return;
    if (scrollY == null && adresse == _zuletztGemerkt) return;
    bool verworfen() =>
        _verworfen != null && Elternkonto.gleicheSeite(adresse, _verworfen!);
    if (verworfen()) return;
    _zuletztGemerkt = adresse;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (verworfen()) return; // the error came meanwhile
      await prefs.setString(
          schluessel,
          KontoStelle(adresse, scrollY: scrollY ?? 0, zeit: DateTime.now())
              .toJson());
    } on Object {
      // without it the account simply starts on its overview
    }
  }

  Future<void> _stelleVergessen() async {
    final schluessel = _schluessel;
    if (schluessel == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(schluessel);
    } on Object {
      // nothing to do
    }
  }

  /// Reads how far the current page is scrolled and keeps it with the page
  /// (leaving it, closing, the app going to the background). Not while the
  /// remembered page is still being opened: it would be kept at the top.
  Future<void> _scrollMerken() async {
    if (_schluessel == null || _gemerktLaedt != null) return;
    final folge = _folge;
    try {
      final url = await web.currentUrl();
      final r = await web.runJavaScriptReturningResult('window.scrollY');
      final y = r is num ? r.toDouble() : double.tryParse('$r');
      // another page came meanwhile: its own address is kept already
      if (y == null || folge != _folge) return;
      await _stelleMerken(url, scrollY: y < 0 ? 0 : y);
    } on Object {
      // the web view is gone or has no page
    }
  }

  /// Once the remembered page has loaded: back to where it was scrolled to.
  /// An anchor (`#zeile-…`) leads there by itself; another page (the
  /// sign-in, when the session has ended) is not scrolled.
  void _scrollWiederherstellen(String url) {
    final ziel = _gemerktLaedt;
    final y = _scrollZiel;
    final uri = Uri.tryParse(url);
    // an empty page of the web view before the first load does not count
    if (ziel == null || uri == null || uri.host != ziel.host) return;
    _gemerktLaedt = null;
    _scrollZiel = null;
    if (!Elternkonto.gleicheSeite(uri, ziel) ||
        ziel.fragment.isNotEmpty ||
        y == null ||
        y <= 0) {
      return;
    }
    // pictures may still make the page longer: once more a moment later,
    // unless it has been scrolled meanwhile
    final n = y.round();
    web.runJavaScript('(function(){window.scrollTo(0,$n);'
        'if(window.scrollY<$n-10)setTimeout(function(){'
        'if(window.scrollY<10)window.scrollTo(0,$n);},400);})();');
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      _scrollMerken();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> standLesen() async {
    final zurueck = await web.canGoBack();
    final url = await web.currentUrl();
    if (!mounted) return;
    setState(() {
      zurueckMoeglich = zurueck;
      adresse = url == null ? null : Uri.tryParse(url);
    });
  }

  Future<void> aussenOeffnen(Uri uri) async {
    final ok = await launchUrl(uri,
        mode: uri.scheme == 'mailto'
            ? LaunchMode.platformDefault
            : LaunchMode.externalApplication);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lässt sich nicht öffnen: $uri')));
    }
  }

  /// Android: the web view has no file picker of its own. Camera or the
  /// system's picker; the files go to the page as content addresses.
  Future<List<String>> dateienWaehlen(FileSelectorParams params) async {
    final typen = Elternkonto.dateiTypen(params.acceptTypes);
    final mehrere = params.mode == FileSelectorMode.openMultiple;
    var foto = params.isCaptureEnabled;
    if (!foto && Elternkonto.fotoMoeglich(typen)) {
      final wahl = await showModalBottomSheet<bool>(
        context: context,
        builder: (context) => SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(
              leading: const Icon(Icons.photo_camera),
              title: const Text('Foto aufnehmen'),
              onTap: () => Navigator.pop(context, true),
            ),
            ListTile(
              leading: const Icon(Icons.folder_open),
              title: const Text('Fotos oder Dateien auswählen'),
              onTap: () => Navigator.pop(context, false),
            ),
          ]),
        ),
      );
      if (wahl == null) return const [];
      foto = wahl;
    }
    try {
      if (foto) {
        final uri = await _dateien.invokeMethod<String>('foto');
        return uri == null ? const [] : [uri];
      }
      final uris = await _dateien.invokeListMethod<String>(
          'waehlen', {'typen': typen, 'mehrere': mehrere});
      return uris ?? const [];
    } on PlatformException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(e.code == 'kamera'
                ? 'Ohne Kamera-Erlaubnis geht kein Foto – in den '
                    'Einstellungen des Geräts erlauben.'
                : 'Auswahl ging nicht: ${e.message ?? e.code}')));
      }
      return const [];
    }
  }

  static const _dateien = MethodChannel('heftpilot/dateien');

  /// The sign-in link of the mail opens the browser, not this view.
  bool get anmeldung => adresse?.path.contains('anmelden') ?? false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PopScope(
      canPop: !zurueckMoeglich,
      onPopInvokedWithResult: (geschlossen, _) {
        if (!geschlossen) {
          web.goBack();
        } else {
          _scrollMerken();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.close),
            tooltip: 'Schließen',
            onPressed: () {
              _scrollMerken();
              Navigator.of(context).pop();
            },
          ),
          title: const Text('Heftseiten'),
          actions: [
            IconButton(
              icon: Icon(Icons.adaptive.arrow_back),
              tooltip: 'Zurück',
              onPressed: zurueckMoeglich ? web.goBack : null,
            ),
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: 'Neu laden',
              onPressed: web.reload,
            ),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(3),
            child: fortschritt < 100 || laedt
                ? LinearProgressIndicator(
                    value: laedt && fortschritt >= 100 || fortschritt == 0
                        ? null
                        : fortschritt / 100,
                    minHeight: 3)
                : const SizedBox(height: 3),
          ),
        ),
        body: Column(children: [
          if (laedt)
            Material(
              color: theme.colorScheme.surfaceContainerHighest,
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: Row(children: [
                  SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2)),
                  SizedBox(width: 12),
                  Expanded(
                      child: Text('Lädt … bei Fotos dauert das einen Moment.')),
                ]),
              ),
            ),
          if (anmeldung)
            Material(
              color: theme.colorScheme.secondaryContainer,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                child: Row(children: [
                  Icon(Icons.info_outline,
                      color: theme.colorScheme.onSecondaryContainer),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Mit dem Code aus der Mail anmelden – der Link in der '
                      'Mail öffnet den Browser, nicht Heftpilot.',
                      style: TextStyle(
                          color: theme.colorScheme.onSecondaryContainer),
                    ),
                  ),
                ]),
              ),
            ),
          Expanded(
            child: Stack(children: [
              WebViewWidget(controller: web),
              if (keineVerbindung)
                Positioned.fill(
                  child: Material(
                    color: theme.colorScheme.surface,
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.wifi_off, size: 48),
                            const SizedBox(height: 12),
                            const Text(
                                'Keine Verbindung. Ist das WLAN oder das '
                                'mobile Netz an?',
                                textAlign: TextAlign.center),
                            const SizedBox(height: 16),
                            FilledButton.icon(
                              onPressed: web.reload,
                              icon: const Icon(Icons.refresh),
                              label: const Text('Neu laden'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}
