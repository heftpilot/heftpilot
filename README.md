# Heftpilot

> **In English:** Heftpilot is a learning app (Flutter, iOS and Android) for
> pupils from grade 5 that practises the contents of their **own school
> notebooks**: vocabulary, questions on notebook entries, mental arithmetic –
> offline, without an account, without ads, with a reading and spelling aid
> and a passport with stamps as a reward. Contents come from the class's
> content server or from files. **Children learn to check the AI:** the
> notebook is the original, they report cards that do not match it and find
> AI mistakes hidden on purpose. Heftpilot is made for German schools;
> identifiers and texts use German domain terms on purpose, comments are in
> English – see the [glossary](GLOSSARY.md). Licence: Apache-2.0.

Lern-App für Schülerinnen und Schüler, die mit den Inhalten **aus ihren
eigenen Schulheften** übt: Vokabeln, Fragen zu Hefteinträgen, später
Einmaleins und Lernwörter. Offline, ohne Konto, ohne Werbung.

**Kinder prüfen die KI:** Das Heft ist das Original, die KI liefert nur eine
Abschrift, die Fehler haben kann. Mit „Hier stimmt was nicht“ meldet das Kind
eine Karte, die nicht zu seinem Heft passt. Schalten die Eltern „Versteckte
KI-Fehler“ ein, steckt in manchen Übungen absichtlich ein Fehler, den es mit dem
Heft findet. Mit einer KI chattet das Kind nie.

## Unterstützen

> **In English:** Heftpilot is free and without ads. If you like it, you can
> support its development with a voluntary contribution:
> https://www.heftpilot.de/unterstuetzen.html

Heftpilot ist kostenlos und ohne Werbung. Wer die Entwicklung unterstützen
möchte, kann das mit einem freiwilligen Beitrag tun:
https://www.heftpilot.de/unterstuetzen.html

## Ursprung

Heftpilot ist aus [QuizFlow](https://github.com/douxxtech/QuizFlow)
(GPL-3.0, github.com/douxxtech/QuizFlow) entstanden und wurde als eigene
Arbeit neu geschrieben – aus einer schriftlichen Funktionsbeschreibung,
nicht durch Umformulieren des alten Codes. Verfahren, Messungen und
Ergebnis: [docs/rewrite/](docs/rewrite/README.md). Die Historie mit
QuizFlow bleibt im Repository erhalten.

## Was Heftpilot kann

- **iOS und Android** (App-Kennung `de.mistit.heftpilot`).
- **Üben:** Karteikarten zum Lernen; Schreiben, Auswahl und Lücke zum
  Abfragen. Ein Wortkasten wählt Runden von höchstens 12 Karten (fällige
  zuerst); sicher ist eine Karte, wenn sie an einem späteren Tag noch
  richtig ist.
- **Reisepass:** Ab 90 % sicheren Karten gibt es einen Stempel – je
  Sachfach-Liste bzw. je Heftseite einer Vokabelliste; Belohnungen legen
  die Eltern fest.
- **Runden belohnen:** Eine Runde mit mindestens 75 % richtig bringt ein
  Puzzleteil der nächsten Stadt (6 Teile, gezeichnetes Bild aus Flagge, Name, Wahrzeichen
  und markierter Lage auf der Weltkarte) und ein kurzes Spiel, die **Stadt-Erkundung** (Flagge zuordnen,
  Wahrzeichen raten, Ort auf der Weltkarte antippen, für Städte in Europa
  auf einer vergrößerten Europakarte; über 100 Städte, nach
  den ersten 30 zuerst Deutschland und die Nachbarländer). Dazu ein
  Tagesziel und eine Serie ohne Strafe (ein freier Tag pro Woche). Spiel,
  Spielzeit und Tagesziel stellen die Eltern ein; alles bleibt auf dem Gerät.
- **Statistik und Vorschläge** (nur auf dem Gerät, nichts geht an den
  Server): je Karte wie oft geübt und falsch, je Tag Übungsminuten (je Runde
  höchstens 15) und Runden, keine Uhrzeiten. Der Kasten „Heute dran“ schlägt
  höchstens drei Dinge vor (Anlass in den nächsten 14 Tagen, fällige,
  schwierige, neue Karten). Das Kind sieht „Mein Fortschritt“, die Eltern
  „Was wurde geübt“ (Wochen, Fächer bis zur Liste, schwierigste Karten,
  „Statistik löschen“).
- **Meine Klassen** (Eltern-Bereich, ab Version 26.12): bis zu acht Klassen
  auf einem Gerät, eine davon aktiv – zum Beispiel zwei Kinder auf einem
  Handy. Gewechselt wird nur im Eltern-Bereich unter „Meine Klassen“ (Zeile
  antippen); dort lassen sich Klassen auch umbenennen, entfernen und per
  QR-Code hinzufügen. Die App hält nur die Listen der aktiven Klasse in der
  Datenbank; die Pakete der anderen liegen als ZIP-Dateien im
  Dokumentenordner der App (`heftpilot_pakete/<klasse>/`), ihre Zugänge im
  Schlüsselbund bzw. Keystore. Lernstand, Stempel und Sterne bleiben je Klasse
  erhalten. Die stündliche Prüfung auf Neues schaut auch in die anderen
  Klassen; hat eine Neues, steht in „Meine Klassen“ ein Punkt (geladen wird
  beim Wechseln).
- **Demo-Klasse:** Auf einer neuen Installation ohne Inhalte-Server steht auf
  der Startseite „Demo-Klasse ausprobieren" (Beispielinhalte, ohne Adresse
  abzutippen). Sie ist ein Eintrag wie jede Klasse: unter „Meine Klassen“
  hinzufügen, wechseln oder entfernen; eine eigene Klasse bleibt dabei
  unberührt.
