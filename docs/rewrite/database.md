# Lokale Datenbank (heutiger Stand, fachlich)

Ersetzt `lib/utilities/database.dart`. Anforderungen an die neue Datenbank
und den Umstieg (Neuanfang): [`datenbank.md`](datenbank.md).

## Was heute gespeichert wird

Eine Datenbankdatei im Dokumentenordner der App mit Listen (Titel,
Beschreibung, Paket-Herkunft, Arbeitsblätter), Karten (Frage, Medien,
Lückenwörter/falsche Antworten), Antworten (null, eine oder mehrere je
Karte) und Teilen einer Liste (von/bis). Antworten gehören zu einer Karte;
wie die neue Ablage geschnitten wird, ist frei.

Kennungen sind fortlaufende Nummern der Datenbank, **nicht** stabil: beim
Neuladen eines Pakets bekommen Listen und Karten neue Nummern. Deshalb
hängt der Lernstand heute nicht an der Datenbank, sondern an Listentitel und
Frage (siehe `datenbank.md`). Heutiger Stand der Datei ist **Stufe 7**;
ältere Stufen kommen auf den Familiengeräten nicht vor (die neue App muss
nur Stufe 7 lesen).

Listen und Karten erscheinen heute in der Reihenfolge, in der sie angelegt
wurden – es gibt keine ausdrückliche Sortierung (Folge: ein aktualisiertes
Paket rutscht auf der Startseite ans Ende, → Klärung K7).

## Was die App damit tut

- Listen anzeigen; eine Liste mit ihren Karten (in Reihenfolge), deren
  Antworten und ihren Teilen öffnen.
- Paket ersetzen: die Listen eines Pakets finden und entfernen, die neuen
  übernehmen (erst neu übernehmen, dann alt entfernen).
- Liste löschen – mit allen Karten, Antworten und Teilen (keine Waisen).
- **Liste aus einer Listendatei übernehmen:** neue Kennungen vergeben (die
  aus der Datei gehören zu einer anderen Datenbank), Karten in
  Dateireihenfolge mit ihren Antworten, Teile. Eine Karte ohne Antwort wird
  trotzdem angelegt; fehlen Karten oder Teile in der Datei, gibt es keine;
  eine ungültige Datei bricht ab. Zweimal dieselbe Datei übernehmen ergibt
  zwei Listen ohne Konflikt. Die Paket-Herkunft setzt der Ladeweg (Server),
  nie die Datei.
- Liste als Listendatei schreiben (nur für „Alle Listen sichern“, → Klärung
  K9).

## Mängel, die neu nicht wieder auftreten sollen

- Werte werden teils direkt in Abfragen eingesetzt statt als Parameter
  (Titel mit Hochkomma bricht die Suche).
- Einige Lösch-/Änderungsaufrufe warten nicht auf ihr Ende.
- Debug-Ausgaben auf der Konsole.

## Schnittstellen zum Einlesen (Interoperabilität)

Damit die neue App die Design-Wahl behält, die alte Datei aufräumt und die
Pakete des Servers lesen kann, braucht Phase B einige **Fakten über Datei-
und Datenformate**. Sie sind Schnittstellen, kein geschützter Ausdruck
(Datei-, Tabellen- und Feldnamen; vgl. Art. 6 Software-Richtlinie). Die neue
App verwendet sie **nur zum Einlesen**; ihre eigene Ablage benennt sie frei.

Die alte Datenbankdatei wird **nicht** gelesen (Umstieg mit Neuanfang,
`datenbank.md` Abschnitt 4); die neue App löscht sie beim ersten Start. Ihr
Dateiname ist `quizflowDB.sqlite` im Dokumentenordner der App.

**Einstellungsspeicher (Schlüssel/Wert der Plattform):** Die Design-Wahl
liegt unter `theme` mit den Werten `light`, `dark`, `system` (fehlt = System)
und muss nach dem Update erhalten bleiben. Lernstand (`wortkasten`),
Reisepass, Belohnungen, Vorlesen, Lernhilfe und Inhalte-Server stehen in
eigenen Dateien (Wortkasten, Reise, Vorlesen, Lernhilfe, Inhalte) und sind
dort sichtbar; Lernstand, Stempel, Belohnungen und gemerkte Schreib-Runden
beginnen in der neuen Version leer.

**Listendatei (Paketformat des Servers, maßgeblich `heftpilot_format`,
Paketbau, und die Beispieldateien in `test/fixtures/`):** eine JSON-Datei je
Liste mit

- `title`, `description`
- `words`: Karten in Reihenfolge, je `word` (Frage) und **entweder**
  `definition` (eine Antwort als Text) **oder** `answers` (Liste von
  Objekten mit `answer`); optional `medien` mit `vorne` und `hinten` (je eine
  Liste von Medien mit `art`, `quelle` und `datei` bzw. `server` bzw. `id`
  bei YouTube), `luecken` und `falsch` (Listen von Texten)
- `subsets`: Teile, je `from` und `to` (Positionen ab 0, `to` einschließlich)
- optional `arbeitsblaetter`: je `server`, `titel`, `quelle`

- seit Formatversion 6 (Server, 11.10.2026): je Karte `dokument`,
  `schluessel` und bei Vokabeln `richtung` (`hin` oder `zurueck`); je Liste
  `datum` (jüngstes Heft-Datum, für die Sortierung der Startseite, Klärung
  K7); je Teil einer Vokabelliste `dokument` und `titel` (z. B. „Heft S. 5“;
  Kapitel mit eigenem Stempel, Klärung K1)

Unbekannte Felder ignoriert die App (so lesen ältere Versionen künftige
Pakete).
