# Kachel einer Liste (Startseite)

Ersetzt `lib/widgets/voc_card.dart`.

## Was sie zeigt

Eine Kachel zeigt Titel und, falls vorhanden, Beschreibung einer Liste,
dazu entweder das Stempel-Abzeichen (Liste geschafft) oder den Weg zum
Stempel als Balken. Tippen öffnet die Liste. Die Kopfrechnen-Kachel sieht
genauso aus, nur ohne Stempel und Balken.

## Aussehen

- Karte mit abgerundeten Ecken, ohne eigenen Außenrand (die Abstände macht
  das Raster), ganze Fläche antippbar (Welleneffekt).
- Oben ein schmaler Farbstreifen (etwa 6 Punkte) in der **Fachfarbe**,
  ermittelt aus dem Listentitel, Groß-/Kleinschreibung egal, in dieser
  Reihenfolge geprüft:
  - Titel beginnt mit „Englisch“ oder enthält „→ Englisch“ (mit
    Leerzeichen): Blau #2563EB – also ist auch „Deutsch → Englisch“ blau;
  - beginnt mit „Deutsch“: Orange #F97316;
  - beginnt mit „Geographie“: Grün #16A34A;
  - beginnt mit „Mathe“ oder „Kopfrechnen“: Lila #9333EA;
  - sonst: Hellblau #0EA5E9.
- Innenabstand etwa 12 Punkte seitlich, 10 oben/unten.
- Erste Zeile: links ein großes **Fachsymbol** (Emoji, etwa 26 Punkte,
  kommt aus der eigenen Deko und folgt eigenen Regeln – z. B. „Französisch“
  ergibt 🇫🇷 auf hellblauem Streifen; nicht an die Farbe angleichen), rechts
  – falls geschafft – ein Abzeichen „✓ Stempel“: Schrift klein (etwa 11
  Punkte), fett, in der Fachfarbe, Rahmen 2 Punkte in der Fachfarbe, stark
  abgerundet (Hinweis beim langen Drücken: „Stempel bekommen“).
- Darunter mit kleinem Abstand der Titel fett, höchstens zwei Zeilen, sonst
  mit „…“ gekürzt.
- Ganz unten im Innenbereich die Beschreibung klein, höchstens zwei Zeilen,
  sonst „…“; ohne Beschreibung leer.
- Unter dem Innenbereich, am unteren Kartenrand – nur ohne Stempel und
  sobald der Wert berechnet ist – ein Fortschrittsbalken (etwa 6 Punkte) in
  der Fachfarbe auf der Fachfarbe mit etwa 15 % Deckkraft (Hinweis beim
  langen Drücken „Weg zum Stempel“). Auch der Wert 0 zeigt einen (leeren)
  Balken.
