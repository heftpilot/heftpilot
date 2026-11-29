import 'package:flutter/material.dart';
import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/daten/inhalt.dart';
import 'package:heftpilot/utilities/inhalte.dart';
import 'package:heftpilot/utilities/probe.dart';
import 'package:heftpilot/widgets/listen_seite.dart';

/// One card of a draft that is tried out: question, answer, wrong answers,
/// or strike it; without a card ([karte] null) a new one is written, which
/// goes to the end of the draft. Goes to the server (the draft there changes), then the
/// draft is loaded again. The card keeps its key, so its progress stays.
/// Closes with true when something changed.
class KarteAendernSeite extends StatefulWidget {
  final ProbeEintrag eintrag;
  final Karte? karte;
  const KarteAendernSeite({super.key, required this.eintrag, this.karte});

  /// Opens the page for a card of a draft's [liste]. Is the card changed, the
  /// pages that show the draft's cards go away (see `ProbeAbbau`) and the
  /// same list is opened again with the new cards.
  static Future<void> oeffnen(
      BuildContext context, Liste liste, Karte? karte) async {
    final entwurf = Probe.entwurfAusPaket(liste.paket);
    final e = entwurf == null ? null : await Probe.eintrag(entwurf);
    if (e == null || !context.mounted) return;
    // the page of the caller may be gone after the change
    final navigator = Navigator.of(context);
    final geaendert = await navigator.push<bool>(MaterialPageRoute(
        builder: (_) => KarteAendernSeite(eintrag: e, karte: karte)));
    if (geaendert != true) return;
    final neu = [
      for (final l in await Ablage.probeListen())
        if (l.schluessel == liste.schluessel && l.paket == liste.paket) l
    ];
    if (neu.isNotEmpty && navigator.mounted) {
      navigator.push(ListenSeite.route(neu.first));
    }
  }

  /// A new card for the draft of [liste].
  static Future<void> hinzufuegen(BuildContext context, Liste liste) =>
      oeffnen(context, liste, null);

  @override
  State<KarteAendernSeite> createState() => _KarteAendernSeiteState();
}

class _KarteAendernSeiteState extends State<KarteAendernSeite> {
  /// The card as the entry file has it (gaps in brackets), when the server
  /// sent it; else it is put together from what the app holds.
  late final ProbeKarte? roh =
      karte == null ? null : widget.eintrag.karten[karte!.schluessel];
  late bool mehrfach = roh?.mehrfach ?? karte?.mehrfach ?? false;
  late final String _frage0 = roh?.frage ?? karte?.frage ?? '';
  late final String _antwort0 = karte == null
      ? ''
      : roh == null
          ? Probe.antwortMitLuecken(karte!)
          : (mehrfach ? roh!.richtig.join('\n') : roh!.antwort ?? '');
  late final String _falsch0 =
      (roh?.falsch ?? karte?.falsch ?? const []).join('\n');
  late final frage = TextEditingController(text: _frage0);
  late final antwort = TextEditingController(text: _antwort0);
  late final falsch = TextEditingController(text: _falsch0);
  bool speichert = false;
  String? fehler;

  Karte? get karte => widget.karte;

  bool get neu => karte == null;

  @override
  void dispose() {
    frage.dispose();
    antwort.dispose();
    falsch.dispose();
    super.dispose();
  }

  List<String> _zeilen(String t) => [
        for (final z in t.split('\n'))
          if (z.trim().isNotEmpty) z.trim()
      ];

  static const _maxLaenge = 500;
  static final _zeilenKopf = RegExp(r'^(?:-\s*F:|[A-Z]{1,2}:|id:)');

  /// What the server's parser would misread or refuse, caught before sending.
  /// Only the fields that go out are checked. Null when all is well.
  String? _formatFehler(Map<String, Object?> felder) {
    final f = felder['frage'];
    if (f is String && f.contains('\n')) {
      return 'Die Frage darf nur eine Zeile haben.';
    }
    for (final e in felder.entries) {
      final werte = e.value is List
          ? (e.value as List).cast<String>()
          : [if (e.value is String) e.value as String];
      if (werte.any((w) => w.length > _maxLaenge) ||
          (e.value is String && (e.value as String).length > _maxLaenge)) {
        return 'Ein Feld ist zu lang (höchstens $_maxLaenge Zeichen je '
            'Eintrag).';
      }
    }
    final antwortZeilen = felder['antwort'] is String
        ? _zeilen(felder['antwort'] as String)
        : const <String>[];
    if (antwortZeilen.any(_zeilenKopf.hasMatch)) {
      return 'Eine Zeile der Antwort darf nicht mit ein oder zwei Großbuchstaben und '
          'Doppelpunkt („X:“), „id:“ oder „- F:“ beginnen.';
    }
    for (final k in ['richtig', 'falsch']) {
      final l = felder[k];
      if (l is List && l.cast<String>().any((z) => z.contains('|'))) {
        return 'Das Zeichen „|“ ist in richtigen und falschen Antworten '
            'nicht erlaubt.';
      }
    }
    final richtig = felder['richtig'];
    if (richtig is List &&
        richtig.cast<String>().any((z) => RegExp(r'\[.*\]').hasMatch(z))) {
      return 'Bei mehreren richtigen Antworten sind keine Lücken in '
          '[eckigen Klammern] möglich.';
    }
    final falsch = felder['falsch'];
    if (falsch is List) {
      String n(String s) => s.trim().toLowerCase();
      final fs = falsch.cast<String>().map(n).toList();
      if (fs.toSet().length != fs.length) {
        return 'Eine falsche Antwort steht doppelt da.';
      }
      final rs = (richtig is List
              ? richtig.cast<String>()
              : _zeilen(antwort.text))
          .map(n)
          .toSet();
      if (mehrfach && fs.any(rs.contains)) {
        return 'Eine falsche Antwort ist zugleich eine richtige.';
      }
    }
    return null;
  }

