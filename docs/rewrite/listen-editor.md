# Listen-Editor – entfällt

Betrifft `lib/widgets/voc_editor_page.dart`, `subset_editor_card.dart`,
`word_editor_card.dart`, `dismissible_card.dart` und
`lib/widgets/InputChip/*` (Eingabe-Chips).

**Entfällt – Inhalte kommen vom Server, Bearbeiten im Browser/MCP.**
Fehler in einer Liste werden in der Abschrift (Klassen-Repo) korrigiert und
sind dann für alle weg; Änderungen auf dem Gerät würden beim nächsten
Aktualisieren ohnehin überschrieben.

## Was heute daran hängt und was bleiben muss

An diesen Dateien hängen in der übrigen App nur: der Eintrag in der
Navigationsleiste, der Stift auf der Listen-Seite und die Antwort-Chips in
der Karten-Übersicht und im Schreiben. Laden und Sichern von Listen hängen
nicht am Editor.

| Heute | Neu |
|---|---|
| Eintrag **„Neue Liste“** in der Navigationsleiste | entfällt (drei Einträge: Start, Reisepass, Einstellungen; `pages_layout.md`) |
| Stift **„Liste bearbeiten“** auf der Listen-Seite | entfällt; „Liste löschen“ bleibt (`voc_details_page.md`) |
| Im Editor: **eine Liste aus JSON-Datei** importieren | entfällt; Listen von Hand nur noch als ZIP über Einstellungen „Importieren“ (`utils.md`). Der Eltern-Bereich hat keinen Import. |
| Hinweis im Editor „Diese Liste kommt vom Inhalte-Server …“ | entfällt mit dem Editor |
| **Antwort-Chips** (mehrere Antworten nebeneinander) in der Karten-Übersicht und im Schreiben | **bleibt als reine Anzeige**, Verhalten siehe unten. Kein Hinzufügen, Löschen, Vorschlagen. |
| **Eigene Listen** in der App anlegen | entfällt. Vorhandene eigene Listen werden beim Umstieg nicht übernommen (Neuanfang, → Klärung K22); man lädt sie als Datei neu. |
| Server-Listen auf dem Gerät **geändert** | Solche Änderungen gehen bei der Umstellung verloren, weil Pakete neu vom Server geladen werden (gewollt). |
| Liste in **Teile gliedern** im Editor | entfällt; Teile kommen aus dem Paket |
| Wischen zum Löschen einer Karte/eines Teils im Editor | entfällt |

## Antwort-Chips (Anzeige)

- Jede Antwort ein kleiner Chip mit ihrem Text, nebeneinander mit kleinem
  Abstand (etwa 5 Punkte, auch zwischen den Reihen), umbrechend.
- Gleiche Antworten erscheinen nur einmal. Zu langer Text wird am
  Chip-Rand abgeschnitten.
- Nicht bearbeitbar, kein Löschkreuz.
- **Karten-Übersicht** (`word_card.md`): Chips nur bei mehreren Antworten;
  eine Antwort steht als großer Text da, keine Antwort → nur die Frage.
  Chips dort nicht antippbar.
- **Schreiben** (`write_page.md`): unter „Richtig wäre:“; Tipp auf einen
  Chip liest diese Antwort vor.
- Höhe: Das Chip-Feld hat heute eine **feste** Höhe – etwa 75 Punkte in
  der Karten-Übersicht, etwa 70 im Schreiben –, auch wenn nur eine Reihe
  da ist; mehr Reihen werden darin gescrollt. → Klärung K16 (Vorschlag:
  Höhe nach Inhalt, höchstens etwa drei Reihen, dann scrollen).

## Antwortformate beim Laden

Das Laden liest heute zwei Kartenformate: eine Antwort als Einzelfeld (wie
die Pakete des Servers) und eine Liste von Antworten je Karte (Format der
früheren Sicherungen, ursprünglich aus QuizFlow). Das zweite braucht nur,
wer solche Sicherungen mitbringt. Empfehlung der Prüfung: beim Lesen
beide Formate behalten, geschrieben wird nur das Paketformat des Servers.
→ offene Entscheidung 2 (README).
