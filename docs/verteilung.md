# Heftpilot verteilen

| Weg | Für wen | Altersgrenze | Updates | Gültig |
|---|---|---|---|---|
| **TestFlight** | Erwachsene, Kinder ab 13 | Apple-ID ab 13 | automatisch über TestFlight | 90 Tage je Build |
| **Ad hoc** | Kinder unter 13, Familie | keine | neuen Link öffnen | 1 Jahr (Profil) |
| **Android (APK)** | Familie, Eltern | keine | neue APK darüber installieren | – |
| App Store | später evtl. Klasse | keine (4+) | App Store | – |
| **Vorschau im Browser** | Moderatoren, Lehrkräfte | – | neu einspielen | – |

App Store: lizenzrechtlich möglich – der Quelltext ist seit dem
Neuschreiben eigene Arbeit unter Apache-2.0 (docs/rewrite/).

## Notlösung: TestFlight mit der Apple-ID eines Elternteils

TestFlight ist für Apple-IDs unter 13 gesperrt. Auf dem Gerät des Kindes:

1. Einstellungen → [Name] → **Medien & Käufe** → Abmelden → mit der
   Apple-ID des Elternteils anmelden (nur dort, **nicht** bei iCloud).
2. TestFlight installieren, Einladung annehmen, Heftpilot installieren.
3. Medien & Käufe wieder auf die Apple-ID des Kindes zurückstellen.
   Heftpilot bleibt installiert.

Für jedes Update wieder kurz wechseln. Deshalb dauerhaft: Ad hoc.

## Ad hoc (ohne TestFlight)

Die App wird nur für registrierte Geräte signiert und per Link installiert.
Bis zu 100 Geräte je Jahr im Apple-Developer-Konto.

### 1. Gerätekennung (UDID) ermitteln – ohne Mac

- Windows: App **„Apple Geräte“** (Windows 11) oder **iTunes** öffnen,
  iPhone per Kabel anschließen, dem Computer vertrauen.
- Gerät auswählen → in der Übersicht auf die **Seriennummer** klicken, bis
  **UDID** erscheint → Rechtsklick/Strg+C zum Kopieren.
- UDIDs gehören **nicht** in dieses Repo.

### 2. Gerät bei Apple registrieren

developer.apple.com → Certificates, Identifiers & Profiles → **Devices** →
„+“ → Platform iOS, Name z. B. „Familie iPhone 1“, UDID einfügen → Register.

### 3. Workflow „Ad hoc Familie“ in Codemagic

1. Den bestehenden Workflow **duplizieren** und „Ad hoc Familie“ nennen.
2. **Build:** nur iOS, Mode Release.
3. **iOS code signing:** Automatic, API-Schlüssel wie beim App-Store-Workflow
   („Heftpilot“), **Provisioning profile type: Ad hoc**, Bundle identifier
   „Heftpilot“ (`de.mistit.heftpilot`). Codemagic erzeugt das Ad-hoc-Profil
   mit **allen** registrierten Geräten.
4. **Distribution:** App Store Connect **aus**. E-Mail-Benachrichtigung an,
   damit der Link zum `.ipa` kommt.
5. Bauen. Ergebnis: `heftpilot.ipa` unter Artifacts.

Wird ein Gerät neu registriert, muss neu gebaut werden – erst dann steht
es im Profil.

### 4. Auf dem iPhone installieren

Das `.ipa` braucht einen Installationslink (iOS installiert Apps nicht aus
Mail oder Dateien-App):

- **Diawi** (diawi.com): `.ipa` hochladen → Link/QR-Code → auf dem iPhone in
  **Safari** öffnen → Installieren. Die App enthält keine persönlichen Daten;
  die Links laufen nach einiger Zeit ab.
- Alternative: Firebase App Distribution (Codemagic-Integration), dort
  ebenfalls mit registrierten UDIDs.

Danach: Einstellungen → Allgemein → VPN und Geräteverwaltung prüfen, falls
iOS nach dem Entwickler fragt (bei Ad hoc meist nicht nötig).

Passiert beim Tippen auf „Installieren“ gar nichts, ist auf Kinder-Geräten
meist die **Bildschirmzeit** schuld: Inhalt & Datenschutz → Käufe im App
Store → „Apps installieren“ kurz erlauben, installieren, wieder sperren.
Startet die App nicht: Einstellungen → Datenschutz & Sicherheit →
**Entwicklermodus** einschalten (seit iOS 16 für Ad-hoc-Apps nötig).

Ohne fremden Dienst geht es auch über einen eigenen Webserver mit gültigem
HTTPS-Zertifikat: `.ipa`, ein `manifest.plist` und eine Seite mit dem Link
`itms-services://?action=download-manifest&url=<https-Adresse des Manifests>`.

### 5. Updates

Neu bauen → neuen Link öffnen → installiert über die vorhandene App; Listen,
Stempel und Einstellungen bleiben (gleiche Bundle-ID). Versionsregel wie in
[`CLAUDE.md`](../CLAUDE.md) („Build & Release“). Das Ad-hoc-Profil gilt ein
Jahr; danach neu bauen.

## Android: APK über heftpilot.de

**Regel:** Wird eine Version im App Store freigegeben, kommt dieselbe Version
als APK auf die öffentliche Seite (Schritte 2–4 unten). So haben iPhone und
Android immer denselben Stand.

Die APK kommt aus **Codemagic** (Workflow für Android, gleicher Schlüssel wie
alle früheren Versionen, deshalb lässt sie sich als Update über die
installierte App legen). Codemagic baut aus GitHub, also zuerst committen und
nach `github` pushen. Das Verteilungsskript liegt nicht in diesem Repo (es
kennt den Server und den geheimen Testordner); die Adresse der öffentlichen
Seite ist `https://www.heftpilot.de/app/android/`.

