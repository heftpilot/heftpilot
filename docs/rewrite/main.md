# App-Start und Erscheinungsbild

Ersetzt `lib/main.dart`.

## Was beim Start passiert

1. Die App lädt vor dem ersten Bild die gespeicherten Einstellungen und
   Lernstände, damit der erste Bildschirm schon richtig aussieht, in dieser
   Reihenfolge:
   1. Lernhilfe an/aus (Vorgabe: **an**) – zuerst, weil Vorlese-Vorgaben
      und Schrift davon abhängen;
   2. YouTube erlaubt (Vorgabe: aus);
   3. Vorlese-Einstellungen (Tempo, automatisches Vorlesen, Stimmen);
   4. Reisepass (Stempel, Belohnungen, Eltern-PIN);
   5. Wortkasten (Lernstand je Karte).

   Diese Teile sind eigene Arbeit und bleiben; neu ist nur, wer sie beim
   Start anstößt.
2. Die Design-Wahl wird heute erst **nach** dem ersten Bild geladen: Wer
   „Dunkel“ gewählt hat und das Handy hell eingestellt hat, sieht kurz die
   helle Fassung. → Klärung K15 (Vorschlag: vor dem ersten Bild laden).
3. Die lokale Datenbank wird so eingerichtet, dass sie auf Handy, Tablet,
   in den Tests auf dem Rechner und im Browser (nur im Arbeitsspeicher,
   siehe „Vorschau im Browser“) läuft. Geöffnet (und ggf. nachgerüstet)
   wird sie beim ersten Zugriff, praktisch sofort durch die Startseite.
4. Erster Bildschirm ist die Startseite innerhalb des Rahmens mit der
   Navigationsleiste unten (siehe `pages_layout.md`).
5. Vor der App zeigt das System das Startbild (himmelblau mit App-Symbol).
   Es ist Teil der Projektkonfiguration, besteht schon und wird nicht neu
   gebaut.

## Sprache

- Die ganze App ist deutsch, auch die Texte, die Flutter selbst mitbringt
  (Zurück, Kopieren/Einfügen, Datumsauswahl). Keine andere Sprache wählbar.
- Kein Debug-Banner.
- App-Name im System: „Heftpilot“.

## Design (hell, dunkel, wie das System)

- Drei Modi: hell, dunkel, wie das Handy eingestellt ist (Vorgabe). Die Wahl
  trifft man in den Einstellungen; sie wird gespeichert und gilt sofort,
  ohne Neustart. Die bisher gespeicherte Wahl muss nach dem Update weiter
  gelten (Speicherort siehe `database.md`, Schnittstellen).
- Farben aus dem App-Symbol:

  | Element | Hell | Dunkel |
  |---|---|---|
  | Hauptfarbe Himmelblau | #2563EB | helleres Blau #8AB4FF |
  | Akzent Orange (Papierflieger) | #F97316 | #F97316 |
  | dritte Farbe Grün (Heftumschlag) | #16A34A | #16A34A |
  | Hintergrund der Seiten | Papierweiß #FBF7EC | Nachtblau #0F1B33 |
  | Kopfleiste | #2563EB | #13244A |
  | untere Navigationsleiste | Weiß | #13244A |
  | Karten | Weiß | #1B2D55 |
  | zarte Flächen (leicht abgehoben) | Weiß | #16264A |

  Die übrigen Farbtöne werden aus Himmelblau abgeleitet.
- Kopfleiste immer mit weißer Schrift und weißen Symbolen, Titel mittig.
- Karten: Ecken mit Rundung 16, leichter Schatten (Höhe 2).
- Große Aktionsknöpfe: orange mit weißer Schrift, Rundung 14. Der runde
  schwebende Knopf ebenfalls orange mit Weiß.
- Navigationsleiste: der gewählte Eintrag mit orangem Hintergrund in 25 %
  Deckkraft.

## Lernhilfe und Schrift

