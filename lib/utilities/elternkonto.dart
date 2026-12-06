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
}
