# Neue lokale Datenbank – Anforderungen

Grundlage für Phase B. Beschreibt, was die neue Datenbank leisten muss und
wie der Umstieg abläuft (neu anfangen, Abschnitt 4). Die heutige
Datenbank ist in [`database.md`](database.md) fachlich beschrieben.

## 1. Was heute wo liegt (fachlich)

| Was | Wo heute | Woran es hängt |
|---|---|---|
| Listen, Karten, Antworten, Teile | Datenbankdatei der App | fortlaufende Nummern (beim Neuladen neu) |
| **Lernstand je Karte** (Fach 0–5, zuletzt geübt) | Einstellungsspeicher, ein Eintrag mit allen Karten | **„Listentitel::Frage“** |
| Stempel (Kapitel, Stadt, Flagge, Datum) | Einstellungsspeicher | Kapitelname = Listentitel oder „Listentitel · Teil n“ |
| Belohnungen, Eltern-PIN | Einstellungsspeicher | Zahl der Stempel |
| Unterbrochene Schreib-Runde | Einstellungsspeicher, je Kapitel | Datenbanknummern der Karten |
| Paketversionen, neue Inhalte | Einstellungsspeicher | Paketkennung |
| Einstellungen (Design, Vorlesen, Stimmen, Lernhilfe, YouTube) | Einstellungsspeicher | – |

Lernstand und Stempel sind eigene Arbeit (Wortkasten, Reisepass) und
bleiben; nur ihr **Schlüssel** wechselt.

Die „Frage“ im heutigen Schlüssel ist die Frage, wie die App sie zeigt –
bei mehrdeutigen Vokabeln mit Hinweis in Klammern („sie (Mehrzahl)“).
Vokabeln stehen in **zwei** Listen („Englisch → Deutsch“ und „Deutsch →
Englisch“) und haben je Richtung einen eigenen Lernstand.

## 2. Stabile Schlüssel (neu)

Karten werden über die Schlüssel des Servers erkannt, nicht über Titel,
Fragetext oder Datenbanknummern:

- **Dokument:** Schlüssel des Dokuments im Klassen-Repo (Pfad unterhalb der
  Klasse, z. B. `geographie/2026-10-02-luftbilder-karten`).
- **Sachfach-Karte:** ihre `id:` aus der Abschrift; ohne `id:` der
  SHA-256 der normalisierten Frage (64 Hex-Zeichen – sieht nie wie eine
  `id:` aus). Eindeutig innerhalb des Dokuments.
- **Vokabel:** `fremd=deutsch`, beide Seiten **normalisiert wie der
  Vokabelschlüssel des Server-Formats (Paket `heftpilot_format`)**: Unicode NFC, Kleinschreibung,
  Leerraum am Rand weg, innen je ein Leerzeichen. So bleiben „sie = she“
  und „sie = they“ zwei Vokabeln. Eindeutig innerhalb der Vokabelseite
  (Dokument).
- **Richtung** (nur Vokabeln): hin (Fremdsprache → Deutsch) oder zurück.
- **Klasse:** Klassenordner, damit später mehrere Klassen auf einem Gerät
  nicht kollidieren.

Lernstand = (Klasse, Dokument, Schlüssel, Richtung) → Fach, zuletzt geübt.

Die Richtung ergibt sich heute aus dem Listentitel („<Fach> → Deutsch“ =
hin, „Deutsch → <Fach>“ = zurück). Im neuen Paketformat steht sie
**ausdrücklich je Karte** (nicht aus dem Titel ableiten – ein geänderter
Fachname darf den Lernstand nicht trennen).

**Voraussetzung:** Die Paketdateien müssen diese Schlüssel je Karte
mitliefern (Dokument, Schlüssel, bei Vokabeln die Richtung). Heute enthalten
sie nur Frage/Antwort. Das ist eine Format-Änderung in
`heftpilot_format` (Paketbau) und in der App gemeinsam; ältere App-Versionen
müssen die neuen Felder ignorieren.

