import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/widgets/medien_anzeige.dart';

void main() {
  group('size of the picture', () {
    test('fills the width when the height allows, else the height', () {
      // iPad portrait: a 16:9 video as wide as the screen
      expect(videoGroesse(const Size(1024, 1300), 16 / 9),
          const Size(1024, 576));
      // iPad landscape: 16:9 still fits the width
      expect(videoGroesse(const Size(1366, 1000), 16 / 9),
          const Size(1366, 768.375));
      // a 4:3 video in landscape: as high as the screen
      expect(videoGroesse(const Size(1366, 900), 4 / 3), const Size(1200, 900));
      // an unknown aspect ratio counts as 16:9
      expect(videoGroesse(const Size(1600, 2000), 0), const Size(1600, 900));
    });
  });

  group('video page', () {
    late List<MethodCall> aufrufe;
    setUp(() {
      aufrufe = [];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        aufrufe.add(call);
        return null;
      });
    });
    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });

    Iterable<MethodCall> named(String name) =>
        aufrufe.where((c) => c.method == name);

    Future<void> zeigen(WidgetTester t, Size groesse) async {
      t.view.physicalSize = groesse;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(const MaterialApp(
          home: VideoRahmen(
              bild: ColoredBox(key: ValueKey('bild'), color: Colors.red),
              quelle: 'eigene')));
      await t.pump();
    }

    for (final (name, groesse) in [
      ('iPad portrait', const Size(1024, 1366)),
      ('iPad landscape', const Size(1366, 1024)),
    ]) {
      testWidgets('$name: no app bar, the picture fills the width', (t) async {
        await zeigen(t, groesse);
        expect(find.byType(AppBar), findsNothing);
        expect(t.getSize(find.byKey(const ValueKey('bild'))).width,
            groesse.width);
        expect(find.byTooltip('Zurück'), findsOneWidget);
        expect(find.byTooltip('Vollbild'), findsOneWidget);
        expect(find.text('Quelle: eigene'), findsOneWidget);
      });
    }

    testWidgets('system bars hidden while open, back when it closes',
        (t) async {
      await zeigen(t, const Size(400, 800));
      expect(named('SystemChrome.setEnabledSystemUIMode').single.arguments,
          'SystemUiMode.immersiveSticky');
      await t.pumpWidget(const SizedBox());
      expect(named('SystemChrome.setEnabledSystemUIOverlays').last.arguments,
          ['SystemUiOverlay.top', 'SystemUiOverlay.bottom']);
      // the orientation was never locked, so it is left alone
      expect(named('SystemChrome.setPreferredOrientations'), isEmpty);
    });

    testWidgets('"Vollbild" turns to landscape; closing frees the orientation',
        (t) async {
      await zeigen(t, const Size(400, 800));
      await t.tap(find.byTooltip('Vollbild'));
      await t.pump();
      expect(named('SystemChrome.setPreferredOrientations').last.arguments, [
        'DeviceOrientation.landscapeLeft',
        'DeviceOrientation.landscapeRight'
      ]);
      expect(find.byTooltip('Vollbild beenden'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      expect(named('SystemChrome.setPreferredOrientations').last.arguments,
          isEmpty);
    });

    testWidgets('"Vollbild beenden" frees the orientation again', (t) async {
      await zeigen(t, const Size(400, 800));
      await t.tap(find.byTooltip('Vollbild'));
      await t.pump();
      await t.tap(find.byTooltip('Vollbild beenden'));
      await t.pump();
      expect(named('SystemChrome.setPreferredOrientations').last.arguments,
          isEmpty);
      expect(find.byTooltip('Vollbild'), findsOneWidget);
    });
  });
}
