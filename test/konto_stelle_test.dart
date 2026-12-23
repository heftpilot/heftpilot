import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/utilities/elternkonto.dart';
import 'package:heftpilot/utilities/inhalte.dart';

/// The account reopens on the page the parents were last on (26.12.3).
void main() {
  final start = Uri.parse('https://example.org/konto/');
  String? merkbar(String url) =>
      Elternkonto.merkbar(Uri.parse(url), start)?.toString();
  final jetzt = DateTime(2026, 12, 12, 20);

  group('which pages are remembered', () {
    test('pages of the account, with their query and anchor', () {
      expect(merkbar('https://example.org/konto/'), 'https://example.org/konto/');
      expect(merkbar('https://example.org/konto/scans/hefte'),
          'https://example.org/konto/scans/hefte');
      expect(merkbar('https://example.org/konto/scans/hefte/h1/blaettern?bei=x7#zeile-x7'),
          'https://example.org/konto/scans/hefte/h1/blaettern?bei=x7#zeile-x7');
      expect(merkbar('https://example.org/konto/entwuerfe/e1?klasse=abc-5x'),
          'https://example.org/konto/entwuerfe/e1?klasse=abc-5x');
    });

    test('one-off messages and the values for "rückgängig" are dropped', () {
      expect(
          merkbar('https://example.org/konto/scans/hefte/h1/blaettern'
              '?bei=x7&ok=Gespeichert&r_art=stelle&r_foto=f1&r_seite=14#zeile-x7'),
          'https://example.org/konto/scans/hefte/h1/blaettern?bei=x7#zeile-x7');
      expect(merkbar('https://example.org/konto/?ok=gespeichert#favoriten'),
          'https://example.org/konto/#favoriten');
      expect(merkbar('https://example.org/konto/scans/?fehler=x&ab=20'),
          'https://example.org/konto/scans/?ab=20');
      expect(merkbar('https://example.org/konto/scans/?ok=x'),
          'https://example.org/konto/scans/');
    });

    test('never sign-in, sign-out, confirmations, tokens or connecting', () {
      for (final pfad in [
        'anmelden',
        'app-anmelden?klasse=abc-5x',
        'app-oeffnen',
        'abmelden',
        'login',
        'bestaetigen',
        'pruefung',
        'link/t0k3n',
        'einladung/t0k3n',
        'verbinden/c0de',
        'ki-verbinden',
        'mcp/t0k3n',
        'hochladen/t0k3n',
        'loeschen',
        'mitglieder/entfernen',
        'austreten',
      ]) {
        expect(merkbar('https://example.org/konto/$pfad'), isNull, reason: pfad);
      }
    });

    test('never downloads, shared files or other files', () {
      for (final pfad in [
        'scans/ab12/datei',
        'bearbeiten/fotos.pdf?klasse=5x',
        'anleitung.pdf',
        'export.md',
        'meine-daten.zip',
        'klappen.js',
        'vorschau.jpg',
        'scans/seite/s1/bild',
      ]) {
        expect(merkbar('https://example.org/konto/$pfad'), isNull, reason: pfad);
      }
    });

    test('never another site, plain http, or outside the account', () {
      expect(merkbar('https://other.example/konto/scans/'), isNull);
      expect(merkbar('https://example.org:8443/konto/scans/'), isNull);
      expect(merkbar('http://example.org/konto/scans/'), isNull);
      expect(merkbar('https://example.org/lesen/abc-5x/'), isNull);
      expect(merkbar('https://example.org/kontoxyz/'), isNull);
      expect(merkbar('heftpilot://verbinden?code=x'), isNull);
      expect(merkbar('about:blank'), isNull);
    });
  });

  group('kept per account and access', () {
    test('another server or class has its own key', () {
      const a = ServerZugang('https://example.org/abc-2026-27-5x/', 'u', 'p');
      const b = ServerZugang('https://example.org/abc-2026-27-6y/', 'u', 'p');
      final k = Elternkonto.stelleSchluessel(start, a);
      expect(k, Elternkonto.stelleSchluessel(Uri.parse('https://example.org/konto/?x=1#y'), a));
      expect(k, isNot(Elternkonto.stelleSchluessel(start, b)));
      expect(k,
          isNot(Elternkonto.stelleSchluessel(Uri.parse('https://other.example/konto/'), a)));
    });

    test('stored and read back; broken values are ignored', () {
      final s = KontoStelle(Uri.parse('https://example.org/konto/scans/#zeile-1'),
          scrollY: 840, zeit: jetzt);
      final zurueck = KontoStelle.fromJson(s.toJson())!;
      expect('${zurueck.adresse}', 'https://example.org/konto/scans/#zeile-1');
      expect(zurueck.scrollY, 840);
      expect(zurueck.zeit, jetzt);
      expect(KontoStelle.fromJson(null), isNull);
      expect(KontoStelle.fromJson('kaputt'), isNull);
      expect(KontoStelle.fromJson('{"adresse": 3}'), isNull);
    });
  });

  group('where the account opens', () {
    final seite = Uri.parse('https://example.org/konto/scans/hefte/h1/blaettern?bei=x7');
    KontoStelle vor(Duration d, {Uri? adresse}) =>
        KontoStelle(adresse ?? seite, scrollY: 1200, zeit: jetzt.subtract(d));

    test('on the remembered page with its scroll position within 12 hours', () {
      final e = Elternkonto.ersteSeite(
          start: start, gemerkt: vor(const Duration(hours: 11, minutes: 59)), jetzt: jetzt)!;
      expect(e.adresse, seite);
      expect(e.scrollY, 1200);
    });

    test('older than 12 hours or from the future: the start page', () {
      expect(
          Elternkonto.ersteSeite(
              start: start, gemerkt: vor(const Duration(hours: 12, minutes: 1)), jetzt: jetzt),
          isNull);
      expect(
          Elternkonto.ersteSeite(
              start: start, gemerkt: vor(const Duration(hours: -1)), jetzt: jetzt),
          isNull);
      expect(Elternkonto.ersteSeite(start: start, jetzt: jetzt), isNull);
    });

    test('a link from the app wins over the remembered page', () {
      final e = Elternkonto.ersteSeite(
          start: start,
          weiter: 'entwuerfe/e1',
          gemerkt: vor(const Duration(minutes: 5)),
          jetzt: jetzt)!;
      expect('${e.adresse}', 'https://example.org/konto/entwuerfe/e1');
      expect(e.scrollY, isNull);
    });

    test('a stored page that is no longer allowed is not opened, '
        'an old message in it is dropped', () {
      expect(
          Elternkonto.ersteSeite(
              start: start,
              gemerkt: vor(const Duration(minutes: 5),
                  adresse: Uri.parse('https://example.org/konto/anmelden')),
              jetzt: jetzt),
          isNull);
      final e = Elternkonto.ersteSeite(
          start: start,
          gemerkt: vor(const Duration(minutes: 5),
              adresse: Uri.parse('https://example.org/konto/scans/?ok=x&r_art=heft')),
          jetzt: jetzt)!;
      expect('${e.adresse}', 'https://example.org/konto/scans/');
    });

    test('the same page, whatever its anchor', () {
      expect(
          Elternkonto.gleicheSeite(Uri.parse('https://example.org/konto/scans/#a'),
              Uri.parse('https://example.org/konto/scans/')),
          isTrue);
      expect(
          Elternkonto.gleicheSeite(Uri.parse('https://example.org/konto/scans/'),
              Uri.parse('https://example.org/konto/')),
          isFalse);
    });
  });
}
