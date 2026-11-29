# Rewrite: Heftpilot als eigene Arbeit

Heftpilot ist als Fork von [QuizFlow](https://github.com/douxxtech/QuizFlow)
(GPL-3.0) entstanden. Damit die App unter eigener Lizenz in den Apple App
Store kann, werden die noch aus QuizFlow stammenden Teile **neu
geschrieben** – aus einer schriftlichen Funktionsbeschreibung, nicht durch
Umformulieren des vorhandenen Codes. Funktionalität ist nicht geschützt,
der konkrete Ausdruck schon (EuGH C-406/10). Dieser Ordner ist Grundlage und
Protokoll des Verfahrens. QuizFlow bleibt als Ursprung genannt.

Parallel geht eine Anfrage an die QuizFlow-Autoren um eine Zusatzerlaubnis
nach GPL § 7 für den App Store (Entwurf beim Betreiber, nicht im Repo).

## Ablauf

| Phase | Was | Wer sieht was |
|---|---|---|
| **A – Beschreibung** | Für jede Datei mit QuizFlow-Anteil beschreiben, *was* sie für den Nutzer tut (Bildschirme, Bedienung, Zustände, Daten, Randfälle, Zusammenspiel) – ohne Bezeichner, Struktur oder Code-Zitate. Dazu Anforderungen an die neue Datenbank. | Sitzung A liest den Code. |
| **B – Neuimplementierung** | Neue Sitzung schreibt die Teile neu, **nur** aus diesen Beschreibungen und den eigenen Dateien. | Sitzung B sieht den alten Code **nicht** (s. u.). |
| **C – Abgleich** | Prüfen, dass keine QuizFlow-Zeilen und keine übernommenen Strukturen übrig sind; Ergebnis hier protokollieren; dann Lizenz wählen. | Prüfer darf alles sehen. |

### Regeln für Phase B

- Arbeiten in einem **frischen, flachen Klon** des Branches `rewrite`
  (nur der letzte Stand, keine Historie), in dem die QuizFlow-Dateien
  (Liste unten, „neu zu schreiben“) vorher in einem eigenen Commit
  **gelöscht** sind. Kein Remote auf QuizFlow, kein Zugriff auf alte
  Stände (`git log -p`, `git show`, `git blame`, `checkout` älterer
  Commits), kein Blick in das QuizFlow-Repo oder seine Doku.
- Erlaubt: diese Beschreibungen, die eigenen Dateien im Arbeitsbaum
  (Lernhilfe, Wortkasten, Reisepass, Medien, Inhalte, Prüfung, Rechnen,
  Deko, Eltern-Bereich …), Tests, Flutter-/Paket-Dokumentation.
- Eigene Dateien rufen heute alte Schnittstellen auf (Namen der alten
  Datenbank- und Datenobjekte). Phase B legt **eigene** Schnittstellen
  nach `datenbank.md`/`models.md` fest und passt die eigenen Dateien an;
  alte Namen nicht übernehmen.
- Unklarheiten nicht durch Raten am alten Verhalten lösen, sondern
  Michael fragen und die Antwort hier unter „Klärungen“ eintragen.
- Commits wie im Repo üblich (Autor GitHub-noreply, nur `Co-Authored-By`).

### Phase C – Abgleich

1. `git blame -w -M -C` über `lib/`: keine Zeile mehr von QuizFlow-Autoren
   außer reinen Flutter-Standardzeilen (Imports, schließende Klammern);
   Liste der Reste hier eintragen und begründen.
2. Ähnlichkeit gegen QuizFlow (`upstream/main`) mit einem Werkzeug zur
   Erkennung von Code-Kopien (z. B. jscpd, Token-Vergleich), Schwelle und
   Ergebnis hier eintragen.
3. Struktur: Datei- und Klassenaufteilung, Namen, Datenbankschema mit
   QuizFlow vergleichen; Übereinstimmungen, die nicht durch Flutter oder
   die Fachlichkeit erzwungen sind, nachbessern.
4. **Außerhalb von `lib/`** (Messung 11.10.2026, siehe „Reste außerhalb
   von `lib/`“): Plattform-Gerüste neu erzeugen statt übernehmen, QuizFlow-
   Metadaten und alte Symbole entfernen, Paketnamen umstellen.
5. Dann Lizenz wählen (Vorschlag: Apache-2.0), `LICENSE`, README,
   Einstellungen „Über Heftpilot“ (Ursprung QuizFlow, eigener Quelltext,
   Lizenzübersicht) anpassen. Die Historie mit QuizFlow bleibt erhalten.

## Messung (Ausgangslage)

`git blame -w -M -C` über `lib/*.dart`, Stand `main` = `e1073e6`
(10.10.2026), QuizFlow = alles, was nicht vom Autor
`6681516+buhao75@users.noreply.github.com` stammt (judemont, Ananya
Timalsina, JdM): **2.763 von 9.462 Zeilen (29,2 %)**.

### Neu zu schreiben (Beschreibung in diesem Ordner)

| Datei | QuizFlow / gesamt | Beschreibung |
|---|---|---|
| `lib/utilities/database.dart` | 398 / 468 | [database.md](database.md), [datenbank.md](datenbank.md) |
| `lib/widgets/write_page.dart` | 203 / 673 | [write_page.md](write_page.md) |
| `lib/widgets/voc_details_page.dart` | 160 / 371 | [voc_details_page.md](voc_details_page.md) |
| `lib/widgets/settings_page.dart` | 134 / 346 | [settings_page.md](settings_page.md) |
| `lib/widgets/flashcard.dart` | 107 / 198 | [flashcard.md](flashcard.md) |
| `lib/utilities/utils.dart` | 99 / 128 | [utils.md](utils.md) |
| `lib/widgets/flashcards_page.dart` | 82 / 265 | [flashcards_page.md](flashcards_page.md) |
| `lib/pages_layout.dart` | 56 / 65 | [pages_layout.md](pages_layout.md) |
| `lib/widgets/result_page.dart` | 55 / 271 | [result_page.md](result_page.md) |
| `lib/main.dart` | 55 / 144 | [main.md](main.md) |
| `lib/widgets/subset_card.dart` | 54 / 86 | [subset_card.md](subset_card.md) |
| `lib/widgets/word_card.dart` | 47 / 53 | [word_card.md](word_card.md) |
| `lib/widgets/home_page.dart` | 39 / 216 | [home_page.md](home_page.md) |
| `lib/widgets/voc_card.dart` | 25 / 113 | [voc_card.md](voc_card.md) |
| `lib/models/subset.dart`, `voc.dart`, `answer.dart`, `word.dart` | 31/31, 27/46, 21/21, 12/65 | [models.md](models.md) |

Die Beschreibungen umfassen die **ganze** Datei, auch die eigenen Anteile
darin – neu geschrieben wird die Datei als Ganzes.

### Entfällt

| Datei | QuizFlow / gesamt |
|---|---|
| `lib/widgets/subset_editor_card.dart` | 353 / 363 |
| `lib/widgets/voc_editor_page.dart` | 314 / 411 |
| `lib/widgets/InputChip/flutter_input_chips.dart` | 201 / 204 |
| `lib/widgets/InputChip/flutter_chips.dart` | 103 / 104 |
| `lib/widgets/dismissible_card.dart` | 51 / 51 |
| `lib/widgets/word_editor_card.dart` | 44 / 48 |
| `lib/widgets/InputChip/chips_controller.dart` | 28 / 29 |
| `lib/widgets/InputChip/input_chips_controller.dart` | 23 / 25 |

Was daran hängt und bleiben muss (Antwort-Chips als Anzeige u. a.):
[listen-editor.md](listen-editor.md).

### Kleine Reste in eigenen Dateien (Flutter-Standardzeilen)

`tts.dart` 11, `pruefen_page.dart` 4, `medien.dart` 4, `reise.dart` 4,
`eltern_page.dart` 3, `deko.dart` 3, `lernhilfe.dart` 3,
`rechnen_page.dart` 3, `inhalte.dart` 2, `pass_page.dart` 2,
`wortkasten.dart` 2 Zeilen (gezählt mit Leerzeilen). Inhalt: Import-Zeilen der Pakete für
Einstellungsspeicher, Sprachausgabe, Dateipfade; das Holen des
Einstellungsspeichers; Gerüstzeilen einer Seite bzw. einer Spalte;
schließende Klammern. Nicht schutzfähig; werden in Phase B beim Anpassen
an die neuen Schnittstellen ohnehin berührt und in Phase C erneut gemessen.
In `pruefen_page.dart` hängen zwei der vier Zeilen am alten Rahmen und am
Weg „nochmal die Übungskarten“ – mit dem neuen Rahmen anpassen.

### Reste außerhalb von `lib/`

`git blame -w -M -C` auf `e1073e6` außerhalb von `lib/` (Zeilen von
QuizFlow-Autoren / gesamt): `pubspec.lock` 807/1087 (erzeugt),
`LICENSE` 674/674, `linux/` (Gerüst, ~470 Zeilen), `android/app/build.gradle`
84/95, `AndroidManifest.xml` 43/46, `.gitignore` 43/46, `README.QuizFlow.md`
38/38, `pubspec.yaml` 36/73, `.metadata` 25/30, `android/settings.gradle`,
`android/build.gradle`, `styles.xml` (4 Fassungen), `fastlane/metadata/`
(Titel „QuizFlow“, Beschreibung, 7 Bildschirmfotos), Android-Paket
`jdm.apps.quizflow` (Namensraum) mit Startklasse unter `com/example/voclearner`,
alte Android-Symbole `ic_launcher.png` (5 Größen; verwendet wird das eigene
`launcher_icon`), Tests je 1–2 Zeilen (Imports).

Vorschlag für Phase C: `linux/` und `fastlane/` löschen (keine Ziele der
App), `README.QuizFlow.md` durch einen Ursprungs-Absatz im README ersetzen,
alte `ic_launcher`-Symbole löschen, Android-Gerüst mit `flutter create`
(Vorlage des Flutter-Projekts, BSD) für `de.mistit.heftpilot` neu erzeugen und
die eigenen Einstellungen (App-Kennung, Signatur, Berechtigungen, Symbol)
wieder eintragen, `pubspec.yaml` neu schreiben, `pubspec.lock` neu erzeugen,
`.gitignore`/`.metadata` aus der Flutter-Vorlage.

## Entscheidungen (Michael) – mit Empfehlung der Prüfung

1. ✅ *Entschieden 11.10.: entfällt (K9).* **Alle Listen sichern** (Export als ZIP) behalten? **Empfehlung: entfällt**
   – Inhalte kommen vom Server, eigene Listen aus Dateien, die man ohnehin
   hat; heute stürzt es ohne Listen ab und sichert weder Medien noch
   Lernstand (→ K9). Eine Sicherung des **Lernstands** gehört zum späteren
   Server-Sync.
2. ✅ *Entschieden 11.10.: beide lesen, nur Server-Format schreiben.* **Liste von Antworten je Karte** (zweites Antwortformat der Listendatei)
   weiter lesen? **Empfehlung: ja, beim Lesen beide Formate behalten** – es
   kostet wenig, die Beispieldateien und ein Test nutzen es, und eigene
   Listen aus älteren Exporten bleiben ladbar. Schreiben nur noch das
   Server-Format (eine Antwort als Text; mehrere Bedeutungen mit Komma).
3. ✅ *Entschieden 11.10.: vor Phase B im Server – je Karte Dokument, Schlüssel, Richtung; je Liste das jüngste Heft-Datum (K7); je Teil Dokument und Bezeichnung (z. B. „Heft S. 5“, für die Vokabel-Stempel aus K1).* **Schlüssel in den Paketen:** **Empfehlung: vor Phase B** in
   `heftpilot_format` (Paketbau: je Karte Dokument, Schlüssel, Richtung;
   `FORMAT_VERSION` erhöhen). Die heutige App ignoriert unbekannte Felder
   (geprüft), alte Geräte laufen weiter; Phase B baut dann gegen echte
   Pakete und kann die Zuordnung selbst bilden.
4. ✅ *Entschieden 11.10.: entfällt – Umstieg mit Neuanfang, keine Zuordnung nötig (K22).* **Zuordnungstabelle:** **Empfehlung: keine eigene Tabelle ausliefern** –
   die App bildet die Zuordnung aus den neuen Paketen (Listentitel +
   angezeigte Frage → Dokument, Schlüssel, Richtung). `heftpilot
   app-schluessel` bleibt als Prüfwerkzeug (`datenbank.md` Abschnitt 4).
5. ✅ *Entschieden 11.10.: jetzt, nach Entscheidung 3.* **Zeitpunkt von Phase B:** **Empfehlung: jetzt**, nach Entscheidung 3 und
   den Klärungen unten – unabhängig vom Server-Sync (der baut später auf der
   neuen Datenbank auf); nur so kommt die App bald in den App Store.

## Klärungen vor Phase B (Prüfung 11.10.2026)

Heutiges Verhalten, das vermutlich ein Fehler ist oder eine Entscheidung
braucht. Die Beschreibungen beschreiben jeweils den **heutigen** Stand und
verweisen mit „→ Klärung Kn“ hierher. Michael entscheidet, die Antwort wird
hier eingetragen; Phase B baut nach der Antwort.

| Nr. | Heute | Vorschlag der Prüfung |
|---|---|---|
| K1 | Schreiben/Karteikarten aus einem **Teil**: Sind 90 % der Karten dieses Teils sicher, gibt es den Stempel der **ganzen Liste**; die Regel „Teil oder kurze Liste“ greift nie | Teil bringt nie den Stempel der ganzen Liste; dafür zählen immer 90 % der ganzen Liste |
| K2 | Liste löschen geht ohne Eltern-PIN | nur mit Eltern-PIN |
| K3 | „Noch üben“ in Karteikarten stuft auch sichere Karten zurück (ohne Lernhilfe auf Anfang) | Selbstbewertung senkt höchstens ein Fach |
| K4 | Schreiben: Eine zweimal falsche Karte kommt kein drittes Mal, die Meldung „kommt am Ende der Runde nochmal“ stimmt dann nicht | Meldung nur, wenn die Karte wirklich wiederkommt |
| K5 | Schreiben: Richtige Antwort über eine andere Karte gleicher Frage zählt im Lernstand als falsch | zählt als richtig |
| K6 | Listen-Seite frischt Zahlen nach Übungen aus einem Teil nicht auf | nach jeder Übung auffrischen |
| K7 | Startseite: Listen in Ladereihenfolge, aktualisierte Pakete rutschen ans Ende, „Los geht's“ springt | feste Reihenfolge (Fach, dann Titel bzw. Reihenfolge im Paket) |
| K8 | Import von Hand: „Importiert“ auch bei Abbruch, kaputte Datei stumm, halb übernommene Listen bleiben | „<n> Listen importiert“, Abbruch still, Fehler melden, nichts halb übernehmen |
| K9 | „Alle Listen sichern“: ohne Listen Absturz, ohne Medien und Lernstand | entfällt (Entscheidung 1) |
| K10 | Karteikarten mit leerer Liste bleiben leer stehen (Schreiben geht sofort zum Ergebnis) | einheitlich: sofort zum Ergebnis bzw. Knopf gar nicht zeigen |
| K11 | Listen mit 1–2 Karten bekommen nie einen Stempel und zeigen „noch 0 Karten sicher machen.“ | eigener Text, z. B. „Für einen Stempel braucht die Liste mindestens 3 Karten.“ |
| K12 | „Teil n“ zählt ausgeblendete leere Teile mit | lückenlos zählen |
| K13 | Überschrift „Abfragen“ steht auch ohne Knopf darunter | dann ausblenden |
| K14 | „1 Listen geladen“ | Einzahl „1 Liste geladen“ |
| K15 | Design-Wahl wird erst nach dem ersten Bild geladen (kurzes Aufblitzen) | vor dem ersten Bild laden |
| K16 | Antwort-Chips in fester Höhe (etwa 75 Punkte, auch bei einer Reihe; leere Fläche ohne Antwort) | Höhe nach Inhalt, ohne Antwort keine Fläche |
| K17 | Während „Gut gemerkt!“ (2 s) ist „Weiter“ antippbar und überspringt eine Karte | in dieser Zeit keine Eingabe |
| K18 | Unterbrochene Schreib-Runde: eine gerade falsch beantwortete Karte wird beim Fortsetzen doppelt bewertet | ausschließen |
| K19 | Übungsknöpfe sind schon vor dem Laden der Karten antippbar (Listen-Seite: leere Kartenmenge; Karteikarten: „Noch üben“ bewertet unsichtbare Karten) | erst nach dem Laden zeigen, bis dahin Ladeanzeige |
| K20 | Von Hand geladene Pakete verlieren ihre Herkunft und erscheinen nach dem nächsten Server-Update doppelt | Herkunft aus der Datei übernehmen, wenn vorhanden, oder beim Laden warnen |
| K21 | Listendateien in der ZIP zeichenweise sortiert („10“ vor „2“) | beibehalten (Server-Pakete sind darauf abgestimmt) |
| K22 | Eigene Listen (ohne Paket) bei der Umstellung übernehmen – dafür alte Datenbankdatei lesen | ja, wenn es auf den Familiengeräten eigene Listen gibt (vorher prüfen); Format in `database.md`, Schnittstellen |
| K23 | Karteikarten: Der Hinweis beim Ziehen bleibt stehen, wenn die Karte zurückfedert | beim Zurückfedern ausblenden |

## Klärungen (Antworten)

Entschieden von Michael am 11.10.2026. Wo eine Beschreibung „→ Klärung Kn“
sagt, gilt **diese Antwort**, nicht das dort beschriebene heutige Verhalten.

| Nr. | Antwort |
|---|---|
| K1 | **Sachfach-Listen:** Stempel nur für die ganze Liste (90 % aller Karten, mindestens 3); ein geschaffter Teil (90 % des Teils sicher) bekommt eine eigene sichtbare Belohnung – Ergebnis-Seite „Teil geschafft! ⭐ Noch <k> Karten bis zum Stempel der Liste“ und ein Stern an der Teil-Kachel. **Vokabellisten:** jede Heftseite (jeder Teil; im Paket ein Teil je Vokabelseite bzw. Arbeitsblatt) ist ein **eigenes Kapitel mit eigenem Stempel** (90 % der Karten dieser Seite, mindestens 3) – sonst gäbe es bei der wachsenden Jahresliste kaum Stempel. Schlüssel des Kapitels ist das Dokument der Seite, nicht der Titel. Der Lernstand zählt in allen Fällen gleich |
| K2 | Liste löschen nur nach Eingabe der **Eltern-PIN** |
| K3 | „Noch üben“ in den Karteikarten senkt eine Karte **höchstens um ein Fach** |
| K4 | Die Meldung „kommt am Ende der Runde nochmal“ nur, wenn die Karte wirklich wiederkommt (Verhalten sonst wie heute: eine Wiederholung je Runde) |
| K5 | Eine Antwort, die als richtig angezeigt wird (auch über eine andere Karte gleicher Frage), **zählt im Lernstand als richtig** |
| K6 | Nach **jeder** Übung (auch aus einem Teil) Zahlen, Balken und Stempeltext auffrischen |
| K7 | Startseite: **neueste Inhalte oben** – sortiert nach dem jüngsten Datum im Heft (Vokabelliste: jüngste Seite), ältere rutschen nach unten. Dazu **Favoriten**: ⭐ an der Kachel heftet eine Liste ganz nach oben (nur auf dem Gerät gespeichert). Das jüngste Datum je Liste liefert das Paket (Entscheidung 3) |
| K8 | Import von Hand: „<n> Listen importiert“ (Einzahl bei 1), Abbruch ohne Meldung, kaputte Datei mit verständlicher Fehlermeldung und **nichts** übernommen |
| K9 | „Alle Listen sichern“ **entfällt** (Sicherung des Lernstands später mit dem Server-Sync) |
| K10 | Liste ohne Karten: **keine Übungsknöpfe** |
| K11 | Listen mit weniger als 3 Karten: Text „Für einen Stempel braucht die Liste mindestens 3 Karten.“ |
| K12 | „Teil n“ lückenlos zählen |
| K13 | Überschrift „Abfragen“ nur, wenn darunter ein Knopf steht |
| K14 | „1 Liste geladen“ (Einzahl) |
| K15 | Design-Wahl **vor** dem ersten Bild laden |
| K16 | Antwort-Chips so hoch wie nötig (scrollen erst bei vielen), ohne Antwort keine Fläche |
| K17 | Während „Gut gemerkt!“ keine Eingabe |
| K18 | Nach dem Fortsetzen keine doppelte Bewertung |
| K19 | Bis die Karten geladen sind: Ladeanzeige, keine Übungsknöpfe |
| K20 | Paketkennung aus der Datei übernehmen, wenn vorhanden (kein Doppel nach dem nächsten Server-Update) |
| K21 | ZIP-Sortierung wie heute (zeichenweise) |
| K22 | *Erst „übernehmen“, dann geändert:* **Umstieg mit Neuanfang** – keine Übernahme von Inhalten, Lernstand und Stempeln; die alte Datenbank wird nicht gelesen, eigene Listen lädt man neu (`datenbank.md` Abschnitt 4) |
| K23 | Hinweis beim Ziehen verschwindet, wenn die Karte zurückfedert |

### Fragen aus Phase B (Antworten Michael, 11.10.2026)

| Nr. | Frage | Antwort |
|---|---|---|
| K24 | Vokabel-Seitenstempel (K1): einer je Heftseite oder je Richtung? | **Einer je Heftseite** für beide Richtungen; Schlüssel Klasse + Dokument der Seite. Es gibt ihn, sobald 90 % der Seite in der geübten Richtung sicher sind |
| K25 | Woran hängt der Stempel einer Sachfach-Liste? | Eine Sachfach-Liste kommt aus **einem Dokument**: Schlüssel = dieses Dokument (bei mehreren ausnahmsweise das erste); eigene Listen ohne Dokument: der Titel |
| K26 | Woher kommt die „Klasse“ im Schlüssel? | **Letzter Pfadteil der Server-Adresse** (`…/2026-27-5c/` → `2026-27-5c`), beim Laden eines Pakets gemerkt; von Hand geladene Listen: leer |
| K27 | Was zeigen Kachel und Listen-Seite einer Vokabelliste mit Seitenstempeln? | Kachel „✓ n von m Seiten“ und Balken zum nächsten Seitenstempel (jüngste Seite ohne Stempel); Listen-Seite Text zur Liste insgesamt, jede Teil-Karte „✓ Stempel“ oder „noch k Karten“; „Los geht's“: erste Liste mit einer Seite ohne Stempel |
| K28 | Unter welchem Feld steht die Paketkennung in einer Datei (K20)? | **Gibt es noch nicht**: von Hand geladen = eigene Listen; kommt nach, sobald der Server ein Feld liefert |
| K29 | Eine Runde bringt mehrere Seiten auf 90 %? | **Alle Stempel vergeben**, die Ergebnis-Seite zeigt jede Landung, Konfetti einmal |
| K30 | Bleibt der Teil-Stern (K1), wenn Karten wieder unsicher werden? | **Bleibt gespeichert** (Datenbank) |
| K31 | NFC für die Schlüssel | Paket **`unorm_dart`** (MIT, reines Dart) |

### Entscheidungen in Phase B ohne Rückfrage (bitte in Phase C prüfen)

✅ *Von Michael am 11.10.2026 in Phase C bestätigt – alle so übernommen.*

- Liste löschen, solange keine Eltern-PIN gesetzt ist: Hinweis, die PIN im
  Eltern-Bereich anzulegen; ohne PIN wird nicht gelöscht (K2 wörtlich).
- Startseite: Listen ohne Datum (eigene Listen) stehen unter denen mit
  Datum; bei gleichem Datum gilt die Ladereihenfolge.
- „Los geht's“ überspringt Listen, die nie einen Stempel bekommen können
  (weniger als 3 Karten bzw. keine Seite mit 3 Karten).
- Schreiben ohne Lernhilfe, mehrere Bedeutungen: „Auch möglich“ erst, wenn
  die Karte ganz geschafft ist – vorher würde es die fehlenden Bedeutungen
  verraten.
- Teil-Karte zeigt zusätzlich ihren Namen („Heft S. 5“ aus dem Paket, sonst
  „Teil n“) und ihren Zustand (Seitenstempel bzw. ⭐).
- Name eines Seitenstempels: „<Listentitel> · <Seitentitel>“.
- Teil-Stern: nach jeder geprüften Runde der Liste für jeden Teil, der 90 %
  erreicht (auch bei Runden über die ganze Liste); keine Mindestzahl.
- Kopfrechnen-Stempel hängen am Schlüssel `rechnen:<Bereich>[:<Reihe>]`.
- Belohnungen liegen jetzt in der Datenbank (beginnen leer wie entschieden).
- Neuanfang löscht außer der alten Datei auch `wortkasten`, `stempel`,
  `belohnungen`, `paket_*`, `inhalte_neu`, `inhalte_geprueft` – ohne das
  hielte der Inhalte-Server die Pakete für „absichtlich gelöscht“ und böte
  sie nicht neu an. Marke `datenstand` = 1, läuft nur einmal.
- Antworten liegen als JSON in der Kartenzeile (keine eigene Tabelle).
- Ältere Sicherungen mit Prüfangaben als Text: gelesen werden `luecken` und
  `falsch` auch als JSON-Text; ein anderes Feld ist Phase B nicht bekannt.

## Protokoll

| Datum | Phase | Sitzung | Was |
|---|---|---|---|
| 11.10.2026 | C – erneute Messung | Claude Code, Prüfsitzung auf dem Pi | Stand `45cc391`. `git blame -w -M -C` über alle Textdateien: `lib/` **50 von 8.546 Zeilen** QuizFlow-Autoren zugeordnet, alle Standard (Importe von `shared_preferences`/`path_provider`/`flutter_tts`/`sqflite_common_ffi`, `SharedPreferences.getInstance()`, `sqfliteFfiInit()`, Klammern, Leerzeilen); kein `TTS` mehr. Außerhalb von `lib/`: `pubspec.lock` (erzeugt), Android-Gerüst, `.metadata`, `.gitignore`, `pubspec.yaml` (Abhängigkeiten, Flutter-Schlüssel) – Text der Flutter-Vorlage bzw. Paketnamen, den `-C` der ersten Vorlage im Ursprung zuordnet; `LICENSE` nur Leerzeilen und „END OF TERMS AND CONDITIONS“; `ios/` und Symbole eigene Commits. jscpd 4.0.5 über beide Bäume (Dart, Kotlin, Gradle, YAML, XML; ohne `docs/`, `assets/`): 50/5 → 1 Fund, 25/3 → 5 Funde zwischen den Projekten, alle in `AndroidManifest.xml` und `styles.xml` – Flutter-Vorlage (Kommentare „Specifies an Android theme …“, `flutterEmbedding`, `ProcessTextPlugin`), kein QuizFlow-Ausdruck. `CONTRIBUTING.md` (2 Zeilen aus QuizFlow) gelöscht. **Ergebnis: kein QuizFlow-Code mehr; Apache-2.0 ist möglich.** Offen vor `main`: Codemagic-Build `26.10.18+1` (Signatur MiStIT), Update-Test über 26.10.16. |
| 11.10.2026 | C – Umsetzung | Claude Code, lokale Sitzung `4ef8afae-5602-40e7-89d2-491bfcc0b5ac` (Windows, ohne Blick in QuizFlow) | `tts.dart`/`TTS`/`speech` → `vorlesen.dart`/`Vorlesen`/`sprechen`; feste Prüfwerte des Servers in `test/schluessel_test.dart` (App ergibt dieselben SHA-256); `linux/`, `fastlane/`, `README.QuizFlow.md` gelöscht, Ursprungs-Absatz im README; `android/app/keystore.jks` gelöscht (Zertifikat CN=Judemont, wird nicht verwendet – die installierte App und die Release-Builds tragen den eigenen Schlüssel CN=Michael Steigemann/MiStIT, Signatur über `android/key.properties` aus Codemagic); Android-Gerüst mit `flutter create --org de.mistit --project-name heftpilot` neu (Kotlin-DSL, AGP 9.1, Kotlin 2.4, Gradle 9.3, Namensraum und Startklasse `de.mistit.heftpilot`), eigene Einstellungen wieder eingetragen (App-Kennung, versionCode-Berechnung, Signatur, `INTERNET`, `TTS_SERVICE`, ABI-Filter, Label, Symbol); Symbole und Startbild mit `flutter_launcher_icons`/`flutter_native_splash` neu erzeugt, alte `ic_launcher.png` weg; `pubspec.yaml` neu (ohne flutter_archive, flip_card, flutter_langdetect, rapidfuzz), `pubspec.lock` neu, `.gitignore`/`.metadata` aus der Vorlage; Lizenz Apache-2.0 (`LICENSE`, README, „Über Heftpilot“ mit Lizenzseite inkl. Andika-OFL), `CLAUDE.md` und Verteilungs-Doku angepasst; Version `26.10.18+1` vorbereitet. Tests: 119 grün, `flutter analyze` ohne Befund; Debug-Build startet auf dem Android-Testgerät (versionCode 26101801). |
| 11.10.2026 | C (Prüfung) | Claude Code, Prüfsitzung auf dem Pi | QuizFlow als `upstream` geholt; `git blame -w -M -C` über `lib/` (52 / 8.520, nur Standardzeilen), jscpd 4.0.5 gegen `upstream/main` (0 Kopien bei 50/5 und 25/3), Struktur und Datenbankschema verglichen (verschieden bis auf `main.dart` und `tts.dart`/`TTS`), Normalisierung gegen den Server geprüft. Offen: Umbenennen in `tts.dart`, Reste außerhalb von `lib/`, Lizenz (siehe „Ergebnis Phase C“). |
| 11.10.2026 | B | Claude Code, lokale Sitzung `4ef8afae-5602-40e7-89d2-491bfcc0b5ac`, flacher Klon `heftpilot-phase-b` (Stand `56bee60`) | Gelesen: dieses README, alle Beschreibungen in diesem Ordner, `CLAUDE.md`, alle eigenen Dateien in `lib/` und `test/` samt Fixtures; Paket-Doku von `archive`, `unorm_dart`, `confetti` im Pub-Cache. Kein alter Stand, kein QuizFlow, nichts außerhalb des Ordners. Fragen K24–K31 gestellt und eingetragen. Gebaut: Datenschicht `lib/daten/` (Inhalt, Schlüssel, Ablage mit neuer Datenbank `heftpilot.sqlite`, Listendatei, Paket-ZIP, Neuanfang, Listenstand mit Stempel-/Sternregeln), App-Start und Design (`main.dart`, `utilities/design.dart`), Rahmen (`rahmen.dart`), Startseite, Kachel, Listen-Seite, Teil-Karte, Kartenübersicht, Antwort-Chips, Karteikarte, Karteikarten, Schreiben, Ergebnis, Einstellungen. Eigene Dateien angepasst: Wortkasten und Reise speichern in der Datenbank an stabilen Schlüsseln, Inhalte (Klasse, Ersetzen in einer Transaktion), Prüfung, Prüfen-Seite, Reisepass, Eltern-Bereich, Kopfrechnen, TTS (Stimmprobe), Deko (Lint). Tests: 116 grün (`flutter analyze` ohne Befund), neu u. a. Schlüssel, Ablage, Lernstand an Schlüsseln, ZIP, Neuanfang, Stempelregeln, Oberfläche. Die App selbst lief auf dem Rechner nicht (Entwicklermodus aus) – Gerätetest über Codemagic steht aus. |
| 11.10.2026 | A-Prüfung | Claude Code, Prüfsitzung auf dem Pi (darf alten Code lesen, übernimmt Phase B nicht) | Alle Beschreibungen gegen `lib/` gelesen (drei Prüfteile parallel), Messung wiederholt (gleich: 2.763 / 9.462, alle Dateien und Zahlen gleich), außerhalb von `lib/` gemessen, `datenbank.md` gegen `heftpilot_format` geprüft (Normalisierung, Schlüssel, `app-schluessel`, Paketformat: passt), `heftpilot app-schluessel` für die echte Klasse: 295 Schlüssel, jeder genau einmal. Ergänzt: Lücken und Falschaussagen in allen Beschreibungen, Clean-Room-Stellen (Parameterlisten, Bauteil-Hinweise, Speicherfelder) fachlich umformuliert, Schnittstellen zum Einlesen (`database.md`), Klärungen K1–K23, Empfehlungen zu den offenen Entscheidungen, Reste außerhalb von `lib/`, Prompt für Sitzung B geschärft. |
| 11.10.2026 | A | Claude Code, lokale Sitzung `3355dc13-d7f4-45a9-afb9-b7361ae46c77` | Branch `rewrite` von `main` (`e1073e6`). Messung wie oben. Gelesen: alle Dateien der beiden Tabellen oben vollständig (Editor-Dateien und Eingabe-Chips nur, soweit für „was hängt daran“ nötig), dazu die eigenen Dateien `wortkasten.dart`, `reise.dart` (Anfang), `inhalte.dart` (Paket laden), `lernhilfe.dart` (nur Funktionsnamen), Tests `import_test.dart`, `inhalte_test.dart`, Fixture `definition_format.json`; aus `heftpilot-server`: `heftpilot_format/parser.py` (Schlüssel, Normalisierung, Zuordnung) und `pakete.py` (Paketformat); privates Konzept des Betreibers (Abschnitt Lizenz) und Abarbeitungsplan. Beschreibungen in diesem Ordner geschrieben. |

## Stand nach Phase B (je Beschreibung)

| Beschreibung | Neu | Stand |
|---|---|---|
| [database.md](database.md), [datenbank.md](datenbank.md) | `lib/daten/ablage.dart`, `listendatei.dart`, `paket_zip.dart`, `neuanfang.dart`, `schluessel.dart` | fertig; Lernstand, Stempel, Sterne, Belohnungen, Schreib-Runden, Favoriten in der Datenbank an Schlüsseln; Neuanfang wie Abschnitt 4 |
| [models.md](models.md) | `lib/daten/inhalt.dart` (Liste, Karte, Teil, TeilAnsicht) | fertig; Teile ab 0, gekappt, lückenlos nummeriert (K12) |
| [utils.md](utils.md) | `lib/daten/paket_zip.dart` | fertig; alles oder nichts (K8), ZIP-Sortierung zeichenweise (K21), Sichern entfällt (K9), K20 nach K28 |
| [main.md](main.md) | `lib/main.dart`, `lib/utilities/design.dart` | fertig; Design vor dem ersten Bild (K15) |
| [pages_layout.md](pages_layout.md) | `lib/rahmen.dart` | fertig; drei Bereiche |
| [home_page.md](home_page.md) | `lib/widgets/start_seite.dart` | fertig; neueste oben, Favoriten (K7), „1 Liste geladen“ (K14) |
| [voc_card.md](voc_card.md) | `lib/widgets/listen_kachel.dart` | fertig; Seitenstempel nach K27, Stern zum Anheften |
| [voc_details_page.md](voc_details_page.md) | `lib/widgets/listen_seite.dart` | fertig; K2, K6, K10, K11, K13, K19 |
| [subset_card.md](subset_card.md) | `lib/widgets/teil_karte.dart` | fertig; Stempel/Stern je Teil (K1) |
| [word_card.md](word_card.md) | `lib/widgets/karten_uebersicht.dart` | fertig; K16 |
| [listen-editor.md](listen-editor.md) | `lib/widgets/antwort_chips.dart` | Chips als Anzeige fertig; Editor entfällt |
| [flashcards_page.md](flashcards_page.md) | `lib/widgets/karteikarten_seite.dart` | fertig; K3, K10, K19, K23 |
| [flashcard.md](flashcard.md) | `lib/widgets/karteikarte.dart` | fertig; eigene Dreh- und Zieh-Animation (Paket `flip_card` nicht mehr benutzt) |
| [write_page.md](write_page.md) | `lib/widgets/schreiben_seite.dart` | fertig; K4, K5, K17, K18, Fortsetzen über Schlüssel |
| [result_page.md](result_page.md) | `lib/widgets/ergebnis_seite.dart` | fertig; Stempel nach K1/K24/K29, Teil-Stern |
| [settings_page.md](settings_page.md) | `lib/widgets/einstellungen_seite.dart` | fertig; deutsche Design-Namen, Import nach K8, Exportieren entfällt; „Über Heftpilot“ unverändert (Phase C) |

### Offene Punkte nach Phase B

1. **Gerätetest:** Frische Installation auf einem Android-Testgerät am
   11.10.2026 geprüft (Debug-Build neben der alten App): startet leer,
   lädt alle Pakete im Format 6 (295 Karten, 295 verschiedene
   Lernschlüssel), Karteikarten, Schreiben mit Fortsetzen und Auswahl wie
   beschrieben. **Update** über die alte Version am 11.10.2026 geprüft:
   Codemagic-APK `26.10.17` (gleicher Schlüssel) per `adb install -r` über
   `26.10.16` – startet leer, Inhalte-Server und Einstellungen bleiben,
   „Neue Inhalte“ bietet alle Pakete an, Laden klappt, kein Absturz.
   **Offen:** mit dem Build `26.10.18` (neues Android-Gerüst, neue
   Startklasse) prüfen, ob ein Symbol auf dem Startbildschirm erhalten
   bleibt; Stempel und Landung, sobald Karten „sicher“ sind (ab dem
   zweiten Tag); iOS (Ad hoc/TestFlight).
2. **Normalisierung gegen den Server:** Die App-Tests (`test/schluessel_test.dart`)
   nutzen die Fallgruppen aus `datenbank.md`; die Beispiele der Server-Tests
   selbst lagen Phase B nicht vor. Abgleichen, ebenso ob der SHA-256 einer
   Karte ohne `id:` über genau diese Normalisierung gebildet wird.
3. **K28:** Feld für die Paketkennung in Dateien, sobald der Server eins
   liefert.
4. **Unbenutzte Pakete** in `pubspec.yaml`: `flutter_archive`, `flip_card`,
   `flutter_langdetect`, `rapidfuzz` (Phase C beim Neuschreiben von
   `pubspec.yaml` streichen; `share_plus` braucht nur noch
   `medien_anzeige.dart`).
5. „Über Heftpilot“ (Lizenz, Quelltext-Link) nach der Lizenzwahl.
6. Die App lief in Phase B nicht auf dem Rechner (Windows-Entwicklermodus
   aus); geprüft sind Logik und einzelne Seiten über Tests.

## Ergebnis Phase C (Prüfung 11.10.2026, Stand `01db5e4`)

| Punkt | Ergebnis |
|---|---|
| 1. `git blame -w -M -C` über `lib/` | **52 von 8.520 Zeilen** noch QuizFlow-Autoren zugeordnet (vorher 2.763 von 9.462). Alle sind Flutter- bzw. Paket-Standard: Import-Zeilen (`shared_preferences`, `path_provider`, `flutter_tts`, `sqflite_common_ffi`), das Holen des Einstellungsspeichers, `Column`/`children`/`crossAxisAlignment`, `build`/`Scaffold`, `@override`, schließende Klammern, Leerzeilen. Einzige Ausnahme mit Namensbezug: `class TTS {` in `lib/utilities/tts.dart` (eigene Datei, Name aus dem Ursprung) – nicht schutzfähig, Umbenennen empfohlen (siehe unten) |
| 2. Ähnlichkeit gegen `upstream/main` | jscpd 4.0.5 über `lib/` beider Projekte: Schwelle 50 Tokens / 5 Zeilen → **0 Kopien zwischen den Projekten**; feine Schwelle 25 Tokens / 3 Zeilen → **0** (Funde nur innerhalb desselben Projekts) |
| 3. Struktur | Datenbank völlig anders (`liste`, `karte`, `teil`, `lernstand`, `stempel`, `stern`, `favorit`, `belohnung`, `runde` statt `Vocs`, `Words`, `Answers`, `Subsets`); Datei- und Klassenaufteilung neu (`lib/daten/`, deutsche Namen). Gleich sind nur `main.dart` (von Flutter vorgegeben) und `utilities/tts.dart` mit Klasse `TTS` und Methode `speech` (eigene Datei, Namen aus dem Ursprung) |
| Offener Punkt 2 (Normalisierung) | App und Server normalisieren gleich (NFC, Kleinschreibung, Rand weg, innen ein Leerzeichen, Satzzeichen bleiben); geprüft mit denselben Fällen. Server-Listen nehmen ihre Schlüssel aus dem Paket; die App bildet Schlüssel nur für eigene Listen ohne Server – ein Unterschied in Grenzfällen (z. B. Byte-Order-Mark) wirkt sich dort nicht aus. Feste Prüfwerte vom Server zum Übernehmen in `test/schluessel_test.dart`: „Was ist eine Karte?“ → `e3b94c32531b4f1b542281b8383b7936bc9db73528e8d2c669249e9eccc02592`, „Wo geht die Sonne auf?“ → `908b397c402dfdd9fdd29fbdca620ff0d03a0e589fa1ecc8f4dbdca2df27fbf1` |

**Noch zu tun (braucht Flutter, also auf Windows):** – *umgesetzt 11.10.2026, siehe Protokoll „C – Umsetzung“; offen bleibt Punkt 4 (erneute Messung, Codemagic-Build, `rewrite` nach `main`).*

1. `tts.dart` → z. B. `vorlesen.dart`, Klasse `TTS` → `Vorlesen`, `speech` →
   `sprechen` (letzte Namensgleichheit zum Ursprung).
2. Außerhalb von `lib/` (Abschnitt „Reste außerhalb von `lib/`“): `linux/`
   und `fastlane/` löschen, `README.QuizFlow.md` durch einen
   Ursprungs-Absatz ersetzen, alte `ic_launcher`-Symbole löschen,
   Android-Gerüst mit `flutter create --org de.mistit --project-name heftpilot`
   neu erzeugen (Namensraum `de.mistit.heftpilot` statt `jdm.apps.quizflow`,
   Startklasse nicht mehr unter `com/example/voclearner`) und die eigenen
   Einstellungen wieder eintragen (App-Kennung, Signatur, Berechtigungen,
   Symbol), `pubspec.yaml` neu schreiben (unbenutzte Pakete raus),
   `pubspec.lock` neu erzeugen.
3. Lizenz **Apache-2.0** (entschieden 11.10.2026, Konzept 11.5): `LICENSE`,
   README („Ursprung: QuizFlow“), „Über Heftpilot“ in den Einstellungen.
4. Danach `flutter analyze && flutter test`, `git blame` und jscpd erneut
   (Ergebnis hier nachtragen), Codemagic-Build, dann `rewrite` nach `main`.

## Prompt für Phase C (Abgleich)

> Du prüfst Heftpilot, Branch `rewrite`, nach Phase B eines
> Clean-Room-Rewrites (`docs/rewrite/README.md`, Abschnitt „Phase C –
> Abgleich“). Du darfst alles sehen: die Historie, QuizFlow als Remote
> `upstream` und die Beschreibungen. Arbeite die fünf Punkte von „Phase C –
> Abgleich“ ab:
> 1. `git blame -w -M -C` über `lib/`: Zeilen von QuizFlow-Autoren auflisten
>    und begründen (nur Flutter-Standardzeilen dürfen bleiben).
> 2. Ähnlichkeit gegen `upstream/main` mit einem Werkzeug zur Erkennung von
>    Code-Kopien (z. B. jscpd, Token-Vergleich); Schwelle und Ergebnis
>    eintragen.
> 3. Struktur vergleichen: Datei- und Klassenaufteilung, Namen,
>    Datenbankschema (`lib/daten/ablage.dart`) gegen QuizFlow;
>    Übereinstimmungen, die nicht durch Flutter oder die Fachlichkeit
>    erzwungen sind, nachbessern.
> 4. Außerhalb von `lib/` (Abschnitt „Reste außerhalb von `lib/`“):
>    Vorschlag umsetzen oder mit Michael abstimmen; dabei `pubspec.yaml`
>    neu schreiben (unbenutzte Pakete, Abschnitt „Offene Punkte nach
>    Phase B“) und `pubspec.lock` neu erzeugen.
> 5. Lizenz mit Michael wählen (Vorschlag Apache-2.0), `LICENSE`, README,
>    „Über Heftpilot“ anpassen; Ursprung QuizFlow bleibt genannt.
>
> Prüfe außerdem die „Entscheidungen in Phase B ohne Rückfrage“ und die
> „Offenen Punkte nach Phase B“ mit Michael. Tests: `flutter analyze &&
> flutter test` grün. Ergebnis als Protokollzeile Phase C ins README.
> Repo-Regeln wie in `CLAUDE.md` (veröffentlichungsfähig, Commits nur nach
> Michaels Ja).

## Prompt für Sitzung B

Vorbereitung durch Michael, bevor die Sitzung startet:

0. Klärungen K1–K23 und die offenen Entscheidungen oben beantworten und
   eintragen; Entscheidung 3 (Schlüssel im Paketformat) im Server umsetzen.
1. Auf `rewrite` die Dateien aus „Neu zu schreiben“ und „Entfällt“ in einem
   eigenen Commit löschen und pushen.
2. Frischen, flachen Klon nur dieses Stands anlegen, in einem **neuen
   Ordner außerhalb** der bisherigen Klone, z. B.
   `git clone --depth 1 --single-branch --branch rewrite <gitea>/michi/heftpilot.git heftpilot-phase-b`;
   ohne Remote auf QuizFlow; Autor per `git config` wie im Repo üblich.
3. Claude Code **in diesem Ordner** neu starten (neue Sitzung, nicht die von
   Phase A).

> Du arbeitest an Heftpilot (Flutter-Lern-App) in einem flachen Klon,
> Branch `rewrite`. Das ist **Phase B** eines dokumentierten
> Clean-Room-Rewrites: Mehrere Dateien wurden aus dem Arbeitsbaum gelöscht,
> weil sie aus einem fremden GPL-Projekt stammen. Du schreibst sie **neu,
> nur aus den Beschreibungen in `docs/rewrite/`**. Lies zuerst
> `docs/rewrite/README.md` (Regeln, Dateiliste, offene Entscheidungen), dann
> alle Beschreibungen, dann `CLAUDE.md` und die vorhandenen eigenen Dateien
> in `lib/` und `test/`.
>
> Regeln: kein Zugriff auf alte Stände oder das Ursprungsprojekt – kein
> `git log -p`, `git show`, `git blame`, kein Checkout älterer Commits, kein
> Remote auf das Ursprungsprojekt, keine Suche nach dessen Code im Netz.
> **Keine Dateien außerhalb dieses Ordners lesen** – insbesondere keinen
> anderen Heftpilot-Klon auf diesem Rechner. Fakten über alte Datei- und
> Datenformate stehen in `database.md` („Schnittstellen zum Einlesen“) und
> dürfen nur zum Einlesen verwendet werden.
> Alte Namen aus den eigenen Dateien (Aufrufe der alten Datenbank und
> Datenobjekte) nicht übernehmen: lege eigene Schnittstellen nach
> `datenbank.md` und `models.md` fest und passe die eigenen Dateien an.
> Unklares nicht raten, sondern Michael fragen; Antworten unter „Klärungen“
> eintragen. Die offenen Entscheidungen im README vor den betroffenen Teilen
> mit Michael klären. Wo eine Beschreibung „→ Klärung Kn“ sagt, gilt die
> Antwort unter „Klärungen (Antworten)“; fehlt sie, fragen.
>
> Reihenfolge: (1) Datenobjekte und neue lokale Datenbank mit stabilen
> Schlüsseln, Umstieg mit Neuanfang (`datenbank.md`, Abschnitt 4);
> (2) Rahmen, Start, Startseite, Kacheln; (3) Listen-Seite, Karteikarten,
> Schreiben, Ergebnis; (4) Einstellungen, Paket-ZIP laden, Antwort-Chips als
> Anzeige.
>
> Tests: nach jedem Schritt `flutter analyze && flutter test` grün. Neue
> Tests für die Datenbank, die Schlüssel-Normalisierung (dieselben Beispiele
> wie im Server-Format), Lernstand an stabilen Schlüsseln (beide Richtungen,
> Karte mit und ohne `id:`, Paket neu laden ohne Verlust, geänderte Frage mit
> gleicher `id:`) und den Neuanfang (alte Datei weg, Einstellungen bleiben). Vorhandene Tests an die neuen Schnittstellen anpassen, nicht
> abschwächen.
>
> Build: Am Ende baut Codemagic den Branch `rewrite` (Workflow „Ad hoc
> Familie“ für iOS, Android-APK) für einen Test auf einem Testgerät (frische
> Installation und Update über die alte Version), bevor ein Kind das Update
> bekommt. Versionsnummer
> und Start des Builds nur auf Michaels Ansage (`CLAUDE.md`, Abschnitt
> Build & Release); du bereitest vor und sagst, was zu prüfen ist.
>
> Repo-Regeln: veröffentlichungsfähig (keine Namen, keine Server-Adressen,
> keine Tokens). Commit-Autor „Michael Steigemann
> <6681516+buhao75@users.noreply.github.com>“, als Trailer nur
> `Co-Authored-By`. Vor jedem Commit Diff und Text zeigen; committen und
> pushen nur nach Michaels Ja. Am Ende eine Protokollzeile Phase B ins
> README (Datum, Sitzungs-ID, was gelesen und gebaut wurde), Stand je
> Beschreibung, offene Punkte und ein Prompt für Phase C (Abgleich).
