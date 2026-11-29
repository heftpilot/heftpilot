import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:heftpilot/daten/inhalt.dart';
import 'package:heftpilot/utilities/breite.dart';
import 'package:heftpilot/utilities/medien.dart';
import 'package:heftpilot/utilities/nutzung.dart';
import 'package:heftpilot/widgets/youtube_rahmen.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

/// Pictures, sounds and videos of one card side. Pictures are shown small
/// (tap: full screen, zoomable), sounds and videos have a button. Every
/// medium shows its source.
class MedienAnzeige extends StatelessWidget {
  final List<Medium> medien;
  final double bildHoehe;
  const MedienAnzeige(this.medien, {super.key, this.bildHoehe = 170});

  @override
  Widget build(BuildContext context) {
    if (medien.isEmpty) return const SizedBox.shrink();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final m in medien)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                switch (m.art) {
                  'bild' => _Bild(m, hoehe: bildHoehe),
                  'ton' => _Ton(m),
                  'video' => _Knopf(
                      symbol: Icons.play_circle,
                      text: m.videoTitel ?? "Video ansehen",
                      onPressed: () =>
                          videoOeffnen(context, VideoSeite(medium: m))),
                  'youtube' => Medien.youtubeErlaubt && Medien.youtubeIdOk(m.id)
                      ? _Knopf(
                          symbol: Icons.smart_display,
                          text: m.videoTitel ?? "Video ansehen",
                          onPressed: () =>
                              videoOeffnen(context, YoutubeSeite(medium: m)))
                      : const Text(
                          "Hier gibt es ein Video. Deine Eltern "
                          "können es im Eltern-Bereich freischalten.",
                          textAlign: TextAlign.center),
                  _ => const SizedBox.shrink(),
                },
                if (m.quelle.isNotEmpty) _Quelle(m.quelle),
              ],
            ),
          ),
      ],
    );
  }
}

class _Quelle extends StatelessWidget {
  final String text;
  const _Quelle(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 3),
        child: Text("Quelle: $text",
            textAlign: TextAlign.center,
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(fontSize: 11, fontStyle: FontStyle.italic)),
      );
}

class _Knopf extends StatelessWidget {
  final IconData symbol;
  final String text;
  final VoidCallback? onPressed;
  const _Knopf({required this.symbol, required this.text, this.onPressed});

  @override
  Widget build(BuildContext context) => FilledButton.tonalIcon(
        onPressed: onPressed,
        icon: Icon(symbol, size: 28),
        label: Text(text, style: const TextStyle(fontSize: 18)),
      );
}

class _Fehlt extends StatelessWidget {
  const _Fehlt();
  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.all(8),
        child: Text("(nicht geladen – ohne Internet oder Inhalte-Server?)",
            textAlign: TextAlign.center),
      );
}

class _Bild extends StatelessWidget {
  final Medium m;
  final double hoehe;
  const _Bild(this.m, {required this.hoehe});

  @override
  Widget build(BuildContext context) {
    // the browser preview: straight from the server
    final adresse = Medien.vorschauAdresse(m);
    if (adresse != null) {
      final bild = NetworkImage(adresse.toString());
      return GestureDetector(
        onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
                builder: (_) => BildSeite(bild: bild, quelle: m.quelle))),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image(
              image: bild,
              height: hoehe,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => const _Fehlt()),
        ),
      );
    }
    return FutureBuilder<File?>(
        future: Medien.datei(m),
        builder: (context, s) {
          if (s.connectionState != ConnectionState.done) {
            return SizedBox(
                height: hoehe,
                child: const Center(child: CircularProgressIndicator()));
          }
          final f = s.data;
          if (f == null) return const _Fehlt();
          return GestureDetector(
            onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) =>
                        BildSeite(bild: FileImage(f), quelle: m.quelle))),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.file(f, height: hoehe, fit: BoxFit.contain),
            ),
          );
        },
      );
  }
}

/// A picture in full screen; zoom with two fingers.
class BildSeite extends StatelessWidget {
  final ImageProvider bild;
  final String quelle;
  const BildSeite({super.key, required this.bild, required this.quelle});

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
            backgroundColor: Colors.black, foregroundColor: Colors.white),
        body: Column(
          children: [
            Expanded(
              child: InteractiveViewer(
                maxScale: 5,
                child: Center(child: Image(image: bild)),
              ),
            ),
            if (quelle.isNotEmpty)
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text("Quelle: $quelle",
                    style: const TextStyle(color: Colors.white70)),
              ),
          ],
        ),
      );
}

