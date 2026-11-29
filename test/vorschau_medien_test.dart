import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/utilities/medien.dart';
import 'package:heftpilot/vorschau/vorschau.dart';
import 'package:heftpilot/widgets/medien_anzeige.dart';

final _seite = Uri.parse('https://example.org/konto/app-vorschau/?basis=x');
const _v = Vorschau('/konto/vorschau/e/12/');

String? _adresse(Medium m, {Vorschau? v = _v}) =>
    Medien.vorschauAdresse(m, vorschau: v, seite: _seite)?.toString();

void main() {
  tearDown(() => Vorschau.aktuell = null);

  group('addresses of media in the preview', () {
    test('a file of the package under datei/, as it is in the ZIP', () {
      expect(
          _adresse(const Medium(art: 'bild', datei: 'medien/mathe/bild.webp')),
          'https://example.org/konto/vorschau/e/12/datei/medien/mathe/bild.webp');
    });

    test('a file of the content server under medien/', () {
      expect(
          _adresse(const Medium(art: 'video', server: '2026-27/mathe/film.mp4')),
          'https://example.org/konto/vorschau/e/12/medien/2026-27/mathe/film.mp4');
      expect(
          _adresse(const Medium(art: 'pdf', server: '2026-27/mathe/blatt.pdf')),
          endsWith('/konto/vorschau/e/12/medien/2026-27/mathe/blatt.pdf'));
    });

    test('nothing for paths out of the package or the server', () {
      for (final m in const [
        Medium(art: 'bild', datei: 'medien/../geheim.webp'),
        Medium(art: 'bild', datei: '/etc/passwd'),
        Medium(art: 'bild', datei: 'https://example.com/x.webp'),
        Medium(art: 'video', server: '../konto/x.mp4'),
        Medium(art: 'video', server: 'https://example.com/x.mp4'),
        Medium(art: 'youtube', id: 'abcdefghijk'),
      ]) {
        expect(_adresse(m), isNull, reason: '${m.datei ?? m.server ?? m.id}');
      }
    });

    test('outside the preview (the app) there is no address', () {
      const m = Medium(art: 'bild', datei: 'medien/mathe/bild.webp');
      expect(_adresse(m, v: null), isNull);
      expect(_adresse(m, v: const Vorschau('x', gueltig: false)), isNull);
    });

    test('the embedded YouTube player is youtube-nocookie', () {
      expect(Medien.youtubeEinbettung('abcdefghijk'),
          startsWith('https://www.youtube-nocookie.com/embed/abcdefghijk?'));
      expect(Medien.youtubeHtml('abcdefghijk'),
          contains(Medien.youtubeEinbettung('abcdefghijk')));
    });
  });

  group('pictures', () {
    const bild = Medium(art: 'bild', datei: 'medien/mathe/bild.webp');

    testWidgets('in the preview straight from the server', (t) async {
      Vorschau.aktuell = _v;
      await t.pumpWidget(const MaterialApp(home: MedienAnzeige([bild])));
      final i = t.widget<Image>(find.byType(Image));
      expect((i.image as NetworkImage).url,
          endsWith('/konto/vorschau/e/12/datei/medien/mathe/bild.webp'));
    });

    testWidgets('in the app from the device, as before', (t) async {
      await t.pumpWidget(const MaterialApp(home: MedienAnzeige([bild])));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byType(Image), findsNothing);
    });
  });
}
