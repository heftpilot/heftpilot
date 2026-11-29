# Listen aus Dateien laden und als Datei sichern

Ersetzt `lib/utilities/utils.dart`.

## Paket-ZIP laden (bleibt, wird gebraucht)

- Eine ZIP-Datei enthält eine oder mehrere Listen (je Liste eine
  Listendatei im JSON-Format, siehe `models.md`) und ggf. den Ordner
  „medien“ mit Bildern, Tönen usw.
- Als Liste gilt jede Datei **auf der obersten Ebene** der ZIP, deren Name
  auf „.json“ endet (Groß-/Kleinschreibung egal). Unterordner werden nicht
  nach Listen durchsucht; andere Dateien werden als Listen ignoriert.
- Laden: ZIP in einen leeren Arbeitsordner im Zwischenspeicher der App
  auspacken (ein alter Arbeitsordner vorher weg), die Listendateien der
  Reihe nach übernehmen, dann die Medien übernehmen, Arbeitsordner löschen.
- Medien: nur Dateien im obersten Ordner „medien“ (samt Unterordnern)
  werden an ihren Platz übernommen; Pfade, die aus diesem Ordner
  herausführen, werden verworfen (Medien-Logik ist eigene Arbeit).
- Reihenfolge: heute nach Dateinamen, **zeichenweise** sortiert
  (Großbuchstaben vor Kleinbuchstaben, „10“ vor „2“). Die Reihenfolge der
  Übernahme ist die Reihenfolge auf der Startseite (neue Listen stehen
  unten). → Klärung K21 (beibehalten, weil die Server-Pakete darauf
  abgestimmt sind, oder natürlich sortieren).
- Ergebnis: Zahl der übernommenen Listen.
- Optional mit Paketkennung: dann werden die Listen als „von diesem
  Server-Paket“ markiert. Der Inhalte-Server nutzt genau diesen Weg
  (erst neue Listen laden, dann die alten des Pakets löschen; bricht das
  Laden ab, entfernt der Inhalte-Teil die halb geladenen – eigene Arbeit).
- Von Hand: **nur** über Einstellungen „Importieren“ (der Eltern-Bereich
  hat keinen Import; ohne Inhalte-Server verweist er nur auf diesen Weg).
  Dateiauswahl des Systems, nur ZIP-Dateien (Bezeichnung
  „Heftpilot-Listen“; auf dem iPhone über den Dateityp ZIP-Archiv).
  Abbruch der Auswahl → nichts laden.
- Von Hand geladene Listen gelten **immer** als eigene Listen (ohne
  Paket-Herkunft); eine Herkunftsangabe in der Datei zählt nicht. Folge:
  Lädt man ein Server-Paket oder eine Sicherung von Hand, stehen nach dem
  nächsten Server-Update beide Fassungen auf der Startseite. → Klärung K20
  (Vorschlag: Herkunft aus der Datei übernehmen, wenn das Paket auf diesem
  Gerät eingerichtet ist, oder beim Laden warnen).

## Fehlerfälle beim Laden (heute)

- Eine kaputte Listendatei bricht das Laden ab. Bis dahin übernommene
  Listen bleiben beim Laden von Hand stehen (nur der Server-Weg räumt sie
  weg); der Arbeitsordner bleibt bis zum nächsten Laden liegen; es gibt
  keine Meldung. → Klärung K8 (Vorschlag: nichts halb übernehmen,
  aufräumen, verständliche Meldung).
- ZIP, in der die Listen in einem Unterordner liegen (gezippter Ordner)
  → 0 Listen, ohne Hinweis. Vorschlag im Rahmen von K8: Hinweis „Keine
  Listen in der Datei gefunden“.
- Leere ZIP → 0 Listen, kein Fehler.

## Alle Listen sichern (Entscheidung offen → Klärung K9)

Heutiges Verhalten:

- Jede Liste wird als Listendatei geschrieben (Dateiname nach der
  internen Nummer der Liste), alle zusammen in eine ZIP-Datei
  „Heftpilot_Export_<Zeitzahl>.zip“ (fortlaufende Zeitzahl in
  Millisekunden, kein lesbares Datum) und über das Teilen-Menü des Handys
  weitergegeben.
- In den Dateien stehen auch interne Nummer und Paket-Herkunft; beides wird
  beim Laden verworfen. Medien und Lernstand sind **nicht** dabei.
- Ohne Listen stürzt das Sichern ab; eine Rückmeldung gibt es nie.
- Eine einzelne Liste als Datei teilen gibt es noch, wird aber nirgends
  angeboten.

Vorschlag: entfällt ganz (Listen kommen vom Server, Lernstand wird ohnehin
nicht gesichert). Falls es bleibt: Dateiname mit Datum und Uhrzeit im
Klartext, ohne Listen Hinweis „Keine Listen zum Sichern“ statt Absturz,
Medien mitsichern oder ausdrücklich sagen, dass sie fehlen.

## Formate

Inhalt einer Listendatei fachlich: `models.md` (Abschnitt „Listendatei“);
genaue Feldnamen: `database.md`, Schnittstellen; künftige Schlüssel:
`datenbank.md` Abschnitt 2. Beide Antwortformate (eine Antwort als
einzelnes Feld je Karte; eine Liste von Antworten je Karte) werden heute
gelesen; ob das zweite bleibt, ist offene Entscheidung 2 (README).

## Tests, die Phase B neu schreiben soll

Heute gibt es Tests für das Laden einer einzelnen Listendatei (beide
Antwortformate, zweimal dieselbe Datei), das Ersetzen eines Pakets, Medien
beim Laden, Lückenwörter/falsche Antworten und die Sprachen für die
Vorlese-Schalter. **Nicht** abgedeckt und neu zu schreiben:

- ZIP laden: Reihenfolge der Listen, Nicht-JSON-Dateien ignorieren, Listen
  in Unterordner (0 Listen), leere ZIP, kaputte Listendatei (nichts halb
  übernommen, Arbeitsordner weg).
- Von Hand geladene Listen ohne Paket-Herkunft (bzw. Verhalten nach K20).
- Sichern, falls es bleibt, auch ohne Listen.
- Teile: Zählung ab 0, fehlende Grenzen, Kappen am Listenende (`models.md`).
- Karte ohne Antwort, doppelte Antworten.
- Neuanfang: alte Datenbankdatei wird gelöscht, Einstellungen bleiben;
  Löschen einer Liste ohne zurückbleibende Karten, Antworten, Teile.
- Gespeicherte Design-Wahl wird nach dem Update weiter verwendet.