/// Plays a sound; video_player also plays m4a/mp3, so no extra package.
class _Ton extends StatefulWidget {
  final Medium m;
  const _Ton(this.m);

  @override
  State<_Ton> createState() => _TonState();
}

class _TonState extends State<_Ton> {
  VideoPlayerController? spieler;
  bool laedt = false;
  bool fehlt = false;

  @override
  void dispose() {
    spieler?.dispose();
    super.dispose();
  }

  Future<void> abspielen() async {
    final s = spieler;
    if (s != null) {
      if (s.value.isPlaying) {
        await s.pause();
      } else {
        await s.seekTo(Duration.zero);
        await s.play();
      }
      return;
    }
    setState(() => laedt = true);
    final adresse = Medien.vorschauAdresse(widget.m);
    final f = adresse == null ? await Medien.datei(widget.m) : null;
    if (adresse == null && f == null) {
      if (mounted) {
        setState(() {
          laedt = false;
          fehlt = true;
        });
      }
      return;
    }
    final neu = adresse != null
        ? VideoPlayerController.networkUrl(adresse)
        : VideoPlayerController.file(f!);
    try {
      await neu.initialize();
    } on Exception {
      if (adresse == null) rethrow; // in the app as before
      neu.dispose();
      if (mounted) {
        setState(() {
          laedt = false;
          fehlt = true;
        });
      }
      return;
    }
    neu.addListener(() {
      if (mounted) setState(() {});
    });
    if (!mounted) {
      neu.dispose();
      return;
    }
    setState(() {
      spieler = neu;
      laedt = false;
    });
    await neu.play();
  }

  @override
  Widget build(BuildContext context) {
    if (fehlt) return const _Fehlt();
    final spielt = spieler?.value.isPlaying ?? false;
    return _Knopf(
      symbol: laedt
          ? Icons.hourglass_top
          : (spielt ? Icons.stop_circle : Icons.headphones),
      text: spielt ? "Stopp" : "Anhören",
      onPressed: laedt ? null : abspielen,
    );
  }
}

/// A video of a list with the question of the card it hangs on.
class Erklaervideo {
  final Medium medium;

  /// Question of the card, without the mark " (Ergänzung)" at its end.
  final String frage;

  Erklaervideo(this.medium, String frage)
      : frage = frage.replaceAll(RegExp(r'\s*\(Ergänzung\)\s*$'), '').trim();

  /// Title from the source of the video, if it has one.
  String? get titel => medium.videoTitel;

  /// Name shown: the title, else "Erklärvideo".
  String get name => titel ?? 'Erklärvideo';
}

/// The explanation videos of a list, above its exercises: the rounds mix
/// the cards, so the video of the first card would come somewhere in the
/// middle. Each video once, in the order of the list; YouTube only when the
/// parents allowed it, else the known hint.
class ErklaervideoFeld extends StatelessWidget {
  final List<Erklaervideo> videos;
  const ErklaervideoFeld(this.videos, {super.key});

  /// The videos of [karten], in their order, each once, with the question
  /// of the card it hangs on.
  static List<Erklaervideo> ausKarten(List<Karte> karten) {
    final gesehen = <String>{};
    return [
      for (final k in karten)
        for (final m in k.videos)
          if (gesehen.add('${m.art}|${m.id}|${m.datei}|${m.server}'))
            Erklaervideo(m, k.frage)
    ];
  }

  @override
  Widget build(BuildContext context) {
    final erlaubt = [
      for (final v in videos)
        if (!v.medium.istYoutube ||
            (Medien.youtubeErlaubt && Medien.youtubeIdOk(v.medium.id)))
          v
    ];
    final mehrere = erlaubt.length > 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (mehrere)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text('Erklärvideos (${erlaubt.length})',
                style: Theme.of(context).textTheme.titleMedium),
          ),
        for (final v in erlaubt)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: FilledButton.tonal(
              style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  alignment: Alignment.centerLeft),
              onPressed: () => videoOeffnen(
                  context,
                  v.medium.istYoutube
                      ? YoutubeSeite(medium: v.medium)
                      : VideoSeite(medium: v.medium)),
              child: Row(children: [
                Icon(v.medium.istYoutube
                    ? Icons.smart_display
                    : Icons.play_circle),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                          !mehrere && v.titel == null
                              ? 'Erklärvideo ansehen'
                              : v.name,
                          style: const TextStyle(fontSize: 17)),
                      if (v.frage.isNotEmpty)
                        Text(v.frage,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13)),
                    ],
                  ),
                ),
              ]),
            ),
          ),
        if (erlaubt.length < videos.length)
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text(
                "Hier gibt es ein Video. Deine Eltern "
                "können es im Eltern-Bereich freischalten.",
                textAlign: TextAlign.center),
          ),
      ],
    );
  }
}

