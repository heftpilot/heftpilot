import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

/// The preview in the browser: a moderator opens a draft (or a released
/// entry) from the account pages and practises it as in the app. Started as
/// `/konto/app-vorschau/?basis=/konto/vorschau/e/<id>/&eintrag=<schluessel>`;
/// the server answers under `basis` with the same catalogue and packages as
/// for the app, protected by the login cookie of the same address.
class Vorschau {
  /// Only addresses of the preview below this path are taken, no others.
  static const praefix = '/konto/vorschau/';
  static final _form = RegExp(r'^/konto/vorschau/(?:[A-Za-z0-9_-]+/)+$');

  /// Login page of the account (401: not logged in).
  static const anmelden = '/konto/anmelden';

  /// Base address with a slash at the end, e.g. `/konto/vorschau/e/12/`.
  final String basis;

  /// `schluessel` of the entry to open; null: all entries of the package.
  final String? eintrag;

  /// false: the address had a `basis`, but not one of the preview.
  final bool gueltig;

  const Vorschau(this.basis, {this.eintrag, this.gueltig = true});

  /// The preview of this run of the app; null: the normal app.
  static Vorschau? aktuell;

  /// From the address of the page; null when it asks for no preview.
  static Vorschau? ausAdresse(Uri adresse) {
    final basis = adresse.queryParameters['basis'];
    if (basis == null) return null;
    final eintrag = adresse.queryParameters['eintrag']?.trim();
    return Vorschau(basis,
        eintrag: eintrag == null || eintrag.isEmpty ? null : eintrag,
        gueltig: basis.length < 200 && _form.hasMatch(basis));
  }

  /// The browser: the built web app (on the server) is only ever the
  /// preview, without `basis` it says that the address is none; a debug run
  /// (`flutter run -d chrome`) without `basis` is the normal app, for trying
  /// out the layout.
  static Vorschau? imBrowser(Uri adresse, {required bool release}) =>
      ausAdresse(adresse) ??
      (release ? const Vorschau('', gueltig: false) : null);

  /// Settings live in memory only: nothing of the preview stays in the
  /// browser (the database is in memory as well).
  static void nichtsSpeichern() {
    SharedPreferencesStorePlatform.instance =
        InMemorySharedPreferencesStore.empty();
  }
}
