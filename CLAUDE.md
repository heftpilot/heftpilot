# CLAUDE.md

Heftpilot – Flutter-Lern-App unter Apache-2.0. Ursprünglich aus QuizFlow
(GPL-3.0) entstanden, als eigene Arbeit neu geschrieben ([docs/rewrite/](docs/rewrite/README.md)).
Überblick und Format: [README.md](README.md). Konzept, Phasen und Entscheidungen liegen
privat in `para-notizen/1 Projects/Lern-App/konzept.md`.

## Regeln

- **Das Repo muss jederzeit veröffentlicht werden können.** Keine Namen
  von Kindern, keine Schule, keine Diagnosen (z. B. Legasthenie),
  keine Lerninhalte aus privaten Heften außer kleinen, neutralen
  Test-Fixtures, keine Zugangsdaten oder Tokens. Inhalte kommen per
  Import bzw. später aus einem getrennten Daten-Repo.
  **Einzige Ausnahme:** der absichtlich öffentliche Zugang zur Demo-Klasse
  (`lib/utilities/demo.dart`, Entscheidung vom 14.10.2026). Er liest nur die
  Demo-Klasse mit Beispielinhalten; alle anderen Klassen antworten ihm mit
  401. Nicht entfernen, und keinen anderen Zugang danebenlegen.
- Herkunft QuizFlow sichtbar lassen (README „Ursprung“, Einstellungen
  „Ursprung: QuizFlow“, Git-Historie). **Keinen Code aus QuizFlow
  übernehmen** – der Quelltext steht unter Apache-2.0; ein Remote `upstream`
  auf QuizFlow wird nicht mehr gebraucht.
- Lernhilfe-Logik gehört in `lib/utilities/lernhilfe.dart` und hat
  Tests in `test/lernhilfe_test.dart`; Änderungen an der Antwortprüfung
  immer mit Test.
- Inhalte kommen nur noch vom Server (Pakete aus `heftpilot-server`, Zugang
  per QR-Code oder von Hand); die App hat keinen Datei-Import mehr.
  Format-Änderungen hier und im Paketbau (`heftpilot_format`) gemeinsam.

## Befehle

```bash
flutter pub get && flutter analyze && flutter test
```

Flutter liegt unter `C:\app\flutter\bin`. Windows-Entwicklermodus ist aus,
daher meldet `flutter create`/Plugin-Builds „requires symlink support“ –
`pub get`, `analyze` und `test` laufen trotzdem.

## Build & Release

- **Build-Nummer je Version ab 1** (seit 04.10.2026, ab `26.10.2+1`): die
  Zahl hinter dem `+` beginnt bei jeder neuen Version mit `1`; braucht
  dieselbe Version einen weiteren Build (z. B. Upload fehlgeschlagen
  nach Verarbeitung bei Apple), `+2`, `+3` … Apple vergleicht
  Build-Nummern nur innerhalb einer Version. In Codemagic darf **kein**
  Pre-build Script die Build-Nummer überschreiben (das alte mit
  `PROJECT_BUILD_NUMBER + 100` ist entfernt).
- Android braucht einen immer steigenden `versionCode`; er wird in
  `android/app/build.gradle.kts` aus der Version berechnet:
  `26.10.2+1` → `26100201` (höchstens 99 Builds je Version).
- **Version = Kalender: `JJ.M.n`** (seit 04.10.2026, `26.10.0`) – Jahr,
  Monat, laufende Nummer im Monat. Neue Funktionen in einem neuen Monat →
  `26.11.0`; weitere Stände im selben Monat → `26.10.1`, `26.10.2`. Von Hand
  in `pubspec.yaml` setzen, wenn ein TestFlight-/App-Store-Build kommen
  soll; nie zurückzählen; im Commit nennen. Hat mit QuizFlow nichts mehr zu
  tun.
- Warum so: App Store Connect lehnt niedrigere Versionen und schon
  hochgeladene Build-Nummern derselben Version ab. Bisher hochgeladen:
  `1.4.0+5` (QuizFlow), `1.5.0` und `26.10.0`–`26.10.2` mit Builds ab 104
  (altes Codemagic-Skript, 26.10.2 = 106); `26.10.3` ist die erste Version
  mit `(1)`. Steht in TestFlight wieder eine Zahl über 100, läuft das alte
  Pre-build Script noch – in Codemagic löschen.
- Signiert über das eigene Apple-Konto (Einzelperson; Verkäufer im Store
  ist Michael Steigemann). Codemagic: App-Store-Connect-API-Schlüssel
  „Heftpilot“ (User settings → Integrations → App Store Connect).
- Codemagic baut aus GitHub (`buhao75/heftpilot`, Remote `github`) –
  Commits also auch dorthin pushen: `git push origin main` (Gitea) und
  `git push github main`.
- Codemagic: Distribution → App Store Connect → „Submit to TestFlight“.
- **Commit-Nachrichten auf Englisch** (seit 12.10.2026, öffentliches Repo):
  Betreff und Text englisch, deutsche Fachbegriffe aus dem Code dürfen
  stehen (`Heftstelle`, `pruefen`) – das Glossar `GLOSSARY.md` erklärt sie.
  Gilt für `heftpilot`, `heftpilot-server`, `heftpilot-inhalte`; private
  Repos (Klassen-Repos, homelab-config, para-notizen) bleiben deutsch.
- **Android-APK mitziehen:** Gibt Michael eine Version im App Store frei,
  kommt dieselbe Version als APK aus Codemagic auf den Server
  (`https://www.heftpilot.de/app/android/`). Ablauf:
  [`docs/verteilung.md`](docs/verteilung.md), „Android: APK über heftpilot.de“.
  Nach einer App-Store-Freigabe daran erinnern.
- **Verteilung:** TestFlight erst ab 13 Jahren (Apple-ID). Für jüngere
  Kinder Ad hoc mit registrierten Geräten (eigener Codemagic-Workflow
  „Ad hoc Familie“) – Schritte in [`docs/verteilung.md`](docs/verteilung.md).
  Keine UDIDs ins Repo.
- **Veröffentlichung** (je Klasse/Schule, kostenlos, freiwillige Beiträge
  per PayPal – Link nicht in der App): [`docs/veroeffentlichung.md`](docs/veroeffentlichung.md).
- `ITSAppUsesNonExemptEncryption = false` in `Info.plist` (keine
  Export-Compliance-Abfrage bei jedem Upload).
