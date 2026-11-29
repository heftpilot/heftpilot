{{flutter_js}}
{{flutter_build_config}}

// Fonts for emoji and symbols come from the own server (tool/web_bauen.ps1
// puts them into fonts/ersatz/), not from fonts.gstatic.com.
_flutter.loader.load({
  config: {
    fontFallbackBaseUrl: 'fonts/ersatz/',
  },
});
