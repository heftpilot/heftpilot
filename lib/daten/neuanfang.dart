import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Switch to the new database: start afresh (decided 11.10.2026,
/// docs/rewrite/datenbank.md section 4). Nothing of the old version is read;
/// contents come again from the content server or are loaded by hand.
/// Settings stay: reading aloud, voices, learning aid, YouTube, content
/// server, parents' PIN, design.
class Neuanfang {
  /// Settings entry: which data layout this device has been moved to.
  static const marke = 'datenstand';
  static const aktuell = 1;

  /// File of the old database in the documents folder.
  static const alteDatei = 'quizflowDB.sqlite';

  /// Old entries that held progress, stamps, rewards and which packages
  /// were loaded. Without them the content server offers every package
  /// again.
  static const _alteEintraege = [
    'wortkasten',
    'stempel',
    'belohnungen',
    'inhalte_neu',
    'inhalte_geprueft',
  ];

  /// Runs once per device, before progress and stamps are loaded.
  static Future<void> pruefen() async {
    final prefs = await SharedPreferences.getInstance();
    if ((prefs.getInt(marke) ?? 0) >= aktuell) return;

    final docs = await getApplicationDocumentsDirectory();
    for (final endung in ['', '-journal', '-wal', '-shm']) {
      final f = File('${docs.path}/$alteDatei$endung');
      if (await f.exists()) await f.delete();
    }
    for (final k in prefs.getKeys().toList()) {
      if (_alteEintraege.contains(k) || k.startsWith('paket_')) {
        await prefs.remove(k);
      }
    }
    await prefs.setInt(marke, aktuell);
  }
}