  Future<void> _senden(Map<String, Object?> felder) async {
    final f = _formatFehler(felder);
    if (f != null) {
      setState(() => fehler = f);
      return;
    }
    setState(() {
      speichert = true;
      fehler = null;
    });
    try {
      final hinweise =
          neu
          ? await Probe.karteNeu(widget.eintrag, felder)
          : await Probe.karteAendern(widget.eintrag, karte!.schluessel, felder);
      if (!mounted) return;
      if (hinweise.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(hinweise.join(' ')),
            duration: const Duration(seconds: 8)));
      }
      Navigator.of(context).pop(true);
    } on InhalteFehler catch (e) {
      if (mounted) {
        setState(() {
          speichert = false;
          fehler = e.text;
        });
      }
    }
  }

  /// Only what was changed goes: the server keeps the rest.
  Future<void> _speichern() async {
    final felder = <String, Object?>{};
    if (neu) {
      final lang = _zeilen(antwort.text);
      if (frage.text.trim().isEmpty || lang.isEmpty) {
        setState(() => fehler = 'Eine neue Karte braucht eine Frage und eine '
            'Antwort.');
        return;
      }
      if (mehrfach && lang.length < 2) {
        setState(() => fehler = 'Bei mehreren richtigen Antworten braucht es '
            'mindestens zwei, eine pro Zeile.');
        return;
      }
      if (mehrfach && _zeilen(falsch.text).isEmpty) {
        setState(() => fehler = 'Zum Ankreuzen braucht es mindestens eine '
            'falsche Antwort.');
        return;
      }
      felder['frage'] = frage.text.trim();
      felder[mehrfach ? 'richtig' : 'antwort'] =
          mehrfach ? lang : antwort.text.trim();
      final f = _zeilen(falsch.text);
      if (f.isNotEmpty) felder['falsch'] = f;
      await _senden(felder);
      return;
    }
    if (frage.text.trim() != _frage0.trim()) felder['frage'] = frage.text.trim();
    if (antwort.text.trim() != _antwort0.trim()) {
      felder[mehrfach ? 'richtig' : 'antwort'] =
          mehrfach ? _zeilen(antwort.text) : antwort.text.trim();
    }
    if (falsch.text.trim() != _falsch0.trim()) {
      felder['falsch'] = _zeilen(falsch.text);
    }
    if (felder.isEmpty) {
      Navigator.of(context).pop(false);
      return;
    }
    await _senden(felder);
  }

  Future<void> _streichen() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Karte streichen?'),
        content: const Text('Die Karte fliegt aus dem Entwurf. Das lässt sich '
            'dort im Konto nicht rückgängig machen.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Abbrechen')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Streichen')),
        ],
      ),
    );
    if (ok == true) await _senden({'loeschen': true});
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(neu ? 'Karte hinzufügen' : 'Karte ändern')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
              neu
                  ? 'Die neue Karte kommt ans Ende des Entwurfs im Konto.'
                  : 'Die Änderung gilt für den Entwurf im Konto. Die Karte '
                      'behält ihren Lernstand.',
              style: theme.textTheme.bodySmall),
          if (neu)
            SwitchListTile(
              key: const ValueKey('mehrfach-schalter'),
              contentPadding: EdgeInsets.zero,
              title: const Text('Mehrere richtige Antworten'),
              subtitle: const Text('Zum Ankreuzen, mindestens zwei richtige.'),
              value: mehrfach,
              onChanged:
                  speichert ? null : (v) => setState(() => mehrfach = v),
            ),
          const SizedBox(height: 12),
          TextField(
            controller: frage,
            minLines: 1,
            maxLines: 6,
            enabled: !speichert,
            decoration: const InputDecoration(labelText: 'Frage'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: antwort,
            minLines: 1,
            maxLines: 8,
            enabled: !speichert,
            decoration: InputDecoration(
              labelText: mehrfach
                  ? 'Richtige Antworten (eine pro Zeile)'
                  : 'Antwort',
              helperText: mehrfach
                  ? null
                  : 'Eine Lücke steht in [eckigen Klammern], mehrere Zeilen '
                      'sind möglich.',
              helperMaxLines: 2,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: falsch,
            minLines: 1,
            maxLines: 8,
            enabled: !speichert,
            decoration: const InputDecoration(
              labelText: 'Falsche Antworten (eine pro Zeile)',
              helperText: 'Für „Antwort wählen“, alle erscheinen. Leer lassen: '
                  'keine eigenen.',
              helperMaxLines: 2,
            ),
          ),
          if (fehler != null) ...[
            const SizedBox(height: 12),
            Text(fehler!, style: TextStyle(color: theme.colorScheme.error)),
          ],
          const SizedBox(height: 20),
          FilledButton.icon(
            style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52)),
            onPressed: speichert ? null : _speichern,
            icon: speichert
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.save),
            label: Text(speichert ? 'Speichert …' : 'Speichern'),
          ),
          if (!neu) ...[
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: speichert ? null : _streichen,
              icon: const Icon(Icons.delete_outline),
              label: const Text('Karte streichen'),
            ),
          ],
        ],
      ),
    );
  }
}
