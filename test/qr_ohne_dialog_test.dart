import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/utilities/inhalte.dart';
import 'package:heftpilot/utilities/statistik_laden.dart';
import 'package:heftpilot/widgets/eltern_page.dart';
import 'package:heftpilot/widgets/qr_scan_seite.dart';

import 'hilfen.dart';

/// Apple 5.1.1(iv): no message of our own before the system's camera
/// request – a tap on "Mit QR-Code verbinden" leads straight to the scan page.
void main() {
  late Directory tmp;
  setUp(() => tmp = Directory.systemTemp.createTempSync('heftpilot_qr'));
  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('dev.steenbakker.mobile_scanner/scanner/method'),
            null);
    Inhalte.zugangFuerTests = null;
    elternStatistikLader = StatistikDaten.laden;
    await testEnde(tmp);
  });

  testWidgets('a tap opens the scan page at once, no dialog first', (t) async {
    t.view.physicalSize = const Size(800, 6000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.runAsync(
        () => testUmgebung(tmp, einstellungen: {'elternPin': '1234'}));
    Inhalte.zugangFuerTests = () => null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('dev.steenbakker.mobile_scanner/scanner/method'),
            (call) async => null);
    elternStatistikLader = () async => throw Exception('not here');
    await t.pumpWidget(const MaterialApp(home: ElternPage()));
    await t.pump();
    await t.enterText(find.byType(TextField), '1234');
    for (var i = 0; i < 8; i++) {
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)));
      await t.pump();
    }
    // what the camera does is said in the menu item itself
    expect(find.textContaining('kein Bild wird gespeichert oder gesendet'),
        findsOneWidget);
    expect(find.textContaining('„App verbinden“'), findsOneWidget);

    await t.tap(find.text('Mit QR-Code verbinden'));
    for (var i = 0; i < 6; i++) {
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)));
      await t.pump();
    }
    expect(find.byType(QrScanSeite), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Kamera öffnen'), findsNothing);
    expect(find.text('Abbrechen'), findsNothing);
    // no camera needed: the way to enter it by hand is on the page itself
    expect(find.byKey(const ValueKey('von-hand')), findsOneWidget);
    // the camera plugin has nothing to answer in a test: swallow what it
    // reports, only the page matters here
    while (t.takeException() != null) {}
    await t.pumpWidget(const SizedBox());
    while (t.takeException() != null) {}
  });
}
