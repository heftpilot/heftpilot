import 'dart:convert';

import 'package:heftpilot/utilities/demo.dart';
import 'package:heftpilot/utilities/inhalte.dart';
import 'package:heftpilot/utilities/probe.dart';
import 'package:heftpilot/utilities/verbinden.dart';

/// Where a link of the account opens.
enum KontoZiel {
  /// In the web view.
  app,

  /// In the system browser or the mail app (other sites, downloads, mail).
  aussen,

  /// A link `heftpilot://verbinden?…` of the account: the app connects with
  /// its code itself (like after a QR scan).
  verbinden,

  /// A link `heftpilot://probe?…` of a draft: the app loads the draft and
  /// lets a moderator try it out.
  probe,

  /// A file of the account to hand on (photo, PDF): the web view fetches it
  /// with its own session and the app opens the share sheet. The system
  /// browser would not be signed in.
  teilen,

  /// Nowhere (schemes that only make sense to other apps).
  nichts,

  /// Nowhere (schemes that only make sense to other apps).
}

/// The parents' account of the content server, shown in the parents' area
/// in a web view: what may open there and what goes to the system browser.
class Elternkonto {
  /// The account when no class is set up yet: there the parents get the QR
  /// code to connect.
  static const standardAdresse = 'https://www.heftpilot.de/konto/';

  /// Added to the user agent so the server can tell the app's web view
  /// from a browser (and hide what does not fit there).
  static const kennungName = 'HeftpilotApp';

  /// The user agent of the web view with the app's mark at the end.
  static String kennung(String? bisher, String version) =>
      '${bisher ?? ''} $kennungName/$version'.trim();

  /// Path segments and endings of files the server hands out for saving.
  /// The web view saves nothing, so these go to the system browser.
  static const _downloadTeile = {'datei', 'herunterladen'};
  static const _downloadEndungen = ['.pdf', '.zip', '.md'];

  /// Whether [url] is a file to save rather than a page.
  static bool istDownload(Uri url) {
    if (url.pathSegments.any(_downloadTeile.contains)) return true;
    final pfad = url.path.toLowerCase();
    return _downloadEndungen.any(pfad.endsWith);
  }

  /// The entry that signs the app in at the account without asking for a
  /// mail address: `<konto>/app-anmelden?klasse=<kennung>`, opened with the
  /// app's own access in the header. Only for a real class (not the demo,
  /// which has no person behind it) and only on the server the access
  /// belongs to; null otherwise (the normal sign-in page then opens).
  static Uri? anmeldeAdresse(ServerZugang? z, Uri start) {
    if (z == null || Demo.istDemo(z) || z.klasse.isEmpty) return null;
    final eigener = Uri.tryParse(z.basis);
    if (eigener == null ||
        start.scheme != 'https' ||
        eigener.scheme != start.scheme ||
        eigener.host != start.host ||
        eigener.port != start.port) {
      return null;
    }
    return start
        .resolve('app-anmelden')
        .replace(queryParameters: {'klasse': z.klasse});
  }

  /// The access the account is opened with: the one of the active class;
  /// while the demo class is active (no person behind it) the first real
  /// class of [alle] on the same server, so the parents still get to their
  /// account. Otherwise [aktiv].
  static ServerZugang? kontoZugang(
      ServerZugang? aktiv, Iterable<ServerZugang> alle) {
    if (aktiv == null || !Demo.istDemo(aktiv)) return aktiv;
    final host = Uri.tryParse(aktiv.adresse.trim())?.host;
    for (final z in alle) {
      if (!Demo.istDemo(z) && Uri.tryParse(z.adresse.trim())?.host == host) {
        return z;
      }
    }
    return aktiv;
  }

  /// Whether [url] is a file the account offers for sharing:
  /// `…/bearbeiten/fotos.pdf` (the photos of an entry as one PDF) or
  /// `…/scans/<id>/datei` (one photo or PDF).
  static bool istTeilbar(Uri url) {
    final p = url.pathSegments.where((t) => t.isNotEmpty).toList();
    if (p.length >= 2 &&
        p[p.length - 2] == 'bearbeiten' &&
        p.last == 'fotos.pdf') {
      return true;
    }
    return p.length >= 3 && p[p.length - 3] == 'scans' && p.last == 'datei';
  }

