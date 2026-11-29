# Karte in einer Übersicht (Frage und Antwort)

Ersetzt `lib/widgets/word_card.dart`.

## Wo sie vorkommt

- Listen-Seite, Abschnitt „Alle Karten:“.
- Ergebnis-Seite, unter „<n> richtig 😊👏“ und „<n> zum Üben 💪“.

## Aussehen

- Karte mit etwa 8 Punkten Innenabstand, Inhalt mittig.
- Oben die Frage (groß, etwa 20 Punkte, wie eine einzelne Antwort).
- Etwa 20 Punkte Abstand, darunter die Antwort:
  - genau eine Antwort → als Text, groß (etwa 20 Punkte);
  - mehrere Antworten (z. B. „Hund“, „der Hund“) → nebeneinander als
    kleine **Antwort-Chips**, umbrechend, kleiner Abstand (etwa 5 Punkte).
    Nur lesbar: nicht antippbar, nicht löschbar. Gleiche Antworten erscheinen
    nur einmal, in der gespeicherten Reihenfolge; zu lange Chip-Texte werden
    abgeschnitten. Diese Anzeige muss bleiben, auch ohne Listen-Editor
    (siehe `listen-editor.md`).
  - Heute steht das Chip-Feld (bei mehreren Antworten und auch bei keiner)
    in fester Höhe von etwa 75 Punkten, auch wenn nur eine Reihe Chips
    darin ist; mehr Reihen scrollt man innerhalb des Felds. → Klärung K16
    (Vorschlag: Höhe nach Inhalt).
- Solange die Antworten noch geladen werden: kleiner Ladekreis. Fehler beim
  Laden: „Fehler: <Fehlertext>“.
- Antworten nur einmal laden: Kehrt man auf die Seite zurück, sollen die
  Karten nicht kurz den Ladekreis zeigen (heute flackert das).

## Daten

Frage und alle Antworten der Karte. Medien (Bilder, Ton) werden hier
**nicht** gezeigt.

## Randfälle

- Karte ohne Antwort → heute unter der Frage eine leere Fläche von etwa 75
  Punkten (das leere Chip-Feld), keine Fehlermeldung. → Klärung K16
  (Vorschlag: nur die Frage, keine leere Fläche).
