# Rahmen mit Navigationsleiste

Ersetzt `lib/pages_layout.dart`.

## Was der Nutzer sieht

- Unten eine Navigationsleiste mit den Hauptbereichen. Heute vier:
  **Start** (Haus), **Reisepass** (Stempel), **Neue Liste** (Plus im Kreis),
  **Einstellungen** (Zahnrad). Beschriftet wird nur der gewählte Eintrag.
- **Neue Liste entfällt** mit dem Listen-Editor (siehe `listen-editor.md`).
  Neu also drei Einträge: Start, Reisepass, Einstellungen.
- Die App startet mit **Start** gewählt.
- Ein Tipp auf einen Eintrag tauscht den Inhalt darüber aus; die Leiste
  bleibt stehen. Kein Wischen zwischen den Bereichen.
- Beim Wechsel in einen Bereich erscheint er frisch aufgebaut, mit
  aktuellen Zahlen (die Startseite lädt Kacheln und Balken neu); die
  vorherige Scrollposition bleibt nicht erhalten. Ein Tipp auf den schon
  gewählten Bereich ändert nichts.
- Der Wechsel zu „Einstellungen“ ist nicht geschützt; die Eltern-PIN
  kommt erst beim Eltern-Eintrag in den Einstellungen.

## Übungs- und Detailseiten

- Listen-Seite, Karteikarten, Schreiben, Auswahl, Lücke, Ergebnis laufen
  **ohne** Navigationsleiste (ganzer Bildschirm, nur Zurück oben), damit das
  Kind nicht versehentlich mitten in der Runde den Bereich wechselt.
  Allgemein: Alles, was aus einem Bereich heraus geöffnet wird, liegt über
  dem ganzen Bildschirm ohne Leiste – auch Kopfrechnen, die
  Arbeitsblatt-Ansicht und Seiten aus Reisepass oder Einstellungen
  (Eltern-Bereich usw.).
- Nach dem Löschen einer Liste springt die App zurück auf **Start** mit
  Leiste, „Start“ ist markiert, und der Verlauf der vorherigen Seiten ist
  weg (Zurück führt nicht in die gelöschte Liste).

## Randfälle

- Kehrt man aus einer Übung zurück, werden Fortschrittsbalken und Stempel
  auf der Seite darunter neu geladen (siehe die Beschreibungen der
  Startseite und der Listen-Seite, dort auch die Ausnahme K6).