1. **Version setzen** (`pubspec.yaml`, Regel in [`CLAUDE.md`](../CLAUDE.md)),
   committen, nach `github` pushen. Bei Apple oder Android schon
   hochgeladene Versionen nie wiederverwenden: gleiche Version, neuer Build
   → `+2`; sonst die nächste Nummer (`26.11.3` → `26.11.4`).
2. **APK aus Codemagic laden** und in einen beliebigen Ordner legen. Vor dem
   Hochladen die Version prüfen, damit nicht der alte Stand veröffentlicht
   wird:

   ```
   aapt dump badging app-release.apk | findstr package:
   ```

   Es muss `versionName` und `versionCode` der gewünschten Version stehen
   (`26.11.3` → `26110301`, siehe „Build & Release“ in `CLAUDE.md`).
3. **Hochladen in den Testordner** (geheimer Ordner auf dem Server, nicht
   öffentlich): das Skript `app_verteilen.py` mit dem Pfad der APK aufrufen.
   Es meldet Version, `versionCode` und Größe. Auf dem Handy aus dem
   Testordner installieren und ausprobieren.
4. **Freigeben**: `app_verteilen.py --freigeben` kopiert die APK vom Testordner
   auf die öffentliche Seite. Erst das macht sie für alle sichtbar, die den
   Link kennen. Das Freigeben ist ein einfaches Kopieren und darf wiederholt
   werden. Danach die Seite am Handy öffnen und die Datei laden.

Hinweise:

- Unter Windows kann die Erfolgsmeldung am Ende an einem Pfeilzeichen
  scheitern (`UnicodeEncodeError: 'charmap' codec`), obwohl schon kopiert
  wurde. Mit `set PYTHONIOENCODING=utf-8` vor dem Aufruf erscheint sie.
- Eine auf dem Rechner gebaute APK (`flutter run --release`) ist für Tests auf
  dem eigenen Gerät gedacht, nicht für die Verteilung. Sie stimmt weder
  in der Größe noch sicher in der Signatur mit der Codemagic-APK überein.
- iPhone und iPad gibt es öffentlich nur über den App Store und TestFlight;
  Ad-hoc-IPAs verlinkt die Seite nicht mehr.

## Vorschau im Browser (Web)

Die Web-Fassung ist keine eigene App für Kinder, sondern nur die Vorschau
für Entwürfe auf dem Server (Ablauf und Regeln: [`rewrite/main.md`](rewrite/main.md),
„Vorschau im Browser“). Sie liegt unter `/konto/app-vorschau/` und ist nur
angemeldet erreichbar.

### Bauen

```
powershell -ExecutionPolicy Bypass -File tool\web_bauen.ps1
```

Das Skript baut mit `flutter build web --release --no-web-resources-cdn
--pwa-strategy=none --base-href /konto/app-vorschau/` und packt `build\web`
als `build\app-web.zip` (etwa 19 MB; Pfade mit `/`, ohne Debug-Symbole).
Dazu legt es die Ersatzschriften für Emoji und Symbole (Noto, SIL OFL) nach
`fonts/ersatz/`: Flutter holt sie sonst von fonts.gstatic.com, was die CSP
der Vorschau verbietet (Kästchen statt ✗, 💪, Flaggen). Das Skript lädt sie
beim ersten Bauen von dort, nach den Pfaden, die in `main.dart.js` stehen,
und hebt sie in `build\schriften` auf; `web/flutter_bootstrap.js` zeigt die
App mit `fontFallbackBaseUrl` auf den eigenen Server.
`--pwa-strategy=none` meldet keinen Service Worker an, damit kein alter
Stand im Browser hängen bleibt; Flutter warnt, dass der Schalter wegfallen
wird (dann im Skript streichen).

### Einspielen

In einem Schritt (baut und spielt ein):

```
powershell -ExecutionPolicy Bypass -File tool\web_einspielen.ps1
```

Mit `-OhneBauen` nimmt es die vorhandene `build\app-web.zip`. Wohin, steht
nicht im Repo, sondern in zwei Umgebungsvariablen (einmal mit `setx`
setzen): `HEFTPILOT_SERVER_SSH` (`benutzer@host` des Servers) und
`HEFTPILOT_SERVER_PFAD` (der Ordner mit `einspielen/` und
`heftpilot-server/` dort). Auf dem Server einmalig: der Ordner `einspielen/`
gehört dem Benutzer, und ein sudoers-Eintrag (NOPASSWD) erlaubt genau den
einen `docker compose … app-web`-Aufruf; dann braucht es kein Passwort.
Fehlt das, geht `-Alt` (ZIP ins Home-Verzeichnis, `sudo mv`, `ssh -t` fragt
nach dem Passwort). Von Hand heißt das:

1. Die ZIP in den Einspiel-Ordner des Servers kopieren (BETRIEB.md §9 in
   `heftpilot-server`). Darf der eigene Benutzer dort nicht schreiben: erst
   per `scp` ins Home-Verzeichnis, dann mit `sudo mv` hinüber.
2. Im Ordner von `heftpilot-server`:
   `docker compose run --rm werkzeug app-web /einspielen/app-web.zip`.
   Der vorige Stand bleibt einmal als Rücksprung.
3. An einem Entwurf „In der App ansehen“ öffnen.

Neu einspielen, sobald sich an Übungen, Layout oder Medien etwas ändert,
das man in der Vorschau sehen soll. Die Version steht in der Meldung des
Werkzeugs; sie folgt `pubspec.yaml`.
