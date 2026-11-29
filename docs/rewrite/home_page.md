# Startseite

Ersetzt `lib/widgets/home_page.dart`.

## Aufbau von oben nach unten

Die Seite hat keine Titelleiste; alles scrollt gemeinsam.

1. **Blauer Himmel-Kopfbereich aus der eigenen Deko** (Verlauf von oben
   dunkler nach unten heller, Wolken, Flieger mit gestrichelter Spur, unten
   abgerundete Ecken). Er beginnt ganz oben am Rand; der Text hält Abstand
   zur Statusleiste des Geräts.
   - Gruß „Hallo Pilot! 👋“ groß (etwa 26 Punkte) und fett in Weiß.
   - Zeile in Weiß: „<n> Stempel im Pass · nächstes Ziel: <Stadt> <Flagge>“.
     n zählt alle Stempel im Reisepass, auch die aus dem Kopfrechnen. Das
     nächste Ziel ergibt sich aus der Zahl der Stempel; ist die Zielliste
     durch, beginnt sie von vorn (eigene Reise-Logik).
   - Großer Knopf **„Los geht's“** mit Abflug-Symbol, weiße Schrift fett und
     etwas größer auf Orange (#F97316) – öffnet die erste Liste (in der
     Reihenfolge der Kacheln), die noch keinen Stempel hat; haben alle
     einen, die erste Liste. Ohne Listen kein Knopf.
2. **Hinweis „Neue Inhalte“** (nur wenn es welche gibt): Karte mit 📦
   links, Titel fett „Neue Inhalte“, darunter die Namen der neuen/geänderten
   Pakete durch Komma getrennt, rechts Knopf „Jetzt laden“. Während des
   Ladens statt des Knopfs ein kleiner Ladekreis.
   - Erfolg: Meldung unten „<n> Listen geladen“ (n = Zahl der geladenen
     Listen aus allen Paketen), Hinweis verschwindet, Kacheln und Kopf laden
     neu. Heute auch bei einer Liste „1 Listen geladen“. → Klärung K14
     (Vorschlag: „1 Liste geladen“).
   - Fehler (offline, falsches Passwort …): kurze Meldung unten mit dem Text
     des Inhalte-Moduls; der Hinweis bleibt stehen, der Knopf „Jetzt laden“
     kommt zurück. Bricht das Laden nach einigen Paketen ab, sind diese
     schon geladen; die Kacheln zeigen sie erst beim nächsten Neuladen der
     Seite.
   - Geprüft wird beim Öffnen der Startseite, höchstens einmal am Tag;
     gefundene, noch nicht geladene Pakete werden gemerkt, der Hinweis
     bleibt dann bis zum Laden (das Inhalte-Modul ist eigene Arbeit und
     entscheidet das).
3. **Kacheln** im Raster, zwei Spalten, Breite zu Höhe etwa 1,1 zu 1,
   Abstände und Rand etwa 14 Punkte:
   - Immer zuerst die Kachel **Kopfrechnen** („Einmaleins, Plus und Minus,
     Textaufgaben“), die die Rechen-Seite öffnet (ganzer Bildschirm ohne
     Navigationsleiste, eigene Titelleiste „Kopfrechnen“). Sie hat nie
     Stempel-Abzeichen oder Balken.
   - Dann je Liste eine Kachel (siehe `voc_card.md`) mit Titel,
     Beschreibung, Stempel-Abzeichen oder Fortschrittsbalken zum Stempel.
   - Reihenfolge der Listen: wie gespeichert, ohne Sortierung – also in der
     Reihenfolge, in der sie zuletzt geladen wurden. Wird ein Paket neu
     geladen, werden seine Listen ersetzt und rutschen ans **Ende**; damit
     kann auch „Los geht's“ auf eine andere Liste springen. → Klärung K7
     (Vorschlag: feste Reihenfolge, z. B. nach Paket und Reihenfolge im
     Paket).

## Leerer Zustand

Ohne Listen: Kopf, ggf. der Hinweis „Neue Inhalte“, darunter die
Kopfrechnen-Kachel allein über die ganze Breite (Rand etwa 14 Punkte, etwa
150 Punkte hoch), darunter mittig im restlichen Platz der Text „Noch keine
Listen – importiere sie in den Einstellungen.“

## Daten

- Alle Listen mit Titel und Beschreibung.
- Je Liste der Weg zum Stempel aus dem Wortkasten (eigene Logik): sichere
  Karten geteilt durch 90 % der Kartenzahl (aufgerundet), höchstens 1
  (voller Balken). Liste ohne Karten → 0, also ein leerer Balken.
- Ob die Liste schon einen Stempel hat (Reisepass, über den Listentitel).

## Zusammenspiel

- „Los geht's“ startet sofort eine Runde der ersten Zeile von „Heute dran“
  (Anlass, dann fällig, schwierig, neu; bei einer neuen Liste eine Runde
  statt der Listen-Seite). Gibt es keine Zeile: die erste Liste mit offenem
  Stempel. Nur eine Liste ohne Karten öffnet ihre Listen-Seite.
- Tipp auf eine Listen-Kachel → Listen-Seite ohne
  Navigationsleiste. Nach der Rückkehr werden Kacheln und Balken neu
  geladen (Stempel können sich beim Üben geändert haben). Ebenso nach
  Kopfrechnen.
- Die Fortschrittsbalken dürfen kurz nach den Kacheln erscheinen, damit die
  Seite schnell da ist.
- Wechselt man über die Navigationsleiste zurück auf Start, wird die Seite
  frisch aufgebaut (siehe `pages_layout.md`).

## Randfälle

- Seite wird verlassen, während noch geladen wird → nichts mehr anzeigen,
  keine Fehler.
- Kein Inhalte-Server eingerichtet → kein Hinweis, keine Fehlermeldung.
- Gerät bei der täglichen Prüfung offline → ebenfalls kein Hinweis, keine
  Meldung (entscheidet das Inhalte-Modul).
