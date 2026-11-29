import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:unorm_dart/unorm_dart.dart' as unorm;

/// Stable keys of cards, the same as the content server builds them
/// (`heftpilot_format`): learning progress and stamps hang on these keys, not
/// on list titles, question texts or database numbers.

/// Unicode NFC, lower case, no space at the ends, one space inside.
/// Punctuation stays: "sie = she" and "sie = they" remain two cards.
String schluesselText(String text) =>
    unorm.nfc(text).toLowerCase().trim().replaceAll(RegExp(r'\s+'), ' ');

/// Key of a vocabulary card: `fremd=deutsch`, both sides normalised.
String vokabelSchluessel(String fremd, String deutsch) =>
    '${schluesselText(fremd)}=${schluesselText(deutsch)}';

/// Key of a card without `id:`: SHA-256 of the normalised question,
/// 64 hex characters (never looks like an `id:`).
String frageSchluessel(String frage) =>
    sha256.convert(utf8.encode(schluesselText(frage))).toString();

/// Direction of a vocabulary card.
enum Richtung {
  /// foreign language → German
  hin,

  /// German → foreign language
  zurueck;

  /// As written in the package (`hin`, `zurueck`); null for anything else.
  static Richtung? ausText(Object? text) => switch (text) {
        'hin' => Richtung.hin,
        'zurueck' => Richtung.zurueck,
        _ => null,
      };
}
