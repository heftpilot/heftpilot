# Schreiben (Antwort tippen)

Ersetzt `lib/widgets/write_page.dart`.

## Wozu

Geprüfte Übung: Das Kind sieht die Frage und tippt die Antwort. Die App
prüft mit der Lernhilfe-Prüfung (eigene Arbeit: Normalisierung, kleine
Schreibfehler, Vergleich Buchstabe für Buchstabe; Groß-/Kleinschreibung
zählt nie als Fehler). Zählt für den Stempel.
Nach einem Fehler gilt die Lernmethode **anschauen – abdecken – schreiben –
vergleichen**: abschreiben, solange das Wort sichtbar ist, wäre immer
richtig und brächte nichts.

## Start

Die Übung wird wie die Karteikarten für eine ganze Liste oder für einen
Teil einer Liste gestartet (von der Listen-Seite bzw. einer Teil-Kachel).
Sie kennt dabei die Karten, den Namen des Kapitels (Liste bzw. „<Liste> ·
Teil <n>“) für den Stempel, die Liste für den Lernstand, und ob in Runden
geübt wird. Die Runde „Die Übungskarten nochmal“ hat kein Kapitel und
keinen Lernstand.

## Runde bilden und fortsetzen

- Mit Runden und bekannter Liste wählt der Wortkasten bis zu 20 Karten
  (eigene Logik); sonst alle übergebenen Karten, gemischt.
- **Unterbrochene Runde fortsetzen:** Je Kapitel merkt sich die App die
  laufende Runde so, dass sie mit denselben Karten, derselben Reihenfolge
  der noch offenen Karten und denselben Zählern ✓/✗ weitergehen kann. Der
  Stand wird jedes Mal festgehalten, wenn eine Karte erscheint; die bei der
  Unterbrechung gerade offene Karte kommt deshalb noch einmal. Beim
  nächsten Öffnen erscheint die Meldung „Weiter bei Karte <i> von <n>“
  (6 Sekunden) mit dem Knopf „Von vorn“ in der Meldung. Ohne Kapitel
  (Übungskarten-Runde) wird nichts gemerkt.
- Karten, deren erste Antwort schon im Lernstand steht, werden nach dem
  Fortsetzen nicht noch einmal bewertet. Ausnahme heute: War die Karte bei
  der Unterbrechung gerade falsch beantwortet, ist ihre Bewertung schon im
  Lernstand, die Karte wird nach dem Fortsetzen aber erneut bewertet
  → Klärung K18 (Vorschlag: ausschließen).
- Neu angefangen wird, wenn eine der noch offenen Karten nicht mehr da ist
  (z. B. Liste neu geladen), keine Karte mehr offen ist oder der gemerkte
  Stand unlesbar ist. Fehlen nur schon erledigte Karten, geht es weiter;
  die Runde wird um diese Karten kürzer.
- „Von vorn“ (auch als Knopf mit Neustart-Symbol in der Kopfleiste, nur
  mit Kapitel): gemerkten Stand vergessen, neue Runde, Zähler auf 0. In der
  neuen Runde gilt wieder die erste Antwort je Karte für den Lernstand;
  was in der abgebrochenen Runde schon bewertet wurde, bleibt im Lernstand.
- Ist die Runde fertig, wird der gemerkte Stand gelöscht.
- Beim Öffnen die Sprachausgabe aufwärmen (eigene Logik); Ladekreis, bis
  die erste Karte da ist.
- **Ohne Karten** geht es sofort zur Ergebnis-Seite (0 %) → Klärung K10.

## Bildschirm (scrollbar)

- Kopfleiste „Schreiben“, Vorlesen-An/Aus (eigene Deko), ggf. „Von vorn“.
- Flugbalken: Anteil erledigter Karten an der Runde, Text „Karte <i> von
  <n>   ✓ <auf Anhieb richtig>   ✗ <falsch>“. Erledigt ist eine Karte erst,
  wenn sie nicht mehr in der Runde vorkommt (eine falsche, die noch einmal
  kommt, zählt noch als offen); <i> = erledigte + 1, höchstens <n>.
  ✗ = Zahl der Karten, die in dieser Runde mindestens einmal falsch waren.
- Die Frage auf **Heftpapier**: Medien der Vorderseite (Bilder etwa 150
  hoch), Frage groß und fett, Lautsprecher „Vorlesen“ daneben (liest die
  Frage). Während des Lobs nach einer richtigen Antwort ist der Rahmen um
  das Heftpapier grün (sanft eingeblendet, etwa eine Viertelsekunde).
