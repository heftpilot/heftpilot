import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/rahmen.dart';

/// Android "back" on the main screen: one short note, the second press
/// within two seconds leaves the app. No dialog.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('first back shows the note, second back leaves the app',
      (t) async {
    var beendet = 0;
    t.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'SystemNavigator.pop') beendet++;
      return null;
    });
    addTearDown(() => t.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));

    await t.pumpWidget(const MaterialApp(home: Rahmen()));
    await t.pump();

    await t.binding.handlePopRoute();
    await t.pump();
    expect(find.text('Noch einmal zurück zum Beenden'), findsOneWidget);
    expect(beendet, 0);

    await t.binding.handlePopRoute();
    await t.pump();
    expect(beendet, 1);
  });
}
