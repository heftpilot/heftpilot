import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/main.dart';
import 'package:heftpilot/utilities/inhalte.dart';

import 'hilfen.dart';

void main() {
  late Directory tmp;
  late List<MethodCall> geoeffnet;
  const kanal = MethodChannel('plugins.flutter.io/url_launcher');
  setUp(() {
    tmp = Directory.systemTemp.createTempSync('heftpilot_datenschutz');
    Inhalte.zugangFuerTests = () => null;
    geoeffnet = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(kanal, (call) async {
      geoeffnet.add(call);
      return true;
    });
  });
  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(kanal, null);
    Inhalte.zugangFuerTests = null;
    await testEnde(tmp);
  });

  Future<void> warten(WidgetTester t) async {
    for (var i = 0; i < 20; i++) {
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await t.pump();
    }
  }

  testWidgets('settings: privacy policy and imprint open in the system '
      'browser, below the other entries', (t) async {
    t.view.physicalSize = const Size(400, 4000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.runAsync(() => testUmgebung(tmp));
    await t.pumpWidget(const HeftpilotApp());
    await warten(t);
    await t.tap(find.text('Einstellungen'));
    await warten(t);

    // added after "Lizenzen", the entries before stay where they were
    expect(t.getTopLeft(find.text('Datenschutz')).dy,
        greaterThan(t.getTopLeft(find.text('Lizenzen')).dy));
    expect(t.getTopLeft(find.text('Impressum')).dy,
        greaterThan(t.getTopLeft(find.text('Datenschutz')).dy));

    for (final (eintrag, adresse) in [
      ('Datenschutz', 'https://www.heftpilot.de/datenschutz.html'),
      ('Impressum', 'https://www.heftpilot.de/impressum.html'),
    ]) {
      geoeffnet.clear();
      await t.tap(find.text(eintrag));
      await warten(t);
      final aufruf = geoeffnet.singleWhere((c) => c.method == 'launch');
      final a = aufruf.arguments as Map;
      expect(a['url'], adresse);
      // the system browser, not a view inside the app
      expect((a['useSafariVC'], a['useWebView']), (false, false));
    }
    await t.pumpWidget(const SizedBox());
  });
}
