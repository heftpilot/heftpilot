# Ergebnis einer Runde

Ersetzt `lib/widgets/result_page.dart`.

## Wann

Nach jeder Übungsart (Karteikarten, Schreiben, Auswahl, Lücke) ersetzt
diese Seite die Übung. Sie kennt die richtigen Karten und die Karten zum
Üben, das Kapitel und die Liste, bei Runden den Kartenstapel, aus dem
die Runde gewählt wurde (gilt als „ganze Liste“), ob die App die Antworten
geprüft hat (Schreiben, Auswahl, Lücke: ja; Karteikarten: nein) und wie
„Die Übungskarten nochmal“ startet (dieselbe Übungsart, nur diese Karten).

Richtig sind die Karten der Runde, die nie auf „zum Üben“ kamen; eine
Karte, die erst falsch und später richtig war, zählt als „zum Üben“.

## Stempel vergeben (nur bei geprüften Runden)

- **Runde (mit „ganzer Liste“):** Stempel unter dem **Listentitel**, wenn
  mindestens 90 % der Karten dieses Stapels im Wortkasten „sicher“ sind
  und es mindestens 3 Karten sind.
- **Sonst:** Stempel für das Kapitel, wenn in dieser Runde mindestens 90 %
  richtig waren und es mindestens 3 Karten waren.
- Heute starten alle Übungen mit Runden, auch die aus einer Teil-Kachel.
  Bei einem Teil ist der „ganze Stapel“ nur der Teil: 90 % sichere Karten
  im Teil vergeben den Stempel der ganzen Liste unter dem Listentitel; die
  zweite Regel greift nie → Klärung K1 (Vorschlag: Teil bekommt einen
  eigenen Stempel bzw. zählt nur für den Teil; Michael entscheidet).
- Ohne Kapitel bzw. Liste (Übungskarten-Runde) nie. Je Name höchstens ein
  Stempel. Entscheidung, Ziel-Stadt und Speichern macht der Reisepass
  (eigene Logik).
- Neuer Stempel → Konfetti (einmal, 3 Sekunden, oben in der Mitte, etwa 30
  Teilchen in alle Richtungen, in den App-Farben Blau, Orange, Grün, Gelb)
  und die Landungskarte (s. u.). Dazu die Belohnungen, die durch diesen
  Stempel neu erreicht und von den Eltern noch nicht eingelöst sind.

## Bildschirm (scrollbar)

Reihenfolge: Die Knöpfe (11 und 12) stehen **vor** den Kartenlisten
(9 und 10), direkt unter den Hinweisen (Punkt 8), damit niemand bis zu
ihnen scrollen muss. Die Listen der richtigen und der Übungskarten
folgen darunter.

Kopfleiste „Ergebnis“.

1. Landungsbild (eigene Deko).
2. Prozent richtig groß und fett („<p> %“, gerundet; 0 bei leerer Runde) –
   auch nach Karteikarten.
3. **Neuer Stempel:** Karte „✈️ Gelandet in <Stadt>!“, klein „Kapitel
   geschafft: <Name>“ (der Name, für den der Stempel vergeben wurde, bei
   Runden also der Listentitel), der Stempel fällt groß ein (etwa doppelte
   Größe, durchsichtig) und federt auf normale Größe (wie aufgedrückt,
   ~0,7 s), „Stempel Nr. <n> in deinem Reisepass“ (n = Zahl aller Stempel).
   Je neu erreichter Belohnung ein farbig hinterlegter Kasten „🎁 Belohnung
   erreicht: <Text>“, in der nächsten Zeile „Zeig das deinen Eltern!“.
4. Schon gestempelt (nur wenn nicht gerade ein neuer Stempel kam): „✅ Für
   dieses Kapitel hast du schon einen Stempel.“ Geprüft wird bei Runden der
   Listentitel, sonst das Kapitel. Erscheint auch nach Karteikarten.
5. Nicht geprüft (Karteikarten): „Mit Karteikarten lernst du die Karten
   kennen. Stempel gibt es beim Prüfen (Schreiben, Antwort wählen, Wort
   einsetzen) – da prüft der Heftpilot mit.“
6. Geprüft und Runde: „<g> von <n> Karten gekonnt, davon <s> schon sicher.“
   und in der nächsten Zeile „Sicher ist eine Karte, wenn sie auch an einem
   späteren Tag noch richtig ist. Ab 90 % sicher gibt es den Stempel für die
   ganze Liste.“ (Zahlen über den Stapel; bei einem Teil also nur der Teil
   → Klärung K1.)
7. Geprüft, keine Runde, mit Kapitel, kein neuer Stempel, noch keiner da,
   mind. 3 Karten: „Ab 90 % gibt es einen Stempel aus <nächste Stadt>
   <Flagge>“.
8. Nächste noch nicht erreichte Belohnung (klein, auch nach Karteikarten):
   „Noch <k> Stempel bis: <Text>“ (k = dafür nötige Stempel minus
   vorhandene).
9. „<r> richtig 😊👏“ und die richtigen Karten (Übersichtskarten).
10. „<f> zum Üben 💪“ und diese Karten.
11. **Ein großer Knopf** für den Weg weiter: die erste der Möglichkeiten
    „Nächste Runde“, „Die Übungskarten nochmal“ (nur wenn es welche gibt),
    „Nächste Liste: …“, „Heute dran: …“. Die übrigen liegen hinter dem
    Aufklapper **„Mehr“**. Jeder ersetzt das Ergebnis durch die neue Runde.
    Nach Karteikarten (nicht geprüft) steht vorn **„Jetzt prüfen“**: eine
    Runde „Antwort wählen“, sonst „Wort einsetzen“, mit den Karten der
    Liste. Schon in den Karteikarten springt „Prüfen“ (Kopfleiste, kurz, damit der Titel passt)
    dorthin. Beides entfällt bei Vokabellisten und wenn keine Karte
    eine geprüfte Übung zulässt.
12. Kleiner Knopf **„Fertig“** (Haken) – zurück zur Seite, von der aus die
    Übung gestartet wurde (Liste oder Teil). Die Zurück-Taste wirkt genauso.

## Randfälle

- Seite wird geschlossen, bevor der Stempel gespeichert ist → nichts mehr
  anzeigen, kein Fehler. Konfetti beim Schließen beenden.
