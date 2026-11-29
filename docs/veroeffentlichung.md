# Heftpilot veröffentlichen

Stand 04.10.2026. Überlegungen, ob und wie Heftpilot über die eigene Familie
hinaus angeboten wird – je Klasse und je Schule, kostenlos, finanziert über
freiwillige Beiträge per PayPal. Keine Rechts- oder Steuerberatung; Punkte
mit ⚖️ vor dem Start fachlich klären.

## Was Heftpilot besonders macht

Die einzelnen Bausteine gibt es anderswo schon – die **Kombination** nicht:

- **Inhalte aus den Heften der eigenen Klasse**, von Eltern gemeinsam
  abgeschrieben und geprüft, je Schuljahr, Jahrgang und Klasse
  (Repo `heftpilot-inhalte`: Markdown + Prüfung + Import).
- **Offline, ohne Konto, ohne Datenübertragung**, ohne Werbung.
- **Lernhilfe beim Lesen und Schreiben**: Bedeutung und Schreibweise getrennt,
  Toleranz nur bei längeren Wörtern, Vergleich Buchstabe für Buchstabe,
  Vorlesen und Buchstabieren, gut lesbare Schrift, kein Zeitdruck.
- **Belohnungen von den Eltern** (Reisepass mit Stempeln, Eltern-Bereich).
- Kopfrechnen nach bayerischem LehrplanPLUS (4./5. Klasse).

## Was es schon gibt (Recherche 04.10.2026)