  /// A name for the shared file from the `Content-Disposition` header (the
  /// `filename*=UTF-8''…` form first), cleaned of folders; else a name from
  /// the type.
  static String dateiName(String? kopf, String? typ) {
    var name = '';
    final h = kopf ?? '';
    final erweitert = RegExp(r"filename\*\s*=\s*[^']*'[^']*'([^;]+)",
            caseSensitive: false)
        .firstMatch(h);
    final einfach = RegExp(r'filename\s*=\s*"?([^";]+)"?', caseSensitive: false)
        .firstMatch(h);
    try {
      if (erweitert != null) {
        name = Uri.decodeComponent(erweitert.group(1)!.trim());
      } else if (einfach != null) {
        name = einfach.group(1)!.trim();
      }
    } on Object {
      name = '';
    }
    name = name
        .split(RegExp(r'[\\/]'))
        .last
        .replaceAll(RegExp(r'[\x00-\x1f]'), '');
    if (name.isNotEmpty) return name;
    final t = (typ ?? '').toLowerCase();
    final ende = t.contains('pdf')
        ? 'pdf'
        : t.contains('png')
            ? 'png'
            : t.contains('webp')
                ? 'webp'
                : 'jpg';
    return 'heftseite.$ende';
  }

  /// Where [url] opens, for the account at [start]. Only pages of the
  /// account's own site (same https host and port) stay in the app; frames
  /// inside such a page (an embedded video) may load what they need.
  static KontoZiel ziel(String url, {required Uri start, required bool hauptseite}) {
    final uri = Uri.tryParse(url);
    if (uri == null) return KontoZiel.nichts;
    if (!hauptseite) {
      return const ['https', 'about', 'data', 'blob'].contains(uri.scheme)
          ? KontoZiel.app
          : KontoZiel.nichts;
    }
    switch (uri.scheme) {
      case 'https':
        final eigene = uri.host == start.host && uri.port == start.port;
        if (eigene && istTeilbar(uri)) return KontoZiel.teilen;
        return eigene && !istDownload(uri) ? KontoZiel.app : KontoZiel.aussen;
      case 'http':
      case 'mailto':
        return KontoZiel.aussen;
      case 'heftpilot':
        if (verbindenAusLink(uri) != null) return KontoZiel.verbinden;
        return probeAusLink(uri) != null ? KontoZiel.probe : KontoZiel.nichts;
      default:
        return KontoZiel.nichts;
    }
  }

  /// MIME types for the system's file picker from the `accept` of an
  /// `<input type=file>` (types or endings); everything if it says nothing.
  static List<String> dateiTypen(List<String> accept) {
    const endungen = {
      'pdf': 'application/pdf',
      'jpg': 'image/jpeg',
      'jpeg': 'image/jpeg',
      'png': 'image/png',
      'heic': 'image/heic',
      'webp': 'image/webp',
    };
    final typen = <String>{};
    for (final eintrag in accept.expand((a) => a.split(','))) {
      final a = eintrag.trim().toLowerCase();
      if (a.isEmpty) continue;
      if (a.contains('/')) {
        typen.add(a);
      } else {
        final typ = endungen[a.replaceFirst('.', '')];
        if (typ != null) typen.add(typ);
      }
    }
    return typen.isEmpty ? const ['*/*'] : typen.toList();
  }

  /// Whether the picker should offer the camera: the page accepts images.
  static bool fotoMoeglich(List<String> typen) =>
      typen.any((t) => t == '*/*' || t.startsWith('image/'));

  // ------------------------------------------------- last page of the account

  /// How long the account reopens on the page the parents were last on;
  /// after that it starts on its overview again.
  static const stelleGueltig = Duration(hours: 12);

  /// Path segments of the account that are never reopened by themselves:
  /// signing in and out, confirmations, one-time links (tokens), connecting
  /// a device or an AI program, uploads and leaving or deleting.
  static const _nichtMerken = {
    'anmelden',
    'app-anmelden',
    'app-oeffnen',
    'abmelden',
    'login',
    'logout',
    'bestaetigen',
    'pruefung',
    'link',
    'einladung',
    'warteliste',
    'verbinden',
    'ki-verbinden',
    'mcp',
    'hochladen',
    'loeschen',
    'entfernen',
    'austreten',
    'danke',
    'app-vorschau',
    'vorschau',
    'bild',
    'medium',
    'medien',
    'pakete',
  };

  /// One-off parameters of a page's address: the message after an action
  /// (`ok`, `fehler`) and the old values for "rückgängig" (`r_art`, `r_…`).
  static bool _einmalig(String name) =>
      name == 'ok' || name == 'fehler' || name.startsWith('r_');