- **Eltern-Bereich:** eine kurze Hauptseite mit Zeilen für Heftseiten
  pflegen, Meine Klassen, Fortschritt, Belohnungen, Üben, Inhalte und Fächer
  sowie Hilfe und Sicherheit; jede öffnet eine eigene Seite.
- **Elternkonto an der letzten Stelle** (ab Version 26.12.3): „Heftseiten
  pflegen“ öffnet das Elternkonto wieder auf der Seite, auf der man zuletzt
  war, und an derselben Stelle (Scrollposition; ein Sprungziel wie
  `#zeile-…` geht vor) – höchstens 12 Stunden lang, danach wieder auf der
  Übersicht. Gemerkt wird nur auf dem Gerät (Einstellungen, je Konto und
  Klasse), nur Seiten des Kontos, keine Anmeldung, Bestätigung, Links mit
  Token, Downloads oder Dateien; einmalige Meldungen (`ok`, `fehler`,
  `r_…` für „rückgängig“) fallen aus der Adresse. Ein Link aus der App (z. B.
  zu einem Entwurf) geht vor; antwortet die gemerkte Seite mit einem Fehler,
  wird sie vergessen. Zur Übersicht führt der Link „Übersicht“ im Kopf der
  Seite.
- **Fehler melden** (ab Version 26.12.2, im Eltern-Bereich unter „Hilfe und
  Sicherheit“ ein- und ausschaltbar, Standard an): Nach der Antwort kann das
  Kind „Hier stimmt was nicht“ antippen (Auswahl, Lücke, Schreiben,
  Karteikarte) und einen von vier festen Gründen wählen, kein Freitext. Die
  Meldung ändert weder Lernstand noch Stempel und bleibt auf dem Gerät
  (Tabelle `meldung`: Kennung (UUID), Klasse, Karte, Liste, Paketversion,
  Grund, Datum – kein Name, keine Antwort des Kindes; je Karte und
  Paketversion einmal). Unter „Gemeldete Fehler“ sehen die Eltern sie, löschen
  einzelne und geben den Rest als Datei (Format `heftpilot-meldungen`, für das
  Elternkonto), als Text oder per „Per Mail senden“ weiter; die App sendet
  nichts selbst. „Im Elternkonto einreichen“ öffnet die Seite des Kontos im
  Browser (nur die Klasse steht im Link, nie die Meldungen); dort wählen die
  Eltern die geteilte Datei aus. Die Moderatoren bestätigen oder verwerfen die
  Meldung; die App holt das aus `meldungen.json` der Klasse (höchstens einmal
  je Stunde, nur wenn Meldungen vorliegen) und zeigt dem Kind einmal „Du
  hattest recht!“ bzw. „Diesmal stimmte es doch“.
  Pro Liste lässt sich der Knopf im Paket mit `meldeknopf: false` abschalten.
  **Versteckte KI-Fehler** (ab 26.12.4, Eltern-Schalter, Standard aus):
  Listen mit `versteckte_fehler: true` können Karten mit `ki_fehler`
  (`falsch`, `warum`, `heftstelle`) tragen; die Karte hat ihre richtige
  Antwort. Ist der Schalter an, zeigt die App stattdessen die falsche; das
  Kind soll sie mit dem Heft vergleichen. Tippt es auf „Hier stimmt was
  nicht“, kommt „Gut erkannt!“ mit Lösung, Grund und Heftstelle (keine
  Meldung gespeichert); sonst steht die Lösung beim Weiter. Solche Karten
  ändern nie Lernstand, Statistik oder Belohnungen und kommen nur in
  Auswahl und Karteikarten vor, nicht beim Schreiben. Entwürfe aus dem Moderatoren-Versuch (Probe)
  lassen sich nicht melden.
