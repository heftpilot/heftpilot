import 'dart:convert';

import 'package:heftpilot/daten/inhalt.dart';
import 'package:heftpilot/daten/schluessel.dart';

/// Reads one list file (JSON, format of the server packages; field names in
/// docs/rewrite/database.md). Unknown fields are ignored, so older app
/// versions read newer packages.

/// A list file that cannot be read. [text] is shown to the parents.
class ListenFehler implements Exception {
  final String text;
  const ListenFehler(this.text);
  @override
  String toString() => text;
}

/// A list read from a file, not yet in the database.
class ListenEntwurf {
  final String titel;
  final String beschreibung;
  final String? datum;
  final String? arbeitsblaetterJson;
  final List<Karte> karten;
  final List<Teil> teile;
  final String klasse;

  /// Kind and place in the outline (server packages from format 2 on).
  final ListenArt? art;
  final int? heft;
  final String? thema;
  final int? reihenfolge;
  final int? heftseite;

  /// See [Liste.meldeknopf] and [Liste.versteckteFehler].
  final bool meldeknopf;
  final bool versteckteFehler;

  /// Key given when two lists of one load would have the same.
  final String? _eigenerSchluessel;

  const ListenEntwurf({
    this.meldeknopf = true,
    this.versteckteFehler = false,
    required this.titel,
    required this.beschreibung,
    required this.datum,
    required this.arbeitsblaetterJson,
    required this.karten,
    required this.teile,
    required this.klasse,
    this.art,
    this.heft,
    this.thema,
    this.reihenfolge,
    this.heftseite,
    String? schluessel,
  }) : _eigenerSchluessel = schluessel;

  String get schluessel =>
      _eigenerSchluessel ?? listenSchluessel(klasse, titel, karten);

  /// The same list with another key.
  ListenEntwurf mitSchluessel(String neu) => ListenEntwurf(
        titel: titel,
        beschreibung: beschreibung,
        datum: datum,
        arbeitsblaetterJson: arbeitsblaetterJson,
        karten: karten,
        teile: teile,
        klasse: klasse,
        art: art,
        heft: heft,
        thema: thema,
        reihenfolge: reihenfolge,
        heftseite: heftseite,
        meldeknopf: meldeknopf,
        versteckteFehler: versteckteFehler,
        schluessel: neu,
      );

  /// Documents of the server cards, without repeats.
  List<String> get dokumente => {
        for (final k in karten)
          if (k.dokument.isNotEmpty && !k.dokument.startsWith(eigenesDokument))
            k.dokument
      }.toList();
}

/// Parses [text]; [klasse] is the class folder of the content server (empty
/// for files loaded by hand). [name] names the file in error messages.
ListenEntwurf listeLesen(String text, {String klasse = '', String? name}) {
  final Object? daten;
  try {
    daten = jsonDecode(text);
  } on FormatException {
    throw ListenFehler(_fehler(name, 'ist keine gültige Listendatei'));
  }
  if (daten is! Map) {
    throw ListenFehler(_fehler(name, 'enthält keine Liste'));
  }
  final titel = _text(daten['title']) ?? '';
  final dokumentOhneServer = '$eigenesDokument$titel';

  // cards with a deliberately wrong answer only count in a list that says so
  final versteckteFehler = daten['versteckte_fehler'] == true;
  final karten = <Karte>[];
  for (final w in _liste(daten['words'])) {
    if (w is! Map) continue;
    final frage = _text(w['word']) ?? '';
    final dokument = _text(w['dokument']);
    final richtung = Richtung.ausText(w['richtung']);
    final schluessel = _text(w['schluessel']);
    final mitServer = dokument != null && dokument.isNotEmpty;
    // multiple choice: older apps show the joined answer, this one the list
    final richtig = _texte(w['richtig']);
    karten.add(Karte(
      kiFehler: versteckteFehler &&
              richtig.length < 2 &&
              _texte(w['luecken']).isEmpty &&
              _texte(w['falsch']).isEmpty
          ? _kiFehler(w['ki_fehler'])
          : null,
      frage: frage,
      antworten: richtig.length >= 2 ? richtig : _antworten(w),
      richtig: richtig.length >= 2 ? richtig : const [],
      beleg: _text(w['beleg']),
      medien: _jsonText(w['medien']),
      luecken: _texte(w['luecken']),
      falsch: _texte(w['falsch']),
      klasse: klasse,
      dokument: mitServer ? dokument : dokumentOhneServer,
      schluessel: mitServer && schluessel != null && schluessel.isNotEmpty
          ? schluessel
          : frageSchluessel(frage),
      richtung: mitServer ? richtung : null,
    ));
  }

  final teile = <Teil>[
    for (final s in _liste(daten['subsets']))
      if (s is Map)
        Teil(
          von: _zahl(s['from']),
          bis: _zahl(s['to']),
          dokument: _text(s['dokument']),
          titel: _text(s['titel']),
        ),
  ];

  final ort = daten['ort'] is Map ? daten['ort'] as Map : const {};
  return ListenEntwurf(
    art: ListenArt.ausText(daten['art']),
    heft: _zahl(ort['heft']),
    thema: _text(ort['thema']),
    reihenfolge: _zahl(ort['reihenfolge']),
    heftseite: _zahl(ort['heftseite']),
    titel: titel,
    beschreibung: _text(daten['description']) ?? '',
    datum: _text(daten['datum']),
    arbeitsblaetterJson: _jsonText(daten['arbeitsblaetter']),
    karten: karten,
    teile: teile,
    klasse: klasse,
    meldeknopf: daten['meldeknopf'] != false,
    versteckteFehler: versteckteFehler,
  );
}

/// `{"falsch": …, "warum": …, "heftstelle": …}`; null without a wrong
/// answer to show (then the card is an ordinary one).
KiFehler? _kiFehler(Object? wert) {
  if (wert is! Map) return null;
  final falsch = _text(wert['falsch'])?.trim() ?? '';
  if (falsch.isEmpty) return null;
  return KiFehler(
      falsch: falsch,
      warum: _text(wert['warum']) ?? '',
      heftstelle: _text(wert['heftstelle']) ?? '');
}

String _fehler(String? name, String was) =>
    name == null ? 'Die Datei $was.' : '„$name“ $was.';

/// Single answer first, then the list of answers (older backups).
List<String> _antworten(Map w) {
  final ergebnis = <String>[];
  final einzeln = _text(w['definition']);
  if (einzeln != null) ergebnis.add(einzeln);
  for (final a in _liste(w['answers'])) {
    final t = a is Map ? _text(a['answer']) : null;
    if (t != null) ergebnis.add(t);
  }
  return ergebnis;
}

List<Object?> _liste(Object? wert) => wert is List ? wert : const [];

String? _text(Object? wert) => wert == null ? null : '$wert';

int? _zahl(Object? wert) => switch (wert) {
      int i => i,
      num n => n.toInt(),
      String s => int.tryParse(s.trim()),
      _ => null,
    };

/// Texts from a list; also from a list written as text (older backups).
/// Anything else gives an empty list.
List<String> _texte(Object? wert) {
  var w = wert;
  if (w is String) {
    try {
      w = jsonDecode(w);
    } on FormatException {
      return const [];
    }
  }
  if (w is! List) return const [];
  return [
    for (final e in w)
      if (e != null) '$e'
  ];
}

/// Structured values (media, worksheets) are stored as JSON text; older
/// backups already wrote them as text.
String? _jsonText(Object? wert) {
  if (wert == null) return null;
  if (wert is String) return wert.isEmpty ? null : wert;
  return jsonEncode(wert);
}
