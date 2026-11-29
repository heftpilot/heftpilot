import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

/// The browser (preview): SQLite as WebAssembly (`web/sqlite3.wasm`) in the
/// page itself, no worker; the database is kept in memory only.
void datenbankEinrichten() {
  databaseFactory = databaseFactoryFfiWebNoWebWorker;
}
