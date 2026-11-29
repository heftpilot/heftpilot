# Karteikarten-Übung

Ersetzt `lib/widgets/flashcards_page.dart`.

## Wozu

**Lernen**, nicht abfragen: Das Kind sieht die Frage, dreht um, sagt
selbst, ob es die Antwort wusste. Weil das Kind sich selbst bewertet, gibt
es dafür **keinen Stempel**, und „Weiß ich“ bringt eine Karte höchstens bis
„gekonnt“ (Fach 2), nie bis „sicher“.

## Start

Die Übung wird für eine ganze Liste oder einen Teil gestartet (von der
Listen-Seite bzw. einer Teil-Kachel) und kennt die Karten, den Namen des
Kapitels, die Liste für den Lernstand und ob in Runden geübt wird. Die
Runde „Die Übungskarten nochmal“ hat kein Kapitel und keinen Lernstand.

## Ablauf

1. **Runde bilden:** mit Runden und bekannter Liste wählt der Wortkasten
   bis zu 20 Karten (eigene Logik: fällige zuerst, dann neue). Sonst alle
   Karten gemischt.
2. Für jede Karte „auch möglich“ ermitteln: Antworten anderer Karten mit
   gleicher Frage, gesucht unter den Karten, mit denen die Übung gestartet
   wurde (Teil bzw. Liste), mit „ · “ verbunden. „Gleiche Frage“ heißt bei
   Vokabelkarten (mit Richtung): eine Bedeutung der Frage kommt in beiden
   vor, Bedeutungen sind die an Kommas, Semikolon und Schrägstrich
   getrennten Teile ohne Klammerzusätze („ihnen, sie“). Bei allen anderen
   Karten: nur die wörtlich gleiche Frage (Groß-/Kleinschreibung, Leerzeichen
   und Satzzeichen zählen nicht) – ein Komma ist dort kein Trenner. Dieselbe
   Regel gilt beim Schreiben.
3. Heute sind Zähler und Knöpfe schon zu sehen, während die Karten noch
   vorbereitet werden; „Noch üben“ bewertet dann Karten, die man noch nicht
   sieht. → Klärung K19 (Vorschlag: bis alles vorbereitet ist Ladeanzeige,
   keine Knöpfe).
4. Stapel zeigen; die erste Karte der Runde liegt oben. Die Frage der
   obersten Karte wird vorgelesen, wenn automatisches Vorlesen für die
   Vorderseite an ist. Die Sprachausgabe wird beim Öffnen „aufgewärmt“
   (eigene Logik), damit das erste Wort nicht knackt.

## Bildschirm

- Kopfleiste „Karteikarten“, rechts der Vorlesen-An/Aus-Knopf (eigene
  Deko).
- **Flugbalken** (eigene Deko): Anteil bewerteter Karten an der Runde und
  Text „Karte <i> von <n>   ✓ <richtig>   ✗ <falsch>“; <i> = bewertete + 1,
  mindestens 1, höchstens <n>; ✓ = bewertete Karten minus „zum Üben“;
  ✗ = Zahl „zum Üben“.
- Eine Zeile (feste Höhe, Schrift 18) für den Hinweis beim Ziehen der
  obersten Karte; er erscheint, sobald die Karte in eine Richtung gezogen
  wird:
  - rechts: „Weiß ich! 😊👏“ – bzw. „Erst umdrehen 🔄“, wenn die Karte
    noch nicht zur Antwort gedreht war;
  - links: „Muss ich noch üben 💪“.
  Nach einer Bewertung verschwindet der Hinweis. Federt die Karte zurück
  (abgebrochen oder „Erst umdrehen 🔄“), bleibt er heute bis zur nächsten
  Bewegung stehen. → Klärung K23 (Vorschlag: beim Zurückfedern ausblenden).
- Der Stapel.
- Darunter klein: „Erst umdrehen, dann sagen, ob du es wusstest“ bzw. wenn
  die oberste Karte schon zur Antwort gedreht war „Karte antippen zum
  Umdrehen“.
- Unten zwei große Knöpfe nebeneinander (etwa 56 hoch, Schrift 17):
  **„Noch üben“** (orange, Symbol Wiederholen) und **„Weiß ich“** (grün,
  Haken). „Weiß ich“ ist ausgegraut, bis die oberste Karte einmal zur
  Antwort gedreht wurde; danach bleibt es erlaubt, auch wenn die Karte
  wieder zur Frage gedreht wird. Knöpfe verschwinden nach der letzten Karte.

## Bewerten (Knopf oder Wischen, gleiches Ergebnis)

- Karte vom Stapel, nächste nach oben, Hinweis leeren.
- „Noch üben“: Karte kommt auf die Liste „zum Üben“ (jede Karte höchstens
  einmal).
- Lernstand (nur mit Liste): „Weiß ich“ hebt die Karte im Wortkasten
  höchstens bis „gekonnt“ und senkt nie eine schon höhere Karte. „Noch
  üben“ zählt wie eine falsche Antwort in den geprüften Übungen (mit
  Lernhilfe ein Fach tiefer, ohne Lernhilfe zurück auf Anfang) – auch bei
  Karten, die schon „sicher“ sind → Klärung K3 (Vorschlag: Karteikarten
  senken eine Karte höchstens bis „gekonnt“ oder gar nicht).
- Danach: nächste Karte vorlesen (wie beim Start) – oder nach der letzten
  das Ergebnis.

## Vorlesen beim Umdrehen

- Zur Antwort gedreht → Antwort(en) vorlesen (wenn automatisches Vorlesen
  für die Rückseite an ist); die Karte gilt ab jetzt als „umgedreht“.
- Zurück zur Frage → Frage vorlesen (wenn für die Vorderseite an).

## Ende

- Die Ergebnis-Seite ersetzt die Übung: richtig = Runde ohne „zum Üben“,
  zum Üben, Kapitel, Liste, bei Runden der übergebene Stapel als „ganze
  Liste“ (→ Klärung K1), **nicht geprüft** (kein Stempel).
- „Die Übungskarten nochmal“ = neue Karteikarten-Übung nur mit den
  Übungskarten, gemischt, ohne Kapitel und Lernstand.
- Kein Zwischenstand: Wer die Übung verlässt (auch mit der Zurück-Taste,
  ohne Rückfrage), beginnt beim nächsten Mal neu. Schon gegebene
  Bewertungen bleiben im Lernstand.

## Randfälle

- **Leere Kartenliste:** Die Seite bleibt leer stehen (Balken bei 0,
  „Karte 1 von 0“, keine Knöpfe, kein Ergebnis); Schreiben geht in diesem
  Fall sofort zum Ergebnis → Klärung K10 (Vorschlag: einheitlich sofort
  zum Ergebnis).
