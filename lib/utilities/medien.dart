import 'dart:convert';
import 'dart:io';

import 'package:heftpilot/utilities/inhalte.dart';
import 'package:heftpilot/vorschau/vorschau.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Pictures, sounds and videos on a card. They are fixed when the content is
/// written (class repo, `B:`/`T:`/`V:` lines); the app only shows what the
/// list brings along:
/// - `datei`: a file from the package ZIP, kept on the device
/// - `server`: a file on the own content server (same login as the packages)
/// - `id`: a YouTube video, played in a closed view without links – only
///   when the parents allowed it
class Medium {
  final String art; // bild, ton, video, youtube
  final String? datei;
  final String? server;
  final String? id;
  final String quelle;

  /// Title of a worksheet (art "pdf").
  final String titel;

  const Medium(
      {required this.art,
      this.datei,
      this.server,
      this.id,
      this.quelle = '',
      this.titel = ''});

  factory Medium.fromJson(Map<String, dynamic> j) => Medium(
        art: j['art'] as String? ?? '',
        datei: j['datei'] as String?,
        server: j['server'] as String?,
        id: j['id'] as String?,
        quelle: j['quelle'] as String? ?? '',
        titel: j['titel'] as String? ?? '',
      );

  bool get istYoutube => art == 'youtube';

  /// Title of a video: the part of its source after the second comma
  /// ("YouTube, <channel>, <title>"); null when the source has none.
  String? get videoTitel {
    final teile = quelle.split(',');
    if (teile.length < 3) return null;
    final t = teile.skip(2).join(',').trim();
    return t.isEmpty ? null : t;
  }
}

class Medien {
  static const _youtubeKey = 'youtube_erlaubt';

  /// Parents' switch; off by default.
  static bool youtubeErlaubt = false;

  static Future<void> laden() async {
    final prefs = await SharedPreferences.getInstance();
    youtubeErlaubt = prefs.getBool(_youtubeKey) ?? false;
  }

