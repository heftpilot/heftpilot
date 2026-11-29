# Teil einer Liste (z. B. eine Heftseite)

Ersetzt `lib/widgets/subset_card.dart`.

## Wozu

Eine lange Liste (z. B. alle Englisch-Vokabeln) ist in **Teile** gegliedert,
meist je Heftseite oder Arbeitsblatt. Auf der Listen-Seite steht je Teil
eine Zeile, mit der man nur diesen Teil üben kann. Welche Karten zu einem
Teil gehören, steht in `voc_details_page.md`, Abschnitt „Teile“.

## Aussehen

- Karte mit etwa 8 Punkten Innenabstand. Links untereinander, mittig
  zueinander: Frage der ersten Karte des Teils (groß, etwa 20 Punkte), „bis“
  (kursiv, normal groß), Frage der letzten Karte des Teils (groß). Lange
  Wörter werden nicht gekürzt.
- Rechts untereinander kleine Symbolknöpfe:
  1. **Karteikarten** (immer, zuerst – wie auf der Listen-Seite; Hinweis
     beim langen Drücken „Karteikarten“)
  2. **Schreiben** (nur wenn die Liste keine langen Antworten hat; Hinweis
     „Schreiben“)
- Auswahl und Lücke gibt es für Teile nicht, nur auf der ganzen Liste.

## Verhalten

- Beide öffnen die Übung ganzflächig ohne Navigationsleiste, mit den Karten
  des Teils.
- Lange Teile werden wie Listen in Runden von höchstens 20 Karten geübt
  (ausgewählt vom Wortkasten).
- Der Lernstand je Karte zählt für die ganze Liste (Listentitel), damit eine
  Karte überall denselben Stand hat.
- Eine unterbrochene Schreibrunde wird für jeden Teil getrennt gemerkt,
  unter dem Namen „<Listentitel> · Teil <n>“ (Nummer siehe
  `voc_details_page.md`, Abschnitt „Teile“), und beim nächsten Öffnen
  dieses Teils fortgesetzt.
- **Stempel heute:** Nach einer Schreibrunde in einem Teil prüft die
  Ergebnis-Seite, ob 90 % der Karten **dieses Teils** sicher sind (und der
  Teil mindestens 3 Karten hat). Wenn ja, bekommt das Kind den Stempel der
  **ganzen Liste** (Name = Listentitel), obwohl der Rest der Liste nicht
  geübt ist. Die Ergebnis-Seite zeigt dabei „<x> von <Kartenzahl des Teils>
  Karten gekonnt …“. Einen eigenen Stempel „<Listentitel> · Teil <n>“ gibt
  es nie; der Name dient nur der gemerkten Schreibrunde. Karteikarten
  bringen auch hier keinen Stempel. → Klärung K1 (Vorschlag: Üben im Teil
  zählt nur für den Lernstand; der Stempel der Liste richtet sich immer nach
  90 % aller Karten der Liste, und die Ergebnis-Seite zeigt die Zahlen der
  ganzen Liste).
- Nach der Rückkehr frischt die Listen-Seite heute nicht auf → Klärung K6
  (siehe `voc_details_page.md`).

## Randfälle

- Ein Teil ohne Karten erscheint nicht auf der Listen-Seite.
