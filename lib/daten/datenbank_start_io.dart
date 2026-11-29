import 'dart:io';

import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Phones use the system SQLite; a computer (development) the bundled one.
void datenbankEinrichten() {
  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }
}