  static Future<void> youtubeSetzen(bool wert) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_youtubeKey, wert);
    youtubeErlaubt = wert;
  }

  /// Media of one side ("vorne"/"hinten") from the stored JSON of a word.
  static List<Medium> seite(String? json, String seite) {
    if (json == null || json.isEmpty) return const [];
    try {
      final daten = jsonDecode(json) as Map<String, dynamic>;
      return ((daten[seite] as List?) ?? [])
          .map((m) => Medium.fromJson(Map<String, dynamic>.from(m as Map)))
          .where((m) => m.art.isNotEmpty)
          .toList();
    } on FormatException {
      return const [];
    }
  }

  /// Worksheets of a list (PDF, only on the content server, never in the
  /// package – the rights are checked before upload).
  static List<Medium> arbeitsblaetter(String? json) {
    if (json == null || json.isEmpty) return const [];
    try {
      return (jsonDecode(json) as List)
          .map((m) => Map<String, dynamic>.from(m as Map))
          .where((m) => (m['server'] as String? ?? '').endsWith('.pdf'))
          .map((m) => Medium.fromJson({...m, 'art': 'pdf'}))
          .toList();
    } on FormatException {
      return const [];
    }
  }

  /// Only file names below medien/ – nothing from outside the package.
  static bool dateiPfadOk(String pfad) =>
      RegExp(r'^medien/[A-Za-z0-9_.\-/]+$').hasMatch(pfad) &&
      !pfad.contains('..');

  /// Where package media are kept: <documents>/heftpilot_medien/<fach>/…
  static Future<Directory> ordner() async {
    final docs = await getApplicationDocumentsDirectory();
    return Directory('${docs.path}/heftpilot_medien');
  }

  static Future<File?> lokal(Medium m) async {
    final d = m.datei;
    if (d == null || !dateiPfadOk(d)) return null;
    final f = File('${(await ordner()).path}/${d.substring('medien/'.length)}');
    return await f.exists() ? f : null;
  }

  /// Copies the `medien/` folder of an unpacked ZIP into the app.
  static Future<void> ausZipUebernehmen(Directory entpackt) async {
    final quelle = Directory('${entpackt.path}/medien');
    if (!await quelle.exists()) return;
    final ziel = await ordner();
    await for (final e in quelle.list(recursive: true)) {
      if (e is! File) continue;
      final rel = e.path
          .substring(quelle.path.length + 1)
          .replaceAll(Platform.pathSeparator, '/');
      if (!dateiPfadOk('medien/$rel')) continue;
      final f = File('${ziel.path}/$rel');
      await f.parent.create(recursive: true);
      await e.copy(f.path);
    }
  }

  /// The browser preview: where the server shows the medium – a file of the
  /// package as `datei/<pfad>`, one of the content server as
  /// `medien/<pfad>`, both under the base of the preview (login cookie, no
  /// header). Null outside the preview or for a path that is not allowed.
  static Uri? vorschauAdresse(Medium m, {Vorschau? vorschau, Uri? seite}) {
    final v = vorschau ?? Vorschau.aktuell;
    if (v == null || !v.gueltig) return null;
    final basis = (seite ?? Uri.base).resolve(v.basis);
    final d = m.datei;
    if (d != null) return dateiPfadOk(d) ? basis.resolve('datei/$d') : null;
    final s = m.server;
    if (s == null || !_serverPfad.hasMatch(s) || s.contains('..')) return null;
    return basis.resolve('medien/$s');
  }

  static final _serverPfad = RegExp(r'^[a-z0-9][a-z0-9/_.\-]*$');

  /// Address and login for a file on the content server, or null when no
  /// server is set up or the path is not allowed.
  static Future<(Uri, Map<String, String>)?> serverQuelle(Medium m) async {
    final s = m.server;
    if (s == null || !_serverPfad.hasMatch(s) || s.contains('..')) {
      return null;
    }
    final z = await Inhalte.zugang();
    if (z == null) return null;
    return (Uri.parse('${z.basis}medien/$s'), z.kopf);
  }

  /// Pictures and sounds from the server are fetched once and kept in the
  /// temporary folder; videos are streamed instead.
  static Future<File?> serverDatei(Medium m) async {
    final q = await serverQuelle(m);
    if (q == null) return null;
    final tmp = await getTemporaryDirectory();
    final f = File('${tmp.path}/heftpilot_server/${m.server}');
    if (await f.exists()) return f;
    try {
      final antwort = await Inhalte.client
          .get(q.$1, headers: q.$2)
          .timeout(const Duration(seconds: 60));
      if (antwort.statusCode != 200) return null;
      await f.parent.create(recursive: true);
      await f.writeAsBytes(antwort.bodyBytes);
      return f;
    } on Exception {
      return null;
    }
  }

  /// File for a picture or sound, wherever it lives.
  static Future<File?> datei(Medium m) async =>
      m.datei != null ? lokal(m) : serverDatei(m);

  // ---------------------------------------------------------------- YouTube

  static final _youtubeId = RegExp(r'^[A-Za-z0-9_\-]{11}$');

  static bool youtubeIdOk(String? id) => id != null && _youtubeId.hasMatch(id);

  /// The embedded player: no related videos, plays in place.
  static String youtubeEinbettung(String id) =>
      'https://www.youtube-nocookie.com/embed/$id?rel=0&playsinline=1&modestbranding=1';

  /// The page shown in the closed view: only the player, no related videos.
  static String youtubeHtml(String id) => '''<!doctype html>
<html><head><meta name="viewport" content="width=device-width, initial-scale=1">
<style>html,body{margin:0;height:100%;background:#000}
iframe{border:0;width:100%;height:100%}</style></head>
<body><iframe src="${youtubeEinbettung(id)}"
referrerpolicy="strict-origin-when-cross-origin"
allow="autoplay; encrypted-media; picture-in-picture" allowfullscreen></iframe>
</body></html>''';

  /// Origin of that page; YouTube asks apps to send their app id here.
  static const youtubeBasis = 'https://de.mistit.heftpilot';

  /// The closed view stays on the player: the page itself and the embedded
  /// player may load, everything else (YouTube logo, "watch on YouTube",
  /// other videos, ads) is blocked.
  static bool youtubeErlaubtAdresse(String url, {required bool hauptseite}) {
    if (url == 'about:blank' || url.startsWith('$youtubeBasis/')) return true;
    if (url == youtubeBasis) return true;
    if (hauptseite) return false;
    final u = Uri.tryParse(url);
    if (u == null || u.scheme != 'https') return false;
    return (u.host == 'www.youtube-nocookie.com' ||
            u.host == 'www.youtube.com') &&
        u.path.startsWith('/embed/');
  }

  /// A blocked request that the child started by tapping a link of the
  /// player (logo, title, "watch on YouTube", another video): it opens the
  /// whole page, also a link with target="_blank" (the web view loads it in
  /// itself). What the player loads by itself in frames (ads, its own
  /// pages) is no link of the child. YouTube's policies forbid blocking
  /// player features silently (III.I.4, III.I.6), so such a tap gets a
  /// hint; it still does not open (no free surfing in the app).
  static bool youtubeLinkAngetippt(String url, {required bool hauptseite}) {
    if (!hauptseite || youtubeErlaubtAdresse(url, hauptseite: true)) {
      return false;
    }
    final schema = Uri.tryParse(url)?.scheme ?? '';
    return const ['https', 'http', 'intent', 'vnd.youtube', 'youtube']
        .contains(schema);
  }

  /// The hint for such a tap.
  static const youtubeLinkHinweis =
      'Links aus dem Video öffnen sich nicht in Heftpilot – das Video läuft '
      'hier weiter.';
}
