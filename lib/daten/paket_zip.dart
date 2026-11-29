import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/daten/gliederung.dart';
import 'package:heftpilot/daten/listendatei.dart';
import 'package:heftpilot/utilities/medien.dart';
import 'package:path_provider/path_provider.dart';

/// Loads a ZIP with lists: every `.json` file at the top level is one list,
/// the folder `medien/` holds pictures and sounds. Used by the content
/// server (with a package id).
class PaketZip {
  /// Unpacks [zip], reads all lists and takes them over – all or nothing:
  /// a broken list file throws [ListenFehler] and nothing is changed.
  /// With [paket] the lists replace the earlier lists of that package.
  /// Returns the number of lists (0: none found, nothing changed).
  ///
  /// With [nur] only the lists it accepts are taken over (the draft out of
  /// a whole subject package); if it accepts none, all are kept.
  static Future<int> laden(File zip,
      {String? paket,
      String klasse = '',
      PaketGliederung? gliederung,
      bool Function(ListenEntwurf)? nur}) async {
    final arbeit =
        Directory('${(await getTemporaryDirectory()).path}/heftpilot_import');
    if (await arbeit.exists()) await arbeit.delete(recursive: true);
    await arbeit.create(recursive: true);
    try {
      final archiv = _archiv(await zip.readAsBytes());
      final listen = <(String, List<int>)>[];
      for (final f in archiv) {
        final name = f.name.replaceAll('\\', '/');
        if (!f.isFile || !_pfadOk(name)) continue;
        final inhalt = f.readBytes();
        if (inhalt == null) continue;
        if (!name.contains('/') && name.toLowerCase().endsWith('.json')) {
          listen.add((name, inhalt));
        } else if (name.startsWith('medien/')) {
          final ziel = File('${arbeit.path}/$name');
          await ziel.parent.create(recursive: true);
          await ziel.writeAsBytes(inhalt);
        }
      }
      var entwuerfe = _entwuerfe(listen, klasse);
      if (nur != null) {
        final auswahl = entwuerfe.where(nur).toList();
        if (auswahl.isNotEmpty) entwuerfe = auswahl;
      }
      if (entwuerfe.isEmpty) return 0;
      final anzahl = await Ablage.uebernehmen(entwuerfe,
          paket: paket, gliederung: gliederung);
      await Medien.ausZipUebernehmen(arbeit);
      return anzahl;
    } finally {
      if (await arbeit.exists()) await arbeit.delete(recursive: true);
    }
  }

  /// The browser (preview): the ZIP from memory. The media are not taken
  /// out; the browser shows them from the server (`datei/<pfad>`).
  static Future<int> ausBytes(List<int> bytes,
      {String? paket, String klasse = '', PaketGliederung? gliederung}) async {
    final listen = <(String, List<int>)>[];
    for (final f in _archiv(bytes)) {
      final name = f.name.replaceAll('\\', '/');
      if (!f.isFile || !_pfadOk(name)) continue;
      if (name.contains('/') || !name.toLowerCase().endsWith('.json')) continue;
      final inhalt = f.readBytes();
      if (inhalt != null) listen.add((name, inhalt));
    }
    final entwuerfe = _entwuerfe(listen, klasse);
    if (entwuerfe.isEmpty) return 0;
    return Ablage.uebernehmen(entwuerfe, paket: paket, gliederung: gliederung);
  }

  static Archive _archiv(List<int> bytes) {
    const keinZip = ListenFehler('Die Datei ist kein ZIP-Archiv.');
    // every ZIP starts with "PK"
    if (bytes.length < 4 || bytes[0] != 0x50 || bytes[1] != 0x4B) {
      throw keinZip;
    }
    try {
      return ZipDecoder().decodeBytes(bytes);
    } catch (_) {
      throw keinZip;
    }
  }

  static List<ListenEntwurf> _entwuerfe(
      List<(String, List<int>)> listen, String klasse) {
    // character by character, as the server packages expect ("10" < "2")
    listen.sort((a, b) => a.$1.compareTo(b.$1));
    return [
      for (final (name, inhalt) in listen)
        listeLesen(_utf8(inhalt, name), klasse: klasse, name: name),
    ];
  }

  static bool _pfadOk(String name) =>
      name.isNotEmpty &&
      !name.startsWith('/') &&
      !name.contains(':') &&
      !name.split('/').contains('..');

  static String _utf8(List<int> bytes, String name) {
    try {
      return utf8.decode(bytes);
    } on FormatException {
      throw ListenFehler('„$name“ ist keine gültige Listendatei.');
    }
  }
}
