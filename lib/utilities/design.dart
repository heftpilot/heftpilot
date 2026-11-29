import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Light, dark or as the device is set. Kept under `theme` with the values
/// `light`, `dark`, `system` – the same entry as before the new database,
/// so the choice survives the update.
class Design {
  static const _key = 'theme';

  static ThemeMode ausText(String? wert) => switch (wert) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };

  static String alsText(ThemeMode modus) => switch (modus) {
        ThemeMode.light => 'light',
        ThemeMode.dark => 'dark',
        ThemeMode.system => 'system',
      };

  /// German name for the settings.
  static String name(ThemeMode modus) => switch (modus) {
        ThemeMode.light => 'Hell',
        ThemeMode.dark => 'Dunkel',
        ThemeMode.system => 'System',
      };

  static Future<ThemeMode> laden() async =>
      ausText((await SharedPreferences.getInstance()).getString(_key));

  static Future<void> speichern(ThemeMode modus) async =>
      (await SharedPreferences.getInstance()).setString(_key, alsText(modus));
}