- **Lernhilfe** (Eltern-Bereich, ein- und ausschaltbar, Standard an) für
  alle, denen Lesen und Schreiben noch schwerfällt:
  - eine von mehreren Bedeutungen reicht („unheimlich, gruselig“),
    Optionales in Klammern darf fehlen („I'm (I am)“),
  - kleine Schreibfehler zählen als richtig, aber nur bei längeren Wörtern
    (bis 5 Zeichen exakt – sonst würde „Hand“ für „Hund“ zählen; 6–8 Zeichen
    1 Fehler, ab 9 Zeichen 2); die richtige Schreibweise wird trotzdem gezeigt,
  - Vergleich Buchstabe für Buchstabe statt rotem X, Vorlesen und
    Buchstabieren,
  - Schrift [Andika](https://software.sil.org/andika/) (SIL OFL),
    Wörter werden automatisch vorgelesen.
- Eingabe ohne Autokorrektur, Wortvorschläge und typografische Apostrophe.
- Kopfrechnen (Einmaleins, Plus und Minus, Textaufgaben).
- Lernstand und Stempel hängen an stabilen Schlüsseln der Inhalte und
  bleiben erhalten, wenn ein Paket neu geladen wird.

## Inhalte vom Server

Statt ZIP-Dateien von Hand lädt Heftpilot Pakete auch von einem eigenen
Server: im Eltern-Bereich Adresse des Klassenordners (nur https), Benutzer
und Passwort eintragen (gespeichert im Schlüsselbund bzw. Keystore). Der
Server liefert `katalog.json` und `pakete/<fach>.zip` (gebaut von
`heftpilot-inhalte/tools/bauen.py`). Die App prüft höchstens einmal in der
Stunde auf Neues und zeigt auf der Startseite „Neue Inhalte – Jetzt laden“;
Einstellungen → „Inhalte vom Server“ listet alle Pakete. Beim
Aktualisieren werden nur die Listen des Pakets ersetzt, Lernstand und
Stempel bleiben.

## Bessere Stimmen zum Vorlesen

Heftpilot nutzt die Sprachausgabe des Geräts. In der App: Einstellungen →
„Bessere Stimmen laden“ (Anleitung) und „Deutsche/Englische Stimme“ (Auswahl
mit Probehören).

- **Android/Samsung:** Einstellungen → Eingabehilfe → TalkBack → Einstellungen
  → Text-zu-Sprache (TalkBack bleibt aus) → Bevorzugte Engine
  „Spracherkennung und -Synthese von Google“ → Zahnrad → Sprachdaten
  installieren: Deutsch und Englisch (UK).
- **iPhone:** Einstellungen des iPhones → Bedienungshilfen → Lesen & Sprechen
  (älteres iOS: Gesprochene Inhalte) → Stimmen → Deutsch bzw. Englisch →
  eine „(Premium)“-Stimme laden.

## Inhalte

Die Listen einer Klasse kommen vom Inhalte-Server: Im Eltern-Bereich
„Mit QR-Code verbinden“ (der Code steht im Elternkonto auf der Website) oder
Adresse, Benutzer und Passwort von Hand eingeben, oder auf einer leeren
Startseite „Ich habe schon einen Zugang“ (Anmeldung im Elternkonto, dort
„Diese App verbinden“); die Demo-Klasse zeigt die App mit Beispielinhalten.
Jede weitere Klasse kommt dazu, ohne die bisherigen zu ersetzen. Der Server liefert Pakete (ZIP mit JSON-Dateien,
eine Datei pro Liste):

```json
{"title": "Englisch → Deutsch", "description": "…",
 "words": [{"word": "scary", "definition": "unheimlich, gruselig"}],
 "subsets": [{"from": 0, "to": 28}]}
```

`definition` (eine Antwort) oder `answers: [{"answer": "…"}]` (mehrere,
nur noch gelesen); `subsets` sind 0-basierte, inklusive Indizes, z. B. eine
Heftseite. Pakete des Servers (Format 6) liefern zusätzlich je Karte
`dokument`, `schluessel` und bei Vokabeln `richtung`, je Liste `datum`,
je Teil `dokument` und `titel`. Feldnamen und Regeln:
[docs/rewrite/database.md](docs/rewrite/database.md).

## Entwickeln

```bash
flutter pub get
flutter analyze
flutter test
flutter run
```

iOS-Builds laufen über Codemagic (kein Mac nötig), Verteilung über
TestFlight.

## Lizenz

Apache-2.0, siehe [LICENSE](LICENSE) – © 2026 Michael Steigemann. Schrift
Andika: SIL Open Font License, siehe
[assets/fonts/OFL-Andika.txt](assets/fonts/OFL-Andika.txt). Die Umrisse der
Weltkarte (`assets/weltkarte.json`) stammen aus
[Natural Earth](https://www.naturalearthdata.com/) (Public Domain, 1:110m,
vereinfacht). Die Lizenzen
der verwendeten Pakete zeigt die App unter Einstellungen → „Über
Heftpilot“.