| Angebot | Ähnlich | Anders |
|---|---|---|
| [phase6](https://www.phase-6.de/classic/teacher.html) | Vokabeltrainer, digitale Klasse, [Schullizenz](https://www.phase-6.de/schullizenzen/) | Inhalte vom Verlag/der Lehrkraft, Konto |
| [cabuu](https://www.cabuu.app/en/vokabeln-lernen-bei-lrs) | Vokabellisten einscannen, wirbt mit LRS | keine gemeinsame Pflege durch die Klasse, kostenpflichtig |
| [Knowunity](https://knowunity.de/about/knowunity-ai) | Mitschriften teilen, KI-Karteikarten | öffentlich und überregional, Konto, eher ältere Schüler |
| Anki + [CrowdAnki](https://github.com/Stvad/CrowdAnki) | Decks gemeinsam per Git pflegen | für Erwachsene, keine LRS-Hilfe, keine Klassenstruktur |
| Quizlet, StudySmarter u. a. | Sets teilen, Foto → Karten | Konto, Cloud; Quizlet für Schulen [datenschutzkritisch](https://datenschutz-schule.info/tag/quizlet/) |
| [ANTON](https://lernmarktplatz.de/products/anton-die-kostenlose-schul-app) | kostenlos, Kopfrechnen nach Lehrplan | Inhalte vom Anbieter |
| [ByCS/mebis](https://www.bycs.de/bestandteile/lernen-mit-der-bycs/index.html) | Bayerns Lernplattform | über Lehrkräfte, nicht über Eltern |
| „Heftheld“ (aiti garage) | „Vom Foto zum Wissen“, Texterkennung, KI | KI-Zusammenfassung statt geprüfter Abschrift; noch nicht im App Store |
| LRS-Apps ([Lernserver](https://www.lernserver.de/), Tintenklex, GoLexic) | Förderung bei LRS | Diagnose bzw. allgemeine Rechtschreibung, nicht die eigenen Vokabeln |

Starke Konkurrenz bei: Wiederholung nach Lernabständen (phase6, Anki),
Foto → KI → Karten (cabuu, Knowunity), Kopfrechnen (ANTON).

## Wege zu den Geräten

| Plattform | Weg | Bemerkung |
|---|---|---|
| Android | APK zum Herunterladen, F-Droid, Google Play | Play einmalig 25 $; signierter Keystore nötig |
| iOS | TestFlight (ab 13 Jahren), Ad hoc (registrierte Geräte, max. 100/Jahr) | siehe [`verteilung.md`](verteilung.md) |
| iOS App Store | möglich | Quelltext seit dem Neuschreiben (docs/rewrite/) eigene Arbeit unter Apache-2.0, kein QuizFlow-Code mehr (Prüfung Phase C) |

Für eine Klasse mit vielen iPhones reicht Ad hoc (100 Geräte) gerade so;
für mehrere Klassen braucht es den App Store.

## Schule, Datenschutz, Urheberrecht (Hinweise)

- **Privat durch Eltern** organisiert ist etwas anderes als **Einsatz im
  Unterricht**. Setzt eine Lehrkraft die App ein, gelten die Regeln der
  Schule ([KM Bayern](https://www.km.bayern.de/recht/datenschutz-an-schulen));
  ohne Konto und offline ist dafür ein großer Vorteil.
- **Inhalte-Repo:** enthält Namen der Beitragenden (Git); eingereichte Fotos
  nicht ins Repo; Medienserver ohne Zugriffsprotokolle betreiben.
- ⚖️ **Urheberrecht:** Tafelbilder und Hefteinträge können Werke der
  Lehrkraft sein; die Unterrichts-Ausnahme (§ 60a UrhG) gilt nicht für
  Eltern ([Überblick](https://www.ratgeberrecht.eu/aktuell/urheberrecht-fuer-lehrkraefte/)).
  Deshalb: Inhalte-Repo **privat je Klasse**, die **Lehrkraft fragen**,
  keine Verlagstexte/-bilder, Beitragsbedingungen
  im Inhalte-Repo. Die App selbst (dieses Repo) enthält keine Schulinhalte
  und kann öffentlich sein.
- Mit Veröffentlichung: **Datenschutzerklärung** (für TestFlight extern und
  App Store ohnehin Pflicht) und **Impressum** auf der Projektseite.

## Finanzierung: freiwillige Beiträge per PayPal

Heftpilot bleibt **kostenlos und ohne Werbung**. Wer möchte, unterstützt die
Entwicklung freiwillig.

- **Wo der Link steht:** auf der Projektseite und in der README (bei einem
  öffentlichen GitHub-Repo zusätzlich `.github/FUNDING.yml` mit dem
  PayPal-Link → Knopf „Sponsor“). **Nicht in der App:** Apple erlaubt
  Spendenaufrufe in Apps nur anerkannten gemeinnützigen Organisationen
  (App Review Guidelines 3.2.1 und 3.1.1) – das gilt auch für TestFlight
  mit externer Prüfung; Google Play hat ähnliche Zahlungsregeln. In der App
  höchstens „Über Heftpilot“ mit Link zur Projektseite (ohne Zahlungsaufruf)
  – ⚖️ vorher gegen die aktuellen Richtlinien prüfen.
- **Wortwahl:** „Unterstützen“ bzw. „freiwilliger Beitrag“, nicht
  „Spende“ – eine Spende im steuerlichen Sinn gibt es nur an gemeinnützige
  Organisationen; Beitragende bekommen keine Spendenquittung.
- **PayPal:** ein PayPal-Geschäftskonto mit eigenem PayPal.Me-Link oder
  „Bezahlen“-Knopf. Nicht über „Freunde und Familie“ – das ist für
  Zahlungen an ein Angebot nicht vorgesehen und verstößt gegen die
  PayPal-Bedingungen.
- ⚖️ **Steuer:** regelmäßige Beiträge sind Einnahmen (z. B. über die eigene
  Firma/Einzelunternehmung); Behandlung mit dem Steuerberater klären
  (Betriebseinnahme, Umsatzsteuer/Kleinunternehmer).
- **Transparenz:** auf der Projektseite kurz, wofür das Geld ist (Apple-
  Entwicklerkonto 99 $/Jahr, Server, Zeit), optional einmal im Jahr eine
  Übersicht.

## Kosten und Aufwand

| Posten | Kosten |
|---|---|
| Apple Developer Program | 99 $/Jahr |
| Google Play (optional) | einmalig 25 $ |
| Server (Medien, Projektseite) | vorhanden (Raspberry Pi) |
| Codemagic | kostenloses Kontingent, bei vielen Builds kostenpflichtig |
| Zeit | Pflege der App, Prüfen der Beiträge je Klasse, Fragen von Eltern |

## Schritte, wenn es losgehen soll

1. Mit der Klassenleitung sprechen (Inhalte aus dem Unterricht, Einverständnis).
2. App-Store-Eintrag vorbereiten (Lizenz geklärt: Apache-2.0, eigener
   Quelltext).
3. Projektseite mit Impressum, Datenschutzerklärung, Anleitung für Eltern
   und Unterstützen-Link (PayPal).
4. Dieses Repo öffentlich stellen (Regel in [`CLAUDE.md`](../CLAUDE.md):
   keine persönlichen Daten), `FUNDING.yml` anlegen.
5. Erst eine Klasse, dann weitere – je Klasse ein privates Inhalte-Repo.
6. ⚖️ Steuerliche Behandlung der Beiträge klären.
