import 'package:heftpilot/utilities/runden.dart';
import 'package:shared_preferences/shared_preferences.dart';

// The clock of the exercises is Nutzungsuhr (nutzung.dart).

/// The day the counting started (the update that brought the statistics, or
/// the first start): cards answered before show "seit <Datum>".
class StatistikSeit {
  static const _key = 'statistik_seit';
  static String? tag;

  static Future<void> laden({DateTime? jetzt}) async {
    final prefs = await SharedPreferences.getInstance();
    var t = prefs.getString(_key);
    if (t == null) {
      t = tagText(jetzt ?? DateTime.now());
      await prefs.setString(_key, t);
    }
    tag = t;
  }

  /// After "Statistik löschen": counting starts again today.
  static Future<void> neu({DateTime? jetzt}) async {
    await (await SharedPreferences.getInstance()).remove(_key);
    await laden(jetzt: jetzt);
  }
}
