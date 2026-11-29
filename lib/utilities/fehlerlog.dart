import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

/// Errors the app did not catch itself, kept in a small file on the device.
/// Nothing leaves the device by itself: the parents can look at the report
/// and send it on with "Problem melden" (Eltern-Bereich).
///
/// An entry holds the time, the kind, the error text and the top of the stack
/// – no contents, no names, no class.
class Fehlerlog {
  /// Kept: the last entries, at most this many characters of the file.
  static const maxZeichen = 40000;
  static const maxProEintrag = 2500;
  static const _kopf = '--- ';

  static String? _zuletzt;

  /// Replaceable in tests.
  static DateTime Function() jetzt = DateTime.now;

  /// Catches what Flutter and the platform report as uncaught. Called once
  /// from `main`.
  static void installieren() {
    final alt = FlutterError.onError;
    FlutterError.onError = (details) {
      eintragen(details.exception, details.stack, quelle: 'flutter');
      (alt ?? FlutterError.presentError)(details);
    };
    PlatformDispatcher.instance.onError = (fehler, stack) {
      eintragen(fehler, stack, quelle: 'plattform');
      return true; // handled: the app goes on
    };
  }

  static Future<File> _datei() async {
    final ordner = await getApplicationDocumentsDirectory();
    return File('${ordner.path}/fehlerlog.txt');
  }

  /// Writes one after the other: two errors in quick succession must not
  /// overwrite each other (read, append, write).
  static Future<void> _warte = Future<void>.value();

  /// Writes an entry. Never throws: a broken log must not make things worse.
  static Future<void> eintragen(Object fehler, StackTrace? stack,
      {String quelle = 'app'}) {
    final text = '$fehler';
    // the same error again and again (a broken widget every frame): once
    if (text == _zuletzt) return _warte;
    _zuletzt = text;
    final t = jetzt();
    return _warte = _warte.then((_) => _schreiben(text, stack, quelle, t));
  }

  static Future<void> _schreiben(
      String text, StackTrace? stack, String quelle, DateTime t) async {
    try {
      final stapel = (stack?.toString() ?? '')
          .split('\n')
          .where((z) => z.trim().isNotEmpty)
          .take(12)
          .join('\n');
      var eintrag = '$_kopf${t.toIso8601String().substring(0, 19)} [$quelle]\n'
          '$text\n$stapel\n';
      if (eintrag.length > maxProEintrag) {
        eintrag = '${eintrag.substring(0, maxProEintrag)} …\n';
      }
      final datei = await _datei();
      var alt = await datei.exists() ? await datei.readAsString() : '';
      alt += eintrag;
      if (alt.length > maxZeichen) {
        // drop the oldest entries, at an entry boundary
        final ab = alt.indexOf('\n$_kopf', alt.length - maxZeichen);
        alt = ab < 0 ? eintrag : alt.substring(ab + 1);
      }
      await datei.writeAsString(alt);
    } on Object {
      // nothing to do
    }
  }

  static Future<String> lesen() async {
    try {
      final datei = await _datei();
      return await datei.exists() ? await datei.readAsString() : '';
    } on Object {
      return '';
    }
  }

  /// Number of entries.
  static Future<int> anzahl() async =>
      RegExp('^$_kopf', multiLine: true).allMatches(await lesen()).length;

  static Future<void> loeschen() async {
    _zuletzt = null;
    try {
      final datei = await _datei();
      if (await datei.exists()) await datei.delete();
    } on Object {
      // nothing to do
    }
  }

  /// The text that is sent on: app and system, a note of the parents, the
  /// log.
  ///
  /// [maxLog]: only the newest entries up to about this many characters (a
  /// mail link takes only so much); the sender is told.
  static Future<String> bericht({String notiz = '', int? maxLog}) async {
    String version;
    try {
      final p = await PackageInfo.fromPlatform();
      version = '${p.version} (${p.buildNumber})';
    } on Object {
      version = 'unbekannt';
    }
    var log = await lesen();
    var gekuerzt = false;
    if (maxLog != null && log.length > maxLog) {
      final ab = log.indexOf('\n$_kopf', log.length - maxLog);
      log = ab < 0 ? log.substring(log.length - maxLog) : log.substring(ab + 1);
      gekuerzt = true;
    }
    return [
      'Heftpilot – Problembericht',
      'Version: $version',
      'System: ${Platform.operatingSystem} '
          '${Platform.operatingSystemVersion.split('\n').first}',
      'Fehler im Log: ${await anzahl()}',
      if (notiz.trim().isNotEmpty) '\nHinweis:\n${notiz.trim()}',
      '\n${log.isEmpty ? '(keine Fehler gespeichert)' : log}',
      if (gekuerzt) '(gekürzt: ältere Einträge fehlen)',
    ].join('\n');
  }
}
