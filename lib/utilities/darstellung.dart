import 'package:shared_preferences/shared_preferences.dart';

/// Two looks: playful (sky, tiles, confetti) for younger children, plain
/// (compact lists, no confetti, calmer colours) for older ones. The outline
/// and the highlights are the same in both.
enum Stil { verspielt, sachlich }

class Darstellung {
  static const _key = 'darstellung';

  /// From this year on the app suggests the plain look.
  static const sachlichAbJahrgang = 7;

  static Stil stil = Stil.verspielt;

  /// Whether the choice was made (by a person or by the age of the class).
  static bool entschieden = false;

  /// Called after the look was set; the rounds follow it (see `Runden`).
  static void Function()? beiAenderung;

  static bool get sachlich => stil == Stil.sachlich;

  /// Feedback text for the current look: the playful one for children, the
  /// plain one (no emoji) for older pupils.
  static String text(String verspielt, String sachlich) =>
      Darstellung.sachlich ? sachlich : verspielt;

  static Stil? _ausText(String? t) => switch (t) {
        'sachlich' => Stil.sachlich,
        'verspielt' => Stil.verspielt,
        _ => null,
      };

  static Future<void> laden() async {
    final wahl =
        _ausText((await SharedPreferences.getInstance()).getString(_key));
    entschieden = wahl != null;
    stil = wahl ?? Stil.verspielt;
  }

  static Future<void> setzen(Stil neu) async {
    await (await SharedPreferences.getInstance()).setString(_key, neu.name);
    stil = neu;
    entschieden = true;
    beiAenderung?.call();
  }

  /// What to suggest for a class of this year; null while the year is not
  /// known.
  static Stil? vorschlag(int? jahrgang) => jahrgang == null
      ? null
      : (jahrgang >= sachlichAbJahrgang ? Stil.sachlich : Stil.verspielt);

  static String name(Stil s) => s == Stil.sachlich ? 'Sachlich' : 'Verspielt';
}