- Eingabefeld mit Beschriftung „Deine Antwort“ und Knopf **„Prüfen“**
  (Senden-Symbol); die Eingabetaste prüft ebenfalls. Nach einem Fehler
  zusätzlich **„Weiter“** (Überspringen-Symbol) links davon.
- **Das Handy darf nichts korrigieren:** keine Autokorrektur, keine
  Vorschläge, keine Rechtschreibprüfung, keine typografischen
  Anführungszeichen/Striche, keine automatische Großschreibung.
- Cursor im Feld, Tastatur offen.

## Prüfen

- Die Frage wird bei jedem Erscheinen der Karte vorgelesen, wenn
  automatisches Vorlesen für die Vorderseite an ist.
- Antwort gegen alle Antworten der Karte prüfen. **Zusätzlich gelten die
  Antworten anderer Karten mit derselben Frage** („sie“ → „they“ ist auch
  richtig, wenn die Karte „she“ erwartet). Gesucht wird unter den Karten,
  mit denen die Übung gestartet wurde (Teil bzw. Liste; in der
  Übungskarten-Runde nur unter den falschen Karten).
- Nur die **erste** Antwort je Karte und Runde geht in den Wortkasten
  (richtig/falsch, ohne Obergrenze – Schreiben kann bis „sicher“ führen).
  Heute zählt eine Antwort, die nur über eine andere Karte gleicher Frage
  richtig ist, dort als **falsch**, obwohl das Kind „Richtig!“ sieht
  → Klärung K5 (Vorschlag: als richtig zählen).
- **Leeres Feld** abschicken zählt als falsche Antwort (auch im Lernstand
  und im ✗-Zähler); gezeigt wird dann ohne Vergleich nur die richtige
  Antwort bzw. alle Antworten.
- Eine Karte ohne Antwort ist immer falsch.

### Richtig

- „Richtig! 😊👏“ grün; war es nur fast richtig (kleine Schreibfehler, nur
  mit Lernhilfe): „Richtig! 👍“ und darunter der Vergleich (s. u.).
- „Auch möglich: …“ mit den übrigen richtigen Antworten dieser Karte und
  der Karten gleicher Frage, ohne Doppelte, mit „ · “ getrennt. Weggelassen
  wird nur, was genau der Eingabe entspricht (nach einem fast richtigen
  Treffer steht die gemeinte Antwort deshalb mit dabei).
- Medien der Rückseite (Bilder etwa 150 hoch).
- Bei richtiger Antwort wird nichts vorgelesen.
- **Mehrere Bedeutungen:** Mit Lernhilfe reicht eine. Ohne Lernhilfe
  erscheint dieselbe Karte nach dem Lob sofort wieder (Frage wird erneut
  vorgelesen, Zähler rückt nicht vor); jetzt gelten nur noch die
  Bedeutungen, die noch fehlen – eine schon geschriebene noch einmal zu
  schreiben ist falsch. Nach einem Fehler kommt die Karte ans Ende und
  verlangt beim nächsten Mal wieder alle Bedeutungen. Mit einer Antwort
  einer anderen Karte gleicher Frage ist die Karte sofort erledigt.
- Nach 2 Sekunden (fast richtig: 4) die nächste Karte; das Feld ist dann
  leer. Prüfen oder Eingabetaste während des Lobs werden ignoriert.
- ✓ zählt eine Karte, wenn sie ganz geschafft ist (alle nötigen
  Bedeutungen) und in dieser Runde nie falsch war.

### Falsch

- Beim **ersten** Fehler in der Runde kommt die Karte ans Ende der Runde
  und auf „zum Üben“. Ist sie beim zweiten Mal wieder falsch, kommt sie
  nicht noch einmal: nach „Gemerkt“ oder „Weiter“ ist sie für diese Runde
  erledigt → Klärung K4.
- Orange, fett: „Noch nicht ganz – so schreibt man es:“
  - Karte mit einer Antwort: „Richtig wäre: „<Antwort>““ grün und fett
    (die ganze gespeicherte Antwort), darunter der Vergleich (wenn etwas
    eingegeben war);
  - mehrere (noch geforderte) Antworten und etwas eingegeben: der
    Vergleich mit der nächstliegenden Antwort und darunter der blaue,
    unterstrichene Link „Alle Antworten zeigen“;
  - nach Antippen des Links oder ohne Eingabe: grün und fett „Richtig
    wäre:“ und darunter alle noch geforderten Antworten als Chips in einem
    niedrigen, scrollbaren Bereich (etwa zwei Zeilen); Antippen eines Chips
    liest ihn vor.
