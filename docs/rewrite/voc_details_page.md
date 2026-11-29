# Listen-Seite

Ersetzt `lib/widgets/voc_details_page.dart`.

## Wozu

Eine Liste (z. B. „Englisch → Deutsch“ oder „Geographie: Luftbilder und
Karten“) öffnen, sehen, wie weit man ist, und eine Übung wählen.

## Kopfleiste

- Titel „Heftpilot“, Zurück.
- Rechts **Liste löschen** (Mülleimer, Hinweis beim langen Drücken „Liste
  löschen“): Rückfrage „Liste löschen?“ mit
  „„<Titel>“ wird mit allen Wörtern gelöscht.“ und den Knöpfen „Löschen“ /
  „Abbrechen“. Nach dem Löschen zurück auf Start mit Navigationsleiste,
  „Start“ markiert, Verlauf weg (Zurück führt nicht in die gelöschte Liste).
  Lernstand, Stempel und eine unterbrochene Schreibrunde bleiben (hängen am
  Titel); lädt man die Liste mit gleichem Titel wieder, ist alles wieder da.
  Eine Liste vom Server kann man auf der Inhalte-Seite wieder laden.
  Heute braucht das Löschen **keine Eltern-PIN** – auch das Kind kann löschen.
  → Klärung K2 (Vorschlag: Löschen nur nach Eltern-PIN, wenn eine PIN
  gesetzt ist).
- **Liste bearbeiten** (Stift) **entfällt** mit dem Editor.
- Kein „Liste teilen“ (Absicht: Listen kommen vom Server; eine JSON-Datei
  sagt einem Kind nichts).

## Inhalt von oben nach unten

Ränder links und rechts etwa 10 Punkte, die ganze Seite scrollt.

1. Titel der Liste groß (etwa 25 Punkte, nicht fett) und mittig, darunter
   linksbündig in normaler Schrift die Beschreibung (ohne Beschreibung leer).
2. Nur wenn die Liste Karten hat:
   - fett „<s> von <n> Karten sicher“, darunter ein dicker (etwa 8 Punkte),
     abgerundeter Fortschrittsbalken (s/n). Sicher ist eine Karte ab dem
     dritten Fach des Wortkastens (eigene Logik).
   - **Weg zum Stempel** in Worten, für das Kind:
     - schon geschafft (die Liste hat einen Stempel unter ihrem Titel):
       „✅ Stempel für diese Liste geschafft!“
     - sonst: „Zum Stempel aus <Stadt> <Flagge>: noch <k> Karte sicher
       machen.“ bzw. „… noch <k> Karten sicher machen.“ – „Karte“ nur bei
       genau 1, sonst „Karten“ (auch bei 0). Stadt und Flagge sind das
       nächste Ziel der Reise (eigene Reise-Logik).
       k = 90 % der Kartenzahl, aufgerundet, minus die sicheren Karten,
       nie unter 0.
       Wenn Karten im Fach „einmal gekonnt“ (zweites Fach) liegen,
       zusätzlich „<m> davon kannst du schon – an einem anderen Tag nochmal
       richtig, dann sind sie sicher.“ – m ist die Zahl dieser Karten, nicht
       durch k begrenzt.
       Immer am Ende „Sicher werden Karten beim Abfragen.“
     - Einen Stempel gibt es erst ab 3 Karten. Eine Liste mit 1 oder 2
       Karten bekommt nie einen Stempel und zeigt, sobald alle sicher sind,
       dauerhaft „… noch 0 Karten sicher machen. …“ → Klärung K11
       (Vorschlag: bei so kleinen Listen eigener Text oder Stempel ab 1
       Karte).
   - bei mehr als 20 Karten klein: „Geübt wird in Runden mit 20 Karten:
     zuerst die fälligen, dann neue. Ab 90 % sicher gibt es den Stempel für
     die ganze Liste.“
3. Gruppe **„Lernen“** (fette Überschrift, etwa 18 Punkte): großer Knopf
   über die ganze Breite **Karteikarten**.
4. Gruppe **„Abfragen“**: „Abfragen“ fett und groß wie „Lernen“, dahinter in
   normaler Schrift „ · zählt für den Stempel“. In dieser Reihenfolge,
   jeweils großer Knopf über die ganze Breite:
   - **Auswahl (<n> Karten)** – nur bei Sachfach-Listen (nicht Vokabeln)
     und wenn mindestens eine Karte eine sinnvolle Auswahl hergibt;
     n = Zahl dieser Karten;
   - **Lücke (<n> Karten)** – ebenso, wenn Karten Lückenwörter haben;
   - **Schreiben** – nur wenn keine einzelne Antwort lang ist (mehr als 60
     Zeichen oder mit Zeilenumbruch); lange Antworten kann man nicht
     Buchstabe für Buchstabe tippen.
   Eine Liste ist Vokabelliste, wenn ihr Titel einen Pfeil „→“ enthält; dann
   gibt es nie Auswahl oder Lücke. Ob eine Karte Auswahl oder Lücke hergibt,
   entscheidet die eigene Prüfungslogik; als „die Antwort“ einer Karte
   gelten dabei alle ihre Antworten zusammen, durch Komma getrennt. Für die
   Auswahl werden falsche Möglichkeiten aus den Antworten der übrigen Karten
   der Liste genommen.
   Die Überschrift „Abfragen“ steht heute auch dann da, wenn darunter kein
   Knopf kommt (Vokabelliste mit langen Antworten; Sachliste ohne Auswahl
   und Lücke mit langen Antworten). → Klärung K13 (Vorschlag: Gruppe dann
   ganz weglassen).