  /// The key under which the last page of the account at [start] is kept,
  /// for the access [z] (another server or class keeps its own).
  static String stelleSchluessel(Uri start, ServerZugang? z) {
    final basis = Uri(
        scheme: start.scheme,
        host: start.host,
        port: start.port,
        path: start.path);
    return 'konto_stelle|$basis|${z?.adresse ?? ''}|${z?.benutzer ?? ''}';
  }

  /// [url] as it may be reopened later, or null if it is no page to come
  /// back to: only pages that open in the web view, on the account's own
  /// site and under its start ([start]), no sign-in, confirmation, token,
  /// download or other file. One-off message parameters are dropped; the
  /// rest of the query and the anchor (`#zeile-…`) stay.
  static Uri? merkbar(Uri url, Uri start) {
    if (url.scheme != 'https' || !url.hasAuthority) return null;
    if (ziel('$url', start: start, hauptseite: true) != KontoZiel.app) {
      return null;
    }
    final basis = start.path.endsWith('/') ? start.path : '${start.path}/';
    if (!'${url.path}/'.startsWith(basis)) return null;
    final teile = url.pathSegments.where((t) => t.isNotEmpty).toList();
    if (teile.any(_nichtMerken.contains)) return null;
    // a file (script, picture, archive) rather than a page
    if (teile.isNotEmpty &&
        teile.last.contains('.') &&
        !teile.last.toLowerCase().endsWith('.html')) {
      return null;
    }
    final query = <String, List<String>>{
      for (final e in url.queryParametersAll.entries)
        if (!_einmalig(e.key)) e.key: e.value,
    };
    return Uri(
      scheme: url.scheme,
      host: url.host,
      port: url.port,
      path: url.path,
      queryParameters: query.isEmpty ? null : query,
      fragment: url.fragment.isEmpty ? null : url.fragment,
    );
  }

  /// Whether [a] and [b] are the same page (the anchor does not count).
  static bool gleicheSeite(Uri a, Uri b) =>
      a.host == b.host && a.port == b.port && a.path == b.path;

  /// The remembered page [s] if it may still be reopened: not older than
  /// [stelleGueltig] at [jetzt] and still a page to come back to (cleaned
  /// again); null otherwise.
  static KontoStelle? gueltigeStelle(KontoStelle? s,
      {required Uri start, required DateTime jetzt}) {
    if (s == null) return null;
    final alter = jetzt.difference(s.zeit);
    if (alter.isNegative || alter > stelleGueltig) return null;
    final adresse = merkbar(s.adresse, start);
    return adresse == null
        ? null
        : KontoStelle(adresse, scrollY: s.scrollY, zeit: s.zeit);
  }

  /// The first page the account opens on: [weiter] (relative to [start], a
  /// link from the app) wins; else the remembered page [gemerkt] while it
  /// is valid, with its scroll position; null: the start page.
  static ({Uri adresse, double? scrollY})? ersteSeite(
      {required Uri start,
      String? weiter,
      KontoStelle? gemerkt,
      required DateTime jetzt}) {
    if (weiter != null) return (adresse: start.resolve(weiter), scrollY: null);
    final s = gueltigeStelle(gemerkt, start: start, jetzt: jetzt);
    return s == null ? null : (adresse: s.adresse, scrollY: s.scrollY);
  }
}

/// The page of the account the parents were last on, with how far it was
/// scrolled and when (kept in the settings, see [Elternkonto.stelleSchluessel]).
class KontoStelle {
  final Uri adresse;

  /// `window.scrollY` of the page; 0: its top.
  final double scrollY;
  final DateTime zeit;

  const KontoStelle(this.adresse, {this.scrollY = 0, required this.zeit});

  String toJson() => jsonEncode({
        'adresse': '$adresse',
        'y': scrollY,
        'zeit': zeit.millisecondsSinceEpoch,
      });

  /// Null for anything that is not a stored page (old or broken value).
  static KontoStelle? fromJson(String? text) {
    if (text == null) return null;
    try {
      final j = jsonDecode(text) as Map<String, dynamic>;
      final adresse = Uri.parse(j['adresse'] as String);
      return KontoStelle(adresse,
          scrollY: (j['y'] as num?)?.toDouble() ?? 0,
          zeit: DateTime.fromMillisecondsSinceEpoch(j['zeit'] as int));
    } on Object {
      return null;
    }
  }
}