/// Opens a video page over the whole screen (not in a column).
Future<void> videoOeffnen(BuildContext context, Widget seite) =>
    Navigator.of(context).push(MaterialPageRoute<void>(
        settings: const RouteSettings(name: breitRoute), builder: (_) => seite));

/// The largest size with [seitenverhaeltnis] (width / height) that fits
/// into [platz].
Size videoGroesse(Size platz, double seitenverhaeltnis) {
  final v = seitenverhaeltnis > 0 ? seitenverhaeltnis : 16 / 9;
  final breit = Size(platz.width, platz.width / v);
  return breit.height <= platz.height
      ? breit
      : Size(platz.height * v, platz.height);
}

/// Frame of a video page: black, the picture as large as fits, no app bar
/// (back and "Vollbild" are buttons over the picture), the system bars
/// hidden while it is open, the source small at the bottom. "Vollbild"
/// turns the screen to landscape; leaving the page gives back the bars and
/// every orientation. Learning together at a tablet the video is the main
/// thing on the screen.
class VideoRahmen extends StatefulWidget {
  final Widget bild;
  final double seitenverhaeltnis;

  /// Under the picture (play controls).
  final List<Widget> unten;
  final String quelle;
  const VideoRahmen(
      {super.key,
      required this.bild,
      this.seitenverhaeltnis = 16 / 9,
      this.unten = const [],
      this.quelle = ''});

  @override
  State<VideoRahmen> createState() => _VideoRahmenState();
}

class _VideoRahmenState extends State<VideoRahmen> {
  bool quer = false;

