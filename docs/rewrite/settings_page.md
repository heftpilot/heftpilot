# Einstellungen

Ersetzt `lib/widgets/settings_page.dart`.

## Aufbau (eine scrollbare Liste)

Kopfleiste: „Einstellungen“. Darunter drei Abschnitte mit je einer
Zwischenüberschrift: mittig, etwas größer als der übrige Text, mit Abstand
davor („Optionen“, „Aktionen“, „Über Heftpilot“).

Jeder Eintrag hat Titel, Untertitel und links ein Symbol. Eingerückte
Schalter haben kein Symbol, nur einen Einzug in Symbolbreite.

### „Optionen“

1. **Inhalte vom Server** – „Neue Listen laden und aktualisieren“, Symbol
   Wolke mit Pfeil nach unten → Inhalte-Seite (eigene Arbeit).
2. **Eltern-Bereich** – „Lernhilfe, Belohnungen – mit PIN“, Symbol Familie
   → Eltern-Bereich (eigene Arbeit). Nach der Rückkehr Seite neu zeichnen,
   weil sich die Lernhilfe geändert haben kann (die ganze App zeichnet der
   Eltern-Bereich selbst neu, siehe `main.md`).
3. **Design** – Symbol Farbpalette. Untertitel: die aktuelle Wahl
   („Hell“, „Dunkel“, „System“; ohne gespeicherte Wahl „System“). Tipp
   öffnet unten ein Blatt mit „Hell“ (Sonne), „Dunkel“ (Mond), „System“
   (Zahnrad). Eine Auswahl speichert, gilt sofort in der ganzen App und
   schließt das Blatt.
   *Heute steht im Untertitel der interne englische Wert („Light“,
   „Dark“, „System“), kurz nach dem Öffnen sogar gar nichts. Neu: die
   deutschen Namen.* Die bisher gespeicherte Wahl muss nach dem Update
   erhalten bleiben (Speicherort siehe `database.md`, Schnittstellen).
4. **Automatisch vorlesen** (Schalter, Symbol sprechender Kopf) – „Aus:
   nichts wird von selbst vorgelesen, 🔊 geht weiter“. Vorgabe: an.
   Ausschalten bricht laufendes Vorlesen sofort ab.
5. Zwei eingerückte Schalter, Vorgabe je an:
   - „Vorderseite (Frage)“ – „Frage beim Erscheinen der Karte“
   - „Rückseite (Antwort)“ – „Antwort beim Umdrehen der Karteikarte“
6. Je **Sprache, die in den Listen vorkommt**, ein eingerückter Schalter
   „<Sprache> automatisch vorlesen“. Die Sprachen kommen aus den
   Listentiteln (Logik eigene Arbeit). Deutsch ist immer dabei; es
   erscheinen nur Sprachen, für die die App einen deutschen Namen kennt
   (Englisch, Französisch, Spanisch, Italienisch …). Reihenfolge:
   Fremdsprachen alphabetisch, Deutsch zuletzt. Untertitel bei Deutsch
   „Deutsche Wörter, Antworten und Lernkarten der Sachfächer“, sonst
   „<Sprache>e Wörter“ (z. B. „Englische Wörter“, „Französische Wörter“).
   **Ohne Listen nur der Schalter für Deutsch.** Vorgabe je Sprache: die
   frühere einzelne Einstellung „automatisch vorlesen“, wenn es sie gibt,
   sonst wie die Lernhilfe (an/aus).

   Für 5. und 6.: Ist 4. aus, sind diese Schalter ausgegraut und zeigen
   „aus“; ihre gespeicherte Stellung bleibt erhalten und erscheint wieder,
   sobald 4. an ist.
