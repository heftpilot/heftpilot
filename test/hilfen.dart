import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/daten/ablage.dart';
import 'package:heftpilot/utilities/reise.dart';
import 'package:heftpilot/utilities/wortkasten.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Documents and temporary folder of the app in a temporary directory.
class TestPfade extends Fake
    with MockPlatformInterfaceMixin
    implements PathProviderPlatform {
  final String pfad;
  TestPfade(this.pfad);

  @override
  Future<String?> getApplicationDocumentsPath() async => pfad;

  @override
  Future<String?> getTemporaryPath() async => '$pfad/tmp';
}

/// Fresh database in memory, empty settings, folders in [ordner].
Future<void> testUmgebung(Directory ordner,
    {Map<String, Object> einstellungen = const {}}) async {
  PathProviderPlatform.instance = TestPfade(ordner.path);
  await Directory('${ordner.path}/tmp').create(recursive: true);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  await Ablage.schliessen();
  Ablage.pfadFuerTests = inMemoryDatabasePath;
  SharedPreferences.setMockInitialValues(einstellungen);
  await Wortkasten.laden();
  await Reise.laden();
}

Future<void> testEnde(Directory ordner) async {
  await Ablage.schliessen();
  Ablage.pfadFuerTests = null;
  if (await ordner.exists()) await ordner.delete(recursive: true);
}