  @override
  void initState() {
    super.initState();
    // the browser has no system bars to hide and cannot turn the screen
    if (!kIsWeb) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    }
  }

  @override
  void dispose() {
    if (!kIsWeb) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual,
          overlays: SystemUiOverlay.values);
      if (quer) SystemChrome.setPreferredOrientations(const []);
    }
    super.dispose();
  }

  void _vollbild() {
    setState(() => quer = !quer);
    SystemChrome.setPreferredOrientations(quer
        ? const [
            DeviceOrientation.landscapeLeft,
            DeviceOrientation.landscapeRight
          ]
        : const []);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            Column(
              children: [
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, c) => Center(
                      child: SizedBox.fromSize(
                        size: videoGroesse(c.biggest, widget.seitenverhaeltnis),
                        child: widget.bild,
                      ),
                    ),
                  ),
                ),
                ...widget.unten,
                if (widget.quelle.isNotEmpty)
                  SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 2, 12, 6),
                      child: Text("Quelle: ${widget.quelle}",
                          style: const TextStyle(
                              color: Colors.white60, fontSize: 11)),
                    ),
                  ),
              ],
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Row(
                  children: [
                    _RundKnopf(
                      symbol: Icons.arrow_back,
                      text: 'Zurück',
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                    const Spacer(),
                    if (!kIsWeb)
                      _RundKnopf(
                        symbol: quer ? Icons.fullscreen_exit : Icons.fullscreen,
                        text: quer ? 'Vollbild beenden' : 'Vollbild',
                        onPressed: _vollbild,
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
}

/// A round, half transparent button over a video.
class _RundKnopf extends StatelessWidget {
  final IconData symbol;
  final String text;
  final VoidCallback onPressed;
  const _RundKnopf(
      {required this.symbol, required this.text, required this.onPressed});

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: text,
        iconSize: 28,
        style: IconButton.styleFrom(
            backgroundColor: Colors.black54, foregroundColor: Colors.white),
        icon: Icon(symbol),
        onPressed: onPressed,
      );
}

/// A video from the package or from the own content server.
class VideoSeite extends StatefulWidget {
  final Medium medium;
  const VideoSeite({super.key, required this.medium});

  @override
  State<VideoSeite> createState() => _VideoSeiteState();
}

class _VideoSeiteState extends State<VideoSeite> {
  VideoPlayerController? spieler;
  String? fehler;

  // counted while it plays; watched from half its length
  final _zaehler = VideoZaehler.oeffnen();
  final _uhr = Nutzungsuhr(Nutzung.video, laeuft: false);
  Duration _weitest = Duration.zero;

  @override
  void initState() {
    super.initState();
    _starten();
  }

  void _abspielen() {
    final c = spieler;
    if (c == null) return;
    final v = c.value;
    if (v.position > _weitest) _weitest = v.position;
    if (v.isPlaying) {
      _uhr.start();
      Eingabe.jetzt(); // a video playing is no app lying unused
    } else {
      _uhr.stop();
    }
  }

  Future<void> _starten() async {
    final m = widget.medium;
    VideoPlayerController? c;
    final adresse = Medien.vorschauAdresse(m);
    if (adresse != null) {
      c = VideoPlayerController.networkUrl(adresse); // the preview: no header
    } else if (m.datei != null) {
      final f = await Medien.lokal(m);
      if (f != null) c = VideoPlayerController.file(f);
    } else {
      final q = await Medien.serverQuelle(m);
      if (q != null) {
        c = VideoPlayerController.networkUrl(q.$1, httpHeaders: q.$2);
      }
    }
    if (c == null) {
      if (mounted) setState(() => fehler = "Das Video ist nicht da.");
      return;
    }
    try {
      await c.initialize();
    } on Exception {
      c.dispose();
      if (mounted) {
        setState(() => fehler =
            "Das Video lädt nicht – ohne Internet oder Inhalte-Server?");
      }
      return;
    }
    c.addListener(() {
      _abspielen();
      if (mounted) setState(() {});
    });
    if (!mounted) {
      c.dispose();
      return;
    }
    setState(() => spieler = c);
    await c.play();
  }

  @override
  void dispose() {
    final dauer = spieler?.value.duration ?? Duration.zero;
    _uhr.ende().then((_) => _zaehler?.ende(
        sekunden: _uhr.sekunden,
        angesehen: dauer > Duration.zero && _weitest * 2 >= dauer));
    spieler?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = spieler;
    return VideoRahmen(
      seitenverhaeltnis: c?.value.aspectRatio ?? 16 / 9,
      quelle: widget.medium.quelle,
      bild: Center(
        child: fehler != null
            ? Text(fehler!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white))
            : c == null
                ? const CircularProgressIndicator()
                : GestureDetector(
                    onTap: () => c.value.isPlaying ? c.pause() : c.play(),
                    child: VideoPlayer(c),
                  ),
      ),
      unten: [
        if (c != null)
          Row(
            children: [
              IconButton(
                iconSize: 40,
                color: Colors.white,
                tooltip: c.value.isPlaying ? 'Pause' : 'Abspielen',
                icon: Icon(
                    c.value.isPlaying ? Icons.pause_circle : Icons.play_circle),
                onPressed: () => c.value.isPlaying ? c.pause() : c.play(),
              ),
              Expanded(
                child: VideoProgressIndicator(c,
                    allowScrubbing: true,
                    padding: const EdgeInsets.fromLTRB(4, 12, 16, 12)),
              ),
            ],
          ),
      ],
    );
  }
}

/// A YouTube video in a closed view: only the player, no links out of the
/// app, no other videos.
class YoutubeSeite extends StatefulWidget {
  final Medium medium;
  const YoutubeSeite({super.key, required this.medium});

  @override
  State<YoutubeSeite> createState() => _YoutubeSeiteState();
}

class _YoutubeSeiteState extends State<YoutubeSeite> {
  // the browser has no web view: there the player is an iframe in the page
  WebViewController? web;

  // the length is unknown: counted while open, watched after a minute
  final _zaehler = VideoZaehler.oeffnen();
  final _uhr = Nutzungsuhr(Nutzung.video);

  @override
  void dispose() {
    _uhr.ende().then((_) => _zaehler?.ende(
        sekunden: _uhr.sekunden, angesehen: _uhr.sekunden >= 60));
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    if (kIsWeb) return;
    web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.black)
      ..setNavigationDelegate(NavigationDelegate(
        onNavigationRequest: (r) {
          if (Medien.youtubeErlaubtAdresse(r.url, hauptseite: r.isMainFrame)) {
            return NavigationDecision.navigate;
          }
          if (Medien.youtubeLinkAngetippt(r.url, hauptseite: r.isMainFrame)) {
            _linkHinweis();
          }
          return NavigationDecision.prevent;
        },
      ))
      ..loadHtmlString(Medien.youtubeHtml(widget.medium.id!),
          baseUrl: '${Medien.youtubeBasis}/');
    // Android: the full-screen button of the player shows its own view;
    // without these callbacks it does nothing
    final p = web!.platform;
    if (p is AndroidWebViewController) {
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
    }
  }

  MaterialPageRoute<void>? _vollbild;

  /// A tap can bring several blocked requests (a redirect, the app link
  /// after the web one): one hint per tap.
  DateTime? _hinweisZuletzt;

  void _linkHinweis() {
    final jetzt = DateTime.now();
    final zuletzt = _hinweisZuletzt;
    if (!mounted ||
        (zuletzt != null &&
            jetzt.difference(zuletzt) < const Duration(seconds: 3))) {
      return;
    }
    _hinweisZuletzt = jetzt;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text(Medien.youtubeLinkHinweis)));
  }

  @override
  Widget build(BuildContext context) => VideoRahmen(
        quelle: widget.medium.quelle,
        bild: web == null
            ? youtubeRahmen(widget.medium.id!)
            : WebViewWidget(controller: web!),
      );
}