- **Vergleich:** „Du hast geschrieben:“ (Eingabe ohne Satzzeichen) über
  „So schreibt man es:“. Unten steht nur die Schreibweise, die der Eingabe
  am nächsten ist, ohne Satzzeichen – bei „unheimlich, gruselig“ z. B. nur
  „gruselig“, bei einer Klammer der Teil mit oder ohne Klammer. Buchstabe
  für Buchstabe untereinander; abweichende Stellen gelb hinterlegt und
  fett, in der unteren Zeile zusätzlich dunkelgrün. Ein fehlender
  Buchstabe erscheint oben als „_“, ein zu viel getippter oben markiert mit
  markierter Lücke darunter. Unterschiede nur in Groß-/Kleinschreibung
  werden nicht markiert. Schrift etwa 22, weiter Buchstabenabstand.
  Darunter Lautsprecher „Vorlesen“ und **„Buchstabieren“** (beide in der
  Sprache der Rückseite; Buchstabieren eigene Logik).
- Medien der Rückseite, solange die Antwort aufgedeckt ist.
- Vorlesen: Ist automatisches Vorlesen für die Rückseite an, wird die
  Schreibweise vorgelesen, die der Eingabe am nächsten ist, sonst die erste
  Antwort.
- Eingabefeld leer und gesperrt, Beschriftung „Erst anschauen, dann
  „Gemerkt““.
- Knopf **„Gemerkt – jetzt aus dem Kopf“** (Symbol durchgestrichenes Auge)
  → Antwort, Vergleich und Medien der Rückseite verschwinden, Text „Das
  Wort ist zugedeckt. Schreib es aus dem Kopf.“, Feld frei mit Beschriftung
  „Jetzt aus dem Kopf schreiben“, Cursor im Feld. Nichts wird vorgelesen.
  - Aus dem Kopf zählen nur die Antworten dieser Karte (nicht die anderer
    Karten gleicher Frage); kleine Schreibfehler wie sonst nach Lernhilfe.
    Kein Eintrag im Lernstand.
  - Richtig aus dem Kopf: grün „Gut gemerkt! ✍️“ und in der nächsten Zeile
    „Das Wort kommt am Ende der Runde nochmal.“, nach 2 Sekunden weiter.
    Zählt **nicht** als gewusst. Der zweite Satz erscheint heute auch dann,
    wenn die Karte nicht mehr kommt → Klärung K4.
  - Während „Gut gemerkt!“ sind Prüfen und Eingabetaste ohne Wirkung;
    „Weiter“ ist heute noch antippbar und überspringt dann zusätzlich die
    nächste Karte → Klärung K17 (Vorschlag: sperren).
  - Wieder falsch (auch leer): Antwort und Vergleich mit der neuen Eingabe
    wieder aufdecken, Feld leer und gesperrt, Beschriftung „Schau es dir
    nochmal an, dann „Gemerkt““.
- „Weiter“ überspringt ohne Lob und ohne Eintrag im Lernstand; nach dem
  ersten Fehler kommt die Karte ohnehin am Ende wieder.

## Ende

- Offene Meldungen schließen, dann ersetzt die Ergebnis-Seite die Übung
  (geprüfte Runde). Richtig = Karten der Runde, die nie falsch waren; zum
  Üben = die anderen, in der Reihenfolge ihres ersten Fehlers. Bei Runden
  zählt der übergebene Kartenstapel (Liste bzw. Teil) als „ganze Liste“ für
  den Stempel → Klärung K1.
- „Die Übungskarten nochmal“ = neue Schreib-Übung nur mit den falschen
  Karten, alle gemischt, ohne Kapitel, ohne Lernstand, ohne Fortsetzen.
- Zurück-Taste während der Übung: verlässt sie ohne Rückfrage; der Stand
  bleibt zum Fortsetzen.

## Randfälle

- Die Übungskarten-Runde verändert die Liste, aus der sie stammt, nicht.
- Meldung „Weiter bei …“ verschwindet, sobald das Kind antwortet.
- Vorlesen-An/Aus in der Kopfleiste zeigt eine eigene Meldung und ersetzt
  dabei eine noch sichtbare „Weiter bei …“-Meldung.
- Sehr lange Antworten kommen hier nicht an (die Listen-Seite bietet
  Schreiben dann nicht an).
