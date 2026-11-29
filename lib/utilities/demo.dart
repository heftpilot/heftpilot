import 'package:heftpilot/utilities/inhalte.dart';

/// The demo class on the content server: an access that is public on
/// purpose (decision of 14.10.2026), with example contents, so that a new
/// installation can be tried without typing an address. It reads only the
/// demo class folder; every other class answers 401 to it.
class Demo {
  /// Class folder of the demo class (also part of the keys of the learning
  /// progress, see [ServerZugang.klasse]).
  static const klasse = 'demo-2026-27-5x';
  static const adresse = 'https://www.heftpilot.de/$klasse/';
  static const benutzer = 'demo';
  static const passwort = 'w55m-dtx9-hzz3';

  static const zugang = ServerZugang(adresse, benutzer, passwort);

  /// Whether [z] is the access to the demo class.
  static bool istDemo(ServerZugang? z) => z != null && z.klasse == klasse;

  /// What the app says wherever the demo class shows up.
  static const hinweis = 'Beispielinhalte zum Ausprobieren';
}
