/// Connecting a device to the class without typing address, user and
/// password: the parents show a QR code in their account on the website, the
/// child's phone scans it (or opens the link of the same page) and gets an
/// access of its own. The code is valid once and for ten minutes.
class VerbindenCode {
  /// `https://host[:port]`, without a path.
  final Uri server;
  final String code;
  const VerbindenCode(this.server, this.code);

  /// Where the code is handed in.
  Uri get adresse => server.replace(path: '/konto/verbinden');

  @override
  bool operator ==(Object other) =>
      other is VerbindenCode && other.server == server && other.code == code;

  @override
  int get hashCode => Object.hash(server, code);
}

/// The server's answer to a valid code: the access of this device.
class VerbundenAntwort {
  final String server;
  final String klasse;
  final String benutzer;
  final String passwort;
  final String geraet;
  const VerbundenAntwort(
      this.server, this.klasse, this.benutzer, this.passwort, this.geraet);

  /// Null if a field is missing or of the wrong type.
  static VerbundenAntwort? ausJson(Object? json) {
    if (json is! Map) return null;
    String? text(String feld) {
      final w = json[feld];
      return w is String && w.isNotEmpty ? w : null;
    }

    final server = text('server');
    final benutzer = text('benutzer');
    final passwort = text('passwort');
    if (server == null || benutzer == null || passwort == null) return null;
    final klasse = json['klasse'];
    final geraet = json['geraet'];
    return VerbundenAntwort(server, klasse is String ? klasse : '', benutzer,
        passwort, geraet is String ? geraet : '');
  }
}

final _codeMuster = RegExp(r'^[A-Za-z0-9_-]{16,64}$');

/// Origin of an https address (no user info, a host); null otherwise.
Uri? _httpsServer(Uri uri) {
  if (uri.scheme != 'https' || uri.host.isEmpty || uri.userInfo.isNotEmpty) {
    return null;
  }
  return Uri(
      scheme: 'https', host: uri.host, port: uri.hasPort ? uri.port : null);
}

/// The text of a scanned QR code: `https://<host>/konto/verbinden/<code>`.
/// Null for everything else.
VerbindenCode? verbindenAusQr(String text) {
  final uri = Uri.tryParse(text.trim());
  if (uri == null) return null;
  final server = _httpsServer(uri);
  if (server == null) return null;
  final teile = [...uri.pathSegments];
  if (teile.length == 4 && teile.last.isEmpty) teile.removeLast();
  if (teile.length != 3 || teile[0] != 'konto' || teile[1] != 'verbinden') {
    return null;
  }
  if (!_codeMuster.hasMatch(teile[2])) return null;
  return VerbindenCode(server, teile[2]);
}

/// The link `heftpilot://konto?weiter=<path>` (from a mail of the server, by
/// way of a page of the website): the parents' area opens the account at
/// that page, e.g. `entwuerfe/<id>` to approve a draft. [weiter] is relative
/// to the account's start page; the page stays on the account's own site
/// (no address, no `..`, no leading slash). Null for everything else.
String? kontoWeiterAusLink(Uri uri) {
  if (uri.scheme != 'heftpilot' || uri.host != 'konto') return null;
  final weiter = uri.queryParameters['weiter']?.trim();
  if (weiter == null || weiter.isEmpty || weiter.length > 300) return null;
  if (weiter.startsWith('/') || weiter.contains('\\')) return null;
  final ziel = Uri.tryParse(weiter);
  if (ziel == null || ziel.hasScheme || ziel.hasAuthority) return null;
  if (ziel.pathSegments.any((s) => s == '..' || s == '.')) return null;
  return weiter;
}

/// The link of the app: `heftpilot://verbinden?server=https://<host>&code=<code>`.
/// Only an https server is accepted. Null for everything else.
VerbindenCode? verbindenAusLink(Uri uri) {
  // the web link of the account page (universal link / app link)
  if (uri.scheme == 'https') return verbindenAusQr(uri.toString());
  if (uri.scheme != 'heftpilot' || uri.host != 'verbinden') return null;
  final adresse = uri.queryParameters['server'];
  final code = uri.queryParameters['code'];
  if (adresse == null || code == null || !_codeMuster.hasMatch(code)) {
    return null;
  }
  final server = Uri.tryParse(adresse.trim());
  final ursprung = server == null ? null : _httpsServer(server);
  if (ursprung == null) return null;
  return VerbindenCode(ursprung, code);
}

/// The start code of a WhatsApp link (`https://<host>/konto/start/<code>`):
/// not a connect code yet. The server makes a connect code of it when the
/// app asks at [appAdresse]; the start code is used once and valid for two
/// hours.
class StartCode {
  final Uri server;
  final String code;
  const StartCode(this.server, this.code);

  /// Where the app asks for a connect code of its own (answers with a
  /// redirect to `heftpilot://verbinden?…`).
  Uri get appAdresse => server.replace(path: '/konto/start/$code/app');

  @override
  bool operator ==(Object other) =>
      other is StartCode && other.server == server && other.code == code;

  @override
  int get hashCode => Object.hash(server, code);
}

/// `https://<host>/konto/start/<code>`; null for everything else.
StartCode? startAusLink(Uri uri) {
  final server = _httpsServer(uri);
  if (server == null) return null;
  final teile = [...uri.pathSegments];
  if (teile.length == 4 && teile.last.isEmpty) teile.removeLast();
  if (teile.length != 3 || teile[0] != 'konto' || teile[1] != 'start') {
    return null;
  }
  if (!_codeMuster.hasMatch(teile[2])) return null;
  return StartCode(server, teile[2]);
}

/// The text the landing page of heftpilot.de copies before it sends the
/// person to the store: `heftpilot-code:<code>` (the start code of the
/// link). Anything else in the clipboard is none of our business: null.
StartCode? startAusZwischenablage(String? text) {
  final t = text?.trim() ?? '';
  const kopf = 'heftpilot-code:';
  if (!t.startsWith(kopf)) return null;
  final code = t.substring(kopf.length);
  if (!_codeMuster.hasMatch(code)) return null;
  return StartCode(Uri.parse('https://www.heftpilot.de'), code);
}

/// The chat with Heftpilot on WhatsApp (the number of the instance, digits
/// only); the first word opens the menu on the server.
String whatsappAdresse(String nummer) => 'https://wa.me/$nummer?text=HALLO';