5. Direkt darunter, ohne eigene Überschrift, je Arbeitsblatt der Liste ein
   umrandeter Knopf über die ganze Breite „📄 Arbeitsblatt: <Titel>“ (ohne
   Titel: „📄 Arbeitsblatt ansehen“) → PDF-Ansicht (eigene Arbeit), ganzer
   Bildschirm ohne Navigationsleiste.
6. Wenn es Teile gibt: Abstand, Überschrift „Teile (z. B. Heftseiten):“
   (mittelgroß, etwa 20 Punkte, nicht fett) und je Teil eine Teil-Karte
   (siehe `subset_card.md`), in der gespeicherten Reihenfolge der Teile.
7. Alle Karten als Übersicht in der gespeicherten Reihenfolge
   (`word_card.md`). Auf dem Handy stehen sie **eingeklappt** hinter
   „Alle Karten ansehen (n)“ (sie haben dort keine Funktion und machen die
   Seite nur lang); bei einer Liste ohne Karten fehlt die Zeile. Auf dem
   Tablet im Querformat bleiben sie mit der Überschrift „Alle Karten:“ in
   der rechten Spalte.

## Übungen von dieser Seite

- Alle Übungen öffnen ganzflächig ohne Navigationsleiste, in Runden
  (höchstens 20 Karten, ausgewählt vom Wortkasten). Der Lernstand jeder
  Karte wird unter dem Listentitel geführt; ein geschaffter Stempel heißt
  wie die Liste.
- **Karteikarten** und **Schreiben** üben alle Karten der Liste.
- **Auswahl** und **Lücke** üben nur die Karten, die dafür taugen (die Zahl
  im Knopf).
- Für den Stempel zählt bei allen Abfragen, ob 90 % **aller** Karten der
  Liste sicher sind. Karteikarten bringen nie einen Stempel.
- Nach der Rückkehr aus einer Übung, die von **dieser Seite** aus geöffnet
  wurde, werden Zahlen, Balken und Stempeltext neu berechnet.
- Nach der Rückkehr aus einer Übung eines **Teils** wird heute nichts neu
  berechnet; Zahlen, Balken und Stempeltext bleiben auf dem alten Stand, bis
  man die Seite neu öffnet. → Klärung K6 (Vorschlag: auch nach Übungen
  eines Teils neu berechnen).

## Beim Öffnen

- Die Vorlese-Sprachen werden aus dem Titel bestimmt („Englisch → Deutsch“:
  vorne Englisch, hinten Deutsch) – eigene Vorlese-Logik. Sie gelten auch
  für die Übungen der Teile.
- Karten, Antworten und Teile werden geladen; dabei wird ermittelt: lange
  Antworten ja/nein, Zahl der Karten für Auswahl und Lücke.
- Solange noch geladen wird, sind heute schon „Karteikarten“ und
  „Schreiben“ sichtbar und antippbar – mit einer leeren Kartenmenge.
  „Auswahl“ und „Lücke“ erscheinen erst nach dem Laden; bei langen
  Antworten verschwindet „Schreiben“ dann wieder. → Klärung K19
  (Vorschlag: Übungsknöpfe erst nach dem Laden zeigen).

## Teile

- Ein Teil reicht von Karte a bis Karte b **einschließlich**, gezählt nach
  Position in der gespeicherten Reihenfolge der Karten (erste Karte =
  Position 0).
- Teil ohne Anfangsangabe → ab der ersten Karte.
- Teil ohne Endangabe → bis zur letzten Karte.
- Ein Teil zeigt über die letzte Karte hinaus → auf die vorhandenen Karten
  kürzen; bleibt keine Karte übrig → Teil nicht anzeigen.
- Nummer eines Teils („Teil <n>“, für die gemerkte Schreibrunde, siehe
  `subset_card.md`): n ab 1 in der Reihenfolge der Teile. Ausgeblendete
  leere Teile werden heute mitgezählt (nach Teil 1 kann Teil 3 kommen).
  → Klärung K12 (Vorschlag: nur angezeigte Teile zählen – Achtung, dann
  passt eine gemerkte Schreibrunde nicht mehr zum Teil).

## Randfälle

- Liste ohne Karten → keine Zahlen, kein Balken, kein Stempeltext; die
  Knöpfe „Karteikarten“ und „Schreiben“ und die Überschrift „Alle Karten:“
  sind da.
