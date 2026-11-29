// The database engine for each platform; the browser gets its own file so
// that phones and computers never load the web libraries.
export 'datenbank_start_io.dart'
    if (dart.library.js_interop) 'datenbank_start_web.dart';
