import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/daten/neuanfang.dart';
import 'package:heftpilot/utilities/design.dart';
import 'package:heftpilot/utilities/reise.dart';
import 'package:heftpilot/utilities/wortkasten.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'hilfen.dart';

void main() {
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('heftpilot_neu');
  });

  tearDown(() => testEnde(tmp));

  test('Update: alte Datei weg, alter Lernstand weg, Einstellungen bleiben',
      () async {
    await testUmgebung(tmp, einstellungen: {
      // settings: stay
      'theme': 'dark',
      'lernhilfe': false,
      'sprechTempo': 0.3,
      'auto_en': false,
      'stimme_de': 'Anna',
      'youtube_erlaubt': true,
      'elternPin': '1234',
      // old progress, stamps, rewards, loaded packages: gone
      'wortkasten': '{"Englisch → Deutsch::dog": {"fach": 4}}',
      'stempel': '[]',
      'belohnungen': '[]',
      'paket_englisch': '2026-10-04.abc',
      'inhalte_neu': <String>['englisch'],
      'inhalte_geprueft': '2026-10-10',
    });
    final alt = File('${tmp.path}/${Neuanfang.alteDatei}')
      ..writeAsStringSync('alte Datenbank');

    await Neuanfang.pruefen();

    expect(alt.existsSync(), isFalse);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('theme'), 'dark');
    expect(prefs.getBool('lernhilfe'), isFalse);
    expect(prefs.getDouble('sprechTempo'), 0.3);
    expect(prefs.getBool('auto_en'), isFalse);
    expect(prefs.getString('stimme_de'), 'Anna');
    expect(prefs.getBool('youtube_erlaubt'), isTrue);
    expect(prefs.getString('elternPinHash'), isNotNull); // the PIN stays
    for (final k in [
      'wortkasten',
      'stempel',
      'belohnungen',
      'paket_englisch',
      'inhalte_neu',
      'inhalte_geprueft'
    ]) {
      expect(prefs.containsKey(k), isFalse, reason: k);
    }

    await Wortkasten.laden();
    await Reise.laden();
    expect(Reise.stempel, isEmpty);
    expect(Reise.belohnungen, isEmpty);
    // the PIN stays, now as a hash only
    expect((ElternPin.gesetzt, ElternPin.laenge), (true, 4));
    expect((await SharedPreferences.getInstance()).getString('elternPin'), isNull);
    expect(await Design.laden(), ThemeMode.dark);
  });

  test('läuft nur einmal: danach bleibt alles, wie es ist', () async {
    await testUmgebung(tmp);
    await Neuanfang.pruefen();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('paket_englisch', 'v2'); // loaded with the new app
    final datei = File('${tmp.path}/${Neuanfang.alteDatei}')
      ..writeAsStringSync('x');
    await Neuanfang.pruefen();
    expect(prefs.getString('paket_englisch'), 'v2');
    expect(datei.existsSync(), isTrue);
  });

  test('frische Installation: nichts zu tun, Design wie das System', () async {
    await testUmgebung(tmp);
    await Neuanfang.pruefen();
    expect(await Design.laden(), ThemeMode.system);
  });

  test('Design-Wahl: bekannte Werte, sonst System', () {
    expect(Design.ausText('light'), ThemeMode.light);
    expect(Design.ausText('dark'), ThemeMode.dark);
    expect(Design.ausText('system'), ThemeMode.system);
    expect(Design.ausText('blau'), ThemeMode.system);
    expect(Design.ausText(null), ThemeMode.system);
    expect(Design.name(ThemeMode.dark), 'Dunkel');
  });
}