- Ist die Lernhilfe an (Eltern-Bereich), nutzt die ganze App die Schrift
  „Andika“ (eindeutige Buchstabenformen) mit 15 % mehr Zeilenhöhe. Aus:
  Systemschrift. Andika liegt der App bei (normal und fett), funktioniert
  also ohne Netz.
- Weil die Lernhilfe ab Werk an ist, zeigt eine neue Installation sofort
  Andika.
- Schaltet man die Lernhilfe um, muss sich die ganze Oberfläche sofort neu
  zeichnen (Schrift, Abstände), ohne Neustart. Der Eltern-Bereich (eigene
  Arbeit) stößt das an und braucht dafür einen Weg, die ganze App neu
  zeichnen zu lassen; ebenso der Design-Wechsel in den Einstellungen.

## Vorschau im Browser

Moderatoren und Lehrkräfte sehen einen Entwurf (oder einen freigegebenen
Eintrag) so, wie ihn die App zeigt: Auf der Seite des Entwurfs öffnet „In
der App ansehen“ die Web-Fassung der App unter
`/konto/app-vorschau/?basis=/konto/vorschau/e/<id>/&eintrag=<schluessel>`.

- **Nur mit `basis`.** Angenommen wird nur eine Basis der Form
  `/konto/vorschau/<teil>/…/` (gleiche Adresse, kein Schema, kein `..`).
  Eine andere Basis, oder im gebauten Web-Build gar keine, zeigt „Diese
  Adresse ist keine Vorschau von Heftpilot.“ Nur ein Debug-Lauf
  (`flutter run -d chrome`) ohne `basis` startet die normale App, zum
  Ausprobieren des Layouts.
- **Nichts wird gespeichert.** Datenbank (sqflite für Web, ohne Worker,
  `sqlite3.wasm` in `web/`) und Einstellungen liegen nur im Arbeitsspeicher
  des Tabs. Kein Neuanfang, kein Fehlerlog, keine App-Links.
- **Laden** wie bei der App, nur von der Basis und ohne Zugangsdaten: der
  Browser schickt das Anmelde-Cookie selbst mit, es gibt kein CORS und kein
  Token. `katalog.json` (genau ein Paket, das Fach) und `pakete/<datei>`;
  die ZIP wird im Speicher entpackt (`PaketZip.ausBytes`), nur die Listen
  werden übernommen (Klasse `vorschau`).
- **Medien** kommen einzeln vom Server: Paket-Dateien als
  `basis + "datei/" + datei`, Dateien des Inhalte-Servers als
  `basis + "medien/" + server`. YouTube ist ein `<iframe>` von
  youtube-nocookie und in der Vorschau immer erlaubt; Arbeitsblätter öffnen
  sich als PDF in einem neuen Tab. Ersatzschriften für Emoji und Symbole
  kommen ebenfalls vom eigenen Server, nie von Google.
- **Erste Seite** ist die Vorschau statt des Rahmens: keine
  Navigationsleiste, kein Eltern-Bereich, über jeder Seite das Band
  „Vorschau – nichts wird gespeichert“. Sie öffnet die Liste mit dem
  Eintrag (aus der Adresse, sonst aus `vorschau.eintrag` im Katalog) gleich;
  zurück stehen alle Listen des Pakets. Löschen ist ausgeblendet.
- **Fehler** des Servers kommen als JSON und werden so gezeigt: 401 mit
  „Anmelden“ (`/konto/anmelden`, als ganze Seite, auch wenn die Vorschau in
  einem iframe läuft), 409 mit den Fehlern des Entwurfs, 404 mit dem Text des
  Servers.
- Android und iOS ändern sich dadurch nicht: alles steht hinter `kIsWeb`
  bzw. dem Vorschaumodus, Web-Dateien kommen über bedingte Importe
  (`datenbank_start*.dart`, `youtube_rahmen*.dart`).

Bauen und Einspielen: [`docs/verteilung.md`](../verteilung.md), „Vorschau
im Browser“.

## Randfälle

- Unbekannter gespeicherter Design-Wert → wie System.
- Start ohne Internet und ohne Listen muss gehen (Startseite zeigt dann nur
  Kopfrechnen und den Hinweis zum Importieren).