7. **Vorlese-Tempo** (Symbol Tacho) – im Untertitel ein Schieber von 0,2
   bis 0,7 der normalen Sprechgeschwindigkeit des Systems (0,5 = normal),
   10 gleiche Stufen. Vorgabe ohne gespeicherten Wert: 0,4 bei
   eingeschalteter Lernhilfe, sonst 0,5. Beschriftung beim Ziehen: unter
   0,3 „sehr langsam“, unter 0,45 „langsam“, unter 0,55 „normal“, sonst
   „schnell“. Beim Loslassen speichern und „Hello, how are you?“ in
   britischem Englisch mit der gewählten englischen Stimme vorlesen. Rechts
   Knopf mit Play-Symbol, Hinweis „Probe hören“: liest denselben Satz mit
   dem eingestellten Wert, ohne zu speichern.
8. **Deutsche Stimme** / **Englische Stimme** (Symbol Sprechblase) –
   Untertitel: Name der gewählten Stimme oder „Standard des Handys“. Tipp
   öffnet ein ziehbares Blatt, anfangs etwa 70 % der Bildschirmhöhe:
   - Kopf: Titel („Deutsche Stimme“ bzw. „Englische Stimme“, fett) und
     „▶ zum Probehören, Name antippen zum Auswählen. „online“-Stimmen
     klingen meist natürlicher, brauchen aber Internet.“
   - „Keine schöne Stimme dabei? So lädst du bessere“ (Fragezeichen-Symbol)
     → Hilfeseite.
   - „Standard des Handys“ – setzt die Wahl zurück und schließt.
   - Je installierter Stimme, deren Sprachkennung mit der Sprache beginnt
     (Deutsch also auch Österreich, Schweiz), alphabetisch nach Name: Name
     so, wie das System ihn liefert; darunter die Sprachkennung, bei
     Netzstimmen „ · online“. Als „online“ gilt eine Stimme, deren Name auf
     Netz hinweist oder die das System als netzgebunden meldet. Rechts ▶
     (Hinweis „Probe hören“): spielt eine Probe mit dieser Stimme,
     **ohne** sie zu wählen – „Hallo! Heute üben wir zusammen Vokabeln.“
     (deutsch) bzw. „Hello! Nice to meet you.“ (britisches Englisch).
     Tipp auf den Namen wählt sie, speichert und schließt.
   - Sind keine passenden Stimmen installiert, stehen nur die drei Einträge
     oben da.
   - Nach dem Schließen zeigt der Untertitel die neue Wahl.
9. **Bessere Stimmen laden** (Symbol Download-Kreis) – „Anleitung für
   Android und iPhone“ → Hilfeseite.

### „Aktionen“

10. **Exportieren** (Symbol Pfeil nach oben) – „Alle Listen als Datei
    sichern“ (ZIP über das Teilen-Menü des Handys, siehe `utils.md`).
    Heute keine Rückmeldung; ohne Listen stürzt es ab. → Klärung K9
    (Vorschlag: entfällt ganz).
11. **Importieren** (Symbol Pfeil nach unten) – „Listen aus einer Datei
    laden (.zip)“ → Dateiauswahl, dann Laden (siehe `utils.md`). Heute
    danach für eine Sekunde „Importiert“ – **auch wenn man die Auswahl
    abbricht**; bei kaputter Datei gar keine Meldung; die Zahl der Listen
    wird nicht genannt. → Klärung K8 (Vorschlag: „<n> Listen importiert“,
    bei Abbruch nichts, bei Fehler verständliche Meldung).

Ob 10. bleibt, ist offene Entscheidung 1 (README). Das Importieren bleibt:
es ist der einzige Weg, Listen ohne Inhalte-Server zu laden (der
Eltern-Bereich hat keinen eigenen Import, er verweist nur darauf).

### „Über Heftpilot“

12. Heute ein Eintrag mit Code-Symbol, Titel „Basiert auf QuizFlow“,
    Untertitel „Freie Software (GPL-3.0) – github.com/douxxtech/QuizFlow“;
    Tipp öffnet die Projektseite im Browser. Nach dem Umbau: Ursprung
    QuizFlow nennen, eigene Lizenz, Link zum eigenen Quelltext und
    Lizenzübersicht (Entscheidung Phase C).

Vorlese-Logik, Stimmenliste, Sprachen aus Listentiteln und Hilfeseite sind
eigene Arbeit; diese Seite ist nur die Oberfläche dazu.
