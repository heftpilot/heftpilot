import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:heftpilot/utilities/lernhilfe.dart';

/// Which side of a card is read: the question or the answer.
enum Seite { vorne, hinten }

class Vorlesen {
  static final FlutterTts tts = FlutterTts();

  /// Languages of the list currently open, set by the list page.
  static String vorne = 'de-DE';
  static String hinten = 'de-DE';

  /// Speech rate chosen in the settings; null = default for the learning aid.
  /// flutter_tts: 0.5 is normal speed on iOS and Android.
  static double? tempo;

  static double get aktuellesTempo => tempo ?? (Lernhilfe.aktiv ? 0.4 : 0.5);

  /// Read automatically, per language ("en", "de", …).
  static final Map<String, bool> _auto = {};

  /// Default for a language not set yet: the old single switch, or on with
  /// the learning aid.
  static bool _autoStandard = true;

  static String _kurz(String locale) => locale.substring(0, 2);

  /// Whether text on [seite] of the open list is read out automatically.
  /// Master switch: false = never read out automatically (tapping 🔊
  /// still works).
  static bool autoAn = true;

  static Future<void> autoAnSetzen(bool wert) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('autoAn', wert);
    autoAn = wert;
    if (!wert) await tts.stop();
  }

  /// Read automatically per card side (front = question, back = answer),
  /// e.g. only the answer when a flashcard is turned over.
  static final Map<Seite, bool> autoSeite = {Seite.vorne: true, Seite.hinten: true};

  static Future<void> autoSeiteSetzen(Seite seite, bool wert) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('auto_${seite.name}', wert);
    autoSeite[seite] = wert;
  }

  static bool autoFuer(Seite seite) => autoAn &&
      (autoSeite[seite] ?? true) &&
      autoSprache(_kurz(seite == Seite.vorne ? vorne : hinten));

  static bool autoSprache(String sprache) => _auto[sprache] ?? _autoStandard;

  static Future<void> autoSetzen(String sprache, bool wert) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('auto_$sprache', wert);
    _auto[sprache] = wert;
  }

  /// Chosen voice per language ("de", "en"): {"name": …, "locale": …}.
  static final Map<String, Map<String, String>> stimmen = {};

  static Future<void> tempoLaden() async {
    final prefs = await SharedPreferences.getInstance();
    tempo = prefs.getDouble('sprechTempo');
    _autoStandard = prefs.getBool('autoSpeech') ?? Lernhilfe.aktiv;
    autoAn = prefs.getBool('autoAn') ?? true;
    for (final seite in Seite.values) {
      autoSeite[seite] = prefs.getBool('auto_${seite.name}') ?? true;
    }
    for (final s in sprachNamen.keys) {
      final w = prefs.getBool('auto_$s');
      if (w != null) _auto[s] = w;
    }
    for (final s in ['de', 'en']) {
      final name = prefs.getString('stimme_$s');
      final locale = prefs.getString('stimme_${s}_locale');
      if (name != null && locale != null) {
        stimmen[s] = {'name': name, 'locale': locale};
      }
    }
  }

  /// Installed voices for a language, e.g. "de" → all de-DE/de-AT voices.
  static Future<List<Map<String, String>>> stimmenFuer(String sprache) async {
    final alle = (await tts.getVoices) as List? ?? [];
    return alle
        .map((v) => Map<String, String>.from(
            (v as Map).map((k, w) => MapEntry('$k', '$w'))))
        .where((v) => (v['locale'] ?? '').toLowerCase().startsWith(sprache))
        .toList()
      ..sort((a, b) => (a['name'] ?? '').compareTo(b['name'] ?? ''));
  }

  static Future<void> stimmeSetzen(String sprache, Map<String, String>? v) async {
    stimmeNeuSetzen();
    final prefs = await SharedPreferences.getInstance();
    if (v == null) {
      stimmen.remove(sprache);
      await prefs.remove('stimme_$sprache');
      await prefs.remove('stimme_${sprache}_locale');
    } else {
      stimmen[sprache] = {'name': v['name']!, 'locale': v['locale']!};
      await prefs.setString('stimme_$sprache', v['name']!);
      await prefs.setString('stimme_${sprache}_locale', v['locale']!);
    }
  }

  static Future<void>? _vorbereitet;

  /// iOS: by default flutter_tts follows the silent switch, so the app
  /// stayed mute on a muted iPhone. Use the playback category like video and
  /// audiobook apps. Without "duckOthers": lowering other audio made iOS
  /// switch the audio session on and off around every word, and the start
  /// crackled; now music or a podcast pauses while practising instead.
  static Future<void> _vorbereiten() => _vorbereitet ??= () async {
        if (kIsWeb || !Platform.isIOS) return;
        await tts.setSharedInstance(true);
        await tts.setIosAudioCategory(
          IosTextToSpeechAudioCategory.playback,
          [
            IosTextToSpeechAudioCategoryOptions.allowBluetooth,
            IosTextToSpeechAudioCategoryOptions.allowBluetoothA2DP,
          ],
          IosTextToSpeechAudioMode.spokenAudio,
        );
      }();

  static String? _gesetzt;

  /// Short lead-in before speaking: right after stop() or a voice change the
  /// audio output is not ready yet – the first sound came too early and
  /// crackled (mostly English, where front and back switch the voice).
  static const _vorlauf = Duration(milliseconds: 150);
  static const _vorlaufNachWechsel = Duration(milliseconds: 350);

  /// Sets language and voice only when they change; switching on every card
  /// made the engine reload the voice each time.
  static Future<void> _spracheSetzen(String locale) async {
    await _vorbereiten();
    final stimme = stimmen[locale.substring(0, 2)];
    final schluessel = '$locale|${stimme?['name']}';
    if (schluessel == _gesetzt) {
      await Future.delayed(_vorlauf);
      return;
    }
    await tts.setLanguage(locale);
    if (stimme != null) await tts.setVoice(stimme);
    _gesetzt = schluessel;
    await Future.delayed(_vorlaufNachWechsel);
  }

  /// After choosing another voice in the settings.
  static void stimmeNeuSetzen() => _gesetzt = null;

  static double? _tempoGesetzt;

  static Future<void> _tempoAnwenden(double wert) async {
    if (wert == _tempoGesetzt) return;
    await tts.setSpeechRate(wert);
    _tempoGesetzt = wert;
  }

  static Future<void> tempoSetzen(double wert) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('sprechTempo', wert);
    tempo = wert;
  }

  static const _sprachen = {
    'englisch': 'en-GB',
    'deutsch': 'de-DE',
    'französisch': 'fr-FR',
    'franzoesisch': 'fr-FR',
    'spanisch': 'es-ES',
    'italienisch': 'it-IT',
  };

  /// Display names of the languages above; a new language only needs a line
  /// here and one in [_sprachen].
  static const sprachNamen = {
    'en': 'Englisch',
    'de': 'Deutsch',
    'fr': 'Französisch',
    'es': 'Spanisch',
    'it': 'Italienisch',
  };

  /// Locales of a list title: (question side, answer side).
  static (String, String) _paar(String? titel) {
    final t = (titel ?? '').toLowerCase();
    final m = RegExp(r'([a-zäöüß]+)\s*→\s*([a-zäöüß]+)').firstMatch(t);
    if (m != null) {
      return (_sprachen[m.group(1)] ?? 'de-DE', _sprachen[m.group(2)] ?? 'de-DE');
    }
    final fach = t.split(RegExp(r'[:\s]')).first;
    final s = _sprachen[fach] ?? 'de-DE';
    return (s, s);
  }

  /// Languages occurring in the given list titles (German always included),
  /// for the switches in the settings.
  static List<String> sprachenIn(Iterable<String> titel) {
    final codes = <String>{'de'};
    for (final t in titel) {
      final (v, h) = _paar(t);
      codes..add(_kurz(v))..add(_kurz(h));
    }
    return codes.where(sprachNamen.containsKey).toList()
      ..sort((a, b) => a == 'de' ? 1 : (b == 'de' ? -1 : a.compareTo(b)));
  }

  /// Reads the languages from a list title such as "Englisch → Deutsch" or
  /// "Englisch: schwierige Wörter (Deutsch → Englisch)". Subject lists like
  /// "Geographie: …" are German on both sides. Guessing the language from a
  /// single word is unreliable ("Hund" was read with an English voice).
  static void sprachenAusTitel(String? titel) {
    final (v, h) = _paar(titel);
    vorne = v;
    hinten = h;
  }


  static Future<void>? _aufwaermen;

  /// The first sound after the app starts crackled even with the lead-in:
  /// the audio output only wakes up then. A practice page calls this when
  /// it opens; it speaks a word at volume 0 once, so the first real tap on
  /// 🔊 finds the output awake. Speaking waits until it is done.
  static Future<void> aufwaermen() => _aufwaermen ??= () async {
        try {
          await _spracheSetzen(vorne);
          await tts.setVolume(0);
          await tts.awaitSpeakCompletion(true);
          await tts.speak('Hallo');
        } catch (_) {
          // without warming up it still works, it may crackle once
        } finally {
          await tts.awaitSpeakCompletion(false);
          await tts.setVolume(1);
        }
      }();

  Future<void> sprechen(String text,
      {Seite seite = Seite.vorne, String? sprache}) async {
    await _aufwaermen; // never speak at volume 0
    await tts.stop(); // never talk over the previous card
    await _spracheSetzen(sprache ?? (seite == Seite.vorne ? vorne : hinten));
    await _tempoAnwenden(aktuellesTempo);
    await tts.speak(text);
  }

  /// Plays [text] with [stimme] (null: the phone's default) without choosing
  /// it: the chosen voice is set again before the next text.
  Future<void> probe(String text, String locale, Map<String, String>? stimme) async {
    final sprache = locale.substring(0, 2);
    final gewaehlt = stimmen[sprache];
    if (stimme == null) {
      stimmen.remove(sprache);
    } else {
      stimmen[sprache] = stimme;
    }
    stimmeNeuSetzen();
    try {
      await sprechen(text, sprache: locale);
    } finally {
      if (gewaehlt == null) {
        stimmen.remove(sprache);
      } else {
        stimmen[sprache] = gewaehlt;
      }
      stimmeNeuSetzen();
    }
  }

  /// Reads the word letter by letter, with the letter names of its language.
  Future<void> buchstabieren(String text, {Seite seite = Seite.hinten}) async {
    await _aufwaermen;
    await tts.stop();
    await _spracheSetzen(seite == Seite.vorne ? vorne : hinten);
    // Spelling a bit slower than the chosen rate.
    await _tempoAnwenden((aktuellesTempo - 0.1).clamp(0.2, 0.6));
    await tts.speak(text.split('').map((c) => c == ' ' ? '…' : c).join(', '));
  }
}
