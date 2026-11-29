# Eine Karteikarte

Ersetzt `lib/widgets/flashcard.dart`.

Aussehen und Bedienung einer einzelnen Karte im Stapel der
Karteikarten-Übung (siehe dort für Bewertung, Hinweise und Vorlesen beim
Umdrehen).

## Aussehen

- Große Karte auf **Heftpapier** (Linien, eigene Deko; dunkle Variante im
  dunklen Modus), stark abgehoben, runde Ecken.
- Größe passt sich dem Bildschirm an: etwa die halbe Bildschirmhöhe (mind.
  300, höchstens 520 Punkte), Breite Bildschirm minus 40 (260–420).
  Inhalt mittig; ist er zu lang, scrollt er innerhalb der Karte. Oben bleibt
  Platz für den Lautsprecher, rechts etwas mehr Rand als links (Heftrand).
- Oben rechts ein Lautsprecher-Knopf „Vorlesen“ für die gerade sichtbare
  Seite.
- **Vorderseite:** Medien der Vorderseite (Bild/Ton/Video, falls vorhanden;
  Bilder etwa 170 hoch) über der Frage.
- **Rückseite:** Medien der Rückseite, darunter die Antwort (mehrere
  Antworten mit Komma), darunter ggf. etwas kleiner „Auch möglich: …“
  (Antworten anderer Karten mit derselben Frage, z. B. „sie“ → she / they,
  mit „ · “ getrennt; Doppelte werden nicht entfernt).
- **Kartentext passt sich der Länge an:** kurz (bis 40 Zeichen, ein
  Zeilenumbruch zählt wie 30 Zeichen) → groß (26), fett, mittig; mittel
  (bis 140) → 20, linksbündig; lang → 16, linksbündig. Etwas größerer
  Zeilenabstand.

## Bedienung

- **Antippen** dreht die Karte um (waagerechte Drehung) – und wieder
  zurück. Jede Karte liegt zuerst mit der Frage oben.
- Die ganze Karte lässt sich waagerecht ziehen; losgelassen nach etwa 40 %
  der Breite zählt die Bewertung, sonst federt sie zurück.
- **Nach links** = „Muss ich noch üben“ – immer erlaubt.
- **Nach rechts** = „Weiß ich“ – nur erlaubt, wenn die Karte schon einmal
  zur Antwort gedreht wurde. Sonst federt sie zurück.

## Vorlesen (Lautsprecher-Knopf)

- Vorderseite: Frage in der Sprache der Vorderseite.
- Rückseite: alle Antworten (ohne „Auch möglich“) in der Sprache der
  Rückseite.

## Randfälle

- Antworten noch nicht geladen → Ladekreis; Fehler → „Fehler: …“.
- Karte ohne Medien → nur Text. Fehlende Mediendatei → Platzhalter der
  eigenen Medienanzeige.
