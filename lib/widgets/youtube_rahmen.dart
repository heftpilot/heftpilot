// The YouTube player of the browser preview; phones and tablets play
// YouTube in the closed web view of YoutubeSeite and never load this.
export 'youtube_rahmen_io.dart'
    if (dart.library.js_interop) 'youtube_rahmen_web.dart';