Normalisierung muss in App und Server **gleich** sein → Test mit denselben
Beispielen auf beiden Seiten (Umlaute zusammengesetzt/zerlegt, doppelte
Leerzeichen, Großschreibung, Satzzeichen bleiben).

## 3. Anforderungen an die neue Datenbank

1. Listen, Karten, Antworten, Teile, Medien, Lücken/falsche Antworten und
   Arbeitsblätter wie heute (siehe `models.md`), dazu je Karte die stabilen
   Schlüssel aus Abschnitt 2.
2. **Paket ersetzen ohne Lernstand-Verlust:** Neuladen eines Pakets tauscht
   die Inhalte; der Lernstand hängt an den Schlüsseln und bleibt. Karten,
   die es nicht mehr gibt, behalten ihren Lernstand (falls sie
   zurückkommen), zählen aber nirgends mit.
3. Erst neue Inhalte vollständig übernehmen, dann alte entfernen (wie
   heute); Abbruch lässt den alten Stand stehen. Am besten in einer
   Transaktion.
4. Geänderte Frage mit gleicher `id:` → gleicher Lernstand. Geänderte Frage
   ohne `id:` → neue Karte (bewusst; deshalb vergibt `bauen.py --ids`
   Namen).
5. Lernstand gehört in die Datenbank (nicht mehr als ein großer Text im
   Einstellungsspeicher), ebenso Stempel; Einstellungen dürfen bleiben, wo
   sie sind.
6. Stempel bekommen zusätzlich zum Kapitelnamen (Anzeige) Dokument und
   ggf. Teil als Schlüssel, damit Umbenennen eines Titels einen Stempel
   nicht „vergisst“.
7. Unterbrochene Schreib-Runden über Schlüssel statt Datenbanknummern
   speichern.
8. Abfragen mit Parametern, jede Schreibaktion abwarten, keine
   Konsolen-Ausgaben, eine offene Verbindung. Läuft in den Tests auf dem
   Rechner (wie heute).
9. Ausbaustufen weiter versionieren; künftige Stufen ohne Datenverlust.
10. Die App speichert keine Daten über das Kind außer dem Lernstand auf dem
    Gerät (keine Namen, keine Konten).

## 4. Umstieg: neu anfangen (entschieden 11.10.2026)

Die neue Version **übernimmt keine Inhalte, keinen Lernstand und keine
Stempel** aus der alten Version – Michael hat entschieden, dass die Geräte
der Familie neu anfangen. Deshalb gibt es keine Zuordnung alt → neu und kein
Einlesen der alten Datenbank.

Beim ersten Start der neuen Version:

1. Alte Daten werden **nicht gelesen**: die alte Datenbankdatei und die
   alten Einträge für Lernstand, Stempel, Belohnungen und gemerkte
   Schreib-Runden. Die alte Datenbankdatei wird gelöscht, die übrigen alten
   Einträge dürfen liegen bleiben oder gelöscht werden.
2. **Erhalten bleiben die Einstellungen**, die in eigenen Dateien gelesen
   werden (Vorlesen, Stimmen, Lernhilfe, YouTube-Erlaubnis, Inhalte-Server
   mit Zugang, Eltern-PIN), dazu die Design-Wahl (Speicherort:
   `database.md`, Schnittstellen).
3. Die Inhalte werden vom Inhalte-Server neu geladen (wie nach einer
   Neuinstallation). Eigene Listen lädt man von Hand neu.
4. Lernstand und Stempel beginnen leer und hängen von Anfang an an den
   stabilen Schlüsseln (Abschnitt 2); eigene Listen ohne Server-Schlüssel
   werden über Listentitel und Frage erkannt.

Testen vor dem Ausrollen: frische Installation und Update über die alte
Version auf einem Testgerät – beide starten leer, Einstellungen und
Inhalte-Server bleiben, Inhalte laden, Lernstand und Stempel werden neu
gesammelt.