/// The full-screen view of a player in a web view (Android). Back closes
/// it, and the player is told so.
class WebVollbild extends StatelessWidget {
  final Widget ansicht;
  final void Function() versteckt;
  const WebVollbild(this.ansicht, this.versteckt, {super.key});

  @override
  Widget build(BuildContext context) => PopScope(
        onPopInvokedWithResult: (geschlossen, _) {
          if (geschlossen) versteckt();
        },
        child: ColoredBox(color: Colors.black, child: ansicht),
      );
}

/// Opens a worksheet: in the app in [PdfSeite]; in the browser preview as
/// the file of the server in a new tab (no viewer in the page).
Future<void> arbeitsblattOeffnen(BuildContext context, Medium blatt) async {
  final adresse = Medien.vorschauAdresse(blatt);
  if (adresse != null) {
    await launchUrl(adresse, webOnlyWindowName: '_blank');
    return;
  }
  await Navigator.of(context)
      .push(MaterialPageRoute(builder: (_) => PdfSeite(medium: blatt)));
}

/// A worksheet (PDF from the own content server), scrollable and zoomable,
/// inside the app.
class PdfSeite extends StatefulWidget {
  final Medium medium;
  const PdfSeite({super.key, required this.medium});

  @override
  State<PdfSeite> createState() => _PdfSeiteState();
}

class _PdfSeiteState extends State<PdfSeite> {
  File? datei;
  bool fehlt = false;

  @override
  void initState() {
    super.initState();
    Medien.serverDatei(widget.medium).then((f) {
      if (mounted) {
        setState(() {
          datei = f;
          fehlt = f == null;
        });
      }
    });
  }

  /// Save, print or send the worksheet (share sheet: print, files, …).
  Future<void> teilen() async {
    final f = datei;
    if (f == null) return;
    // iPad needs an anchor for the share sheet
    final box = context.findRenderObject() as RenderBox?;
    await Share.shareXFiles(
      [XFile(f.path, mimeType: 'application/pdf')],
      subject: widget.medium.titel,
      sharePositionOrigin:
          box == null ? null : box.localToGlobal(Offset.zero) & box.size,
    );
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.medium;
    return Scaffold(
      appBar: AppBar(
        title: Text(m.titel.isEmpty ? "Arbeitsblatt" : m.titel),
        actions: [
          if (datei != null)
            IconButton(
              tooltip: "Drucken / Speichern",
              icon: const Icon(Icons.print),
              onPressed: teilen,
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: fehlt
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                          "Das Arbeitsblatt lädt nicht – ohne Internet oder "
                          "Inhalte-Server?",
                          textAlign: TextAlign.center),
                    ),
                  )
                : datei == null
                    ? const Center(child: CircularProgressIndicator())
                    : PdfViewer.file(datei!.path),
          ),
          if (m.quelle.isNotEmpty) _Quelle(m.quelle),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}
