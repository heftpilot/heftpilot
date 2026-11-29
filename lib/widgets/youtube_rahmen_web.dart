import 'dart:ui_web' as ui_web;

import 'package:flutter/widgets.dart';
import 'package:heftpilot/utilities/medien.dart';
import 'package:web/web.dart' as web;

final _angemeldet = <String>{};

/// The player as an `<iframe>` of youtube-nocookie in the page (the
/// preview's Content-Security-Policy allows only this frame).
Widget youtubeRahmen(String id) {
  if (!Medien.youtubeIdOk(id)) return const SizedBox.shrink();
  final typ = 'heftpilot-youtube-$id';
  if (_angemeldet.add(typ)) {
    ui_web.platformViewRegistry.registerViewFactory(typ, (int _) {
      final rahmen = web.HTMLIFrameElement()
        ..src = Medien.youtubeEinbettung(id)
        ..referrerPolicy = 'strict-origin'
        ..allow = 'autoplay; encrypted-media; picture-in-picture; fullscreen'
        ..allowFullscreen = true;
      rahmen.style
        ..border = '0'
        ..width = '100%'
        ..height = '100%';
      return rahmen;
    });
  }
  return HtmlElementView(viewType: typ);
}
