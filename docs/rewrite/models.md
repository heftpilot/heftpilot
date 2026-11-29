# Inhalte: Liste, Karte, Antwort, Teil

Ersetzt `lib/models/answer.dart`, `subset.dart`, `voc.dart`, `word.dart`.

Fachliche Begriffe; die Aufteilung in Datenobjekte ist frei. Wie es neu
abgelegt wird, entscheidet Phase B zusammen mit `datenbank.md`.

## Liste

- Titel (z. B. „Englisch → Deutsch“, „Geographie: Luftbilder und Karten“) –
  heute zugleich **Anker für Lernstand und Stempel**.
- Beschreibung (z. B. „Stand 03.10.2026. Heft S. 1–4“), darf leer sein.
- Herkunft: Kennung des Server-Pakets; leer bei Listen, die von Hand aus
  einer Datei geladen oder früher in der App angelegt wurden. Die Herkunft
  wird **nie** aus der Listendatei gelesen, sondern nur vom Ladeweg gesetzt
  (Server-Paket → dessen Kennung; von Hand → leer; siehe `utils.md`,
  Klärung K20). Beim Aktualisieren eines Pakets werden genau seine Listen
  ersetzt.
- Arbeitsblätter: keine, eins oder mehrere, je mit Pfad auf dem Server,
  Titel, Quelle (Anzeige eigene Arbeit).
- Listen erscheinen in der Reihenfolge, in der sie geladen wurden.

## Karte

- Frage (Wort, Satz, Frage eines Hefteintrags; bei Vokabeln mit Hinweis in
  Klammern, wenn mehrdeutig, z. B. „sie (Mehrzahl)“).
- Gehört zu genau einer Liste; Reihenfolge innerhalb der Liste ist die
  Reihenfolge in der Datei und zählt (Teile beziehen sich auf Positionen).
- Medien je Seite (vorne/hinten): Bilder, Töne, Videos (YouTube), PDF – als
  strukturierte Angabe; leer bei reinen Textkarten (Auswertung eigene
  Arbeit).
- Für die geprüften Übungen: **Lückenwörter** (Wörter der Antwort, die in
  der Lücke getippt werden) und **eigene falsche Antworten** für die
  Auswahl. Beides optional; fehlt es, gibt es leere Listen, auch bei
  kaputten Angaben. Einträge, die kein Text sind, werden als Text gelesen.
- Nummern aus der Datei werden verworfen; jede geladene Karte ist neu.

## Antwort

- Eine Karte hat **keine, eine oder mehrere** Antworten (Bedeutungen),
  z. B. „Hund“ und „der Hund“. Reihenfolge zählt (Anzeige, Vorlesen).
- Eine Karte ohne Antwort wird trotzdem übernommen.
- Gleiche Antworten auf einer Karte werden in der Anzeige als Chips nur
  einmal gezeigt (siehe `listen-editor.md`).

## Teil

- Bereich einer Liste von Position „von“ bis Position „bis“
  (einschließlich), z. B. eine Heftseite. Eine Liste hat keine, einen oder
  mehrere Teile, in fester Reihenfolge (Reihenfolge in der Datei).
- Positionen zählen **ab 0**: die erste Karte ist Position 0.
- Fehlt „von“, gilt der Anfang der Liste; fehlt „bis“, das Ende.
- Grenzen außerhalb der Liste werden auf die Liste gekappt; bleibt danach
  kein Bereich übrig, wird der Teil nicht gezeigt.
- Die Teile werden als „Teil 1“, „Teil 2“ … nach ihrer Reihenfolge benannt
  (Anzeige: `voc_details_page.md`).

## Listendatei

Eine Listendatei (JSON, eine Liste je Datei) enthält fachlich:

- Titel, Beschreibung;
- optional Arbeitsblätter (je Pfad auf dem Server, Titel, Quelle);
- die Karten in Reihenfolge, je mit:
  - Frage;
  - Antworten in einem von zwei Formaten: eine einzelne Antwort als
    eigenes Feld (so liefern die Pakete des Servers heute) **oder** eine
    Liste von Antworten, jede mit ihrem Text (Format der früheren
    Sicherungen). Stehen beide an einer Karte, gelten beide, die einzelne
    zuerst. Fehlt beides: Karte ohne Antwort;
  - optional Medien (Angaben für vorne und hinten);
  - optional Lückenwörter und eigene falsche Antworten, je als Liste von
    Texten, als eigene Felder neben der Frage;
- die Teile, je mit „von“ und „bis“.

Weitere Felder (Nummern, Herkunft, künftig die Schlüssel aus
`datenbank.md` Abschnitt 2) werden ignoriert bzw. dort beschrieben. Die
genauen Feldnamen stehen in `database.md`, Schnittstellen; Beispiele für
beide Antwortformate liegen als Testdateien im Testordner.

Fehlen Karten oder Teile ganz, hat die Liste keine. Eine Datei, die kein
gültiges JSON ist, bricht das Laden ab (siehe `utils.md`, Fehlerfälle).

## Umwandlung

- Alle Inhalte müssen aus einer Listendatei gelesen und – solange es
  „Sichern“ gibt (Klärung K9) – wieder geschrieben werden können.
- Aus einer Listendatei vom Server kommen Medien und Arbeitsblätter als
  strukturierte Werte; die heutige Sicherung schreibt sie (und die
  Prüfangaben) als Text in die Datei. Beides muss gelesen werden.

Neu zu schreibende Tests: siehe `utils.md`, Abschnitt „Tests, die Phase B
neu schreiben soll“.
