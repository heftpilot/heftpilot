# Wochenplan

Ein Moderator legt auf dem Server einen Wochenplan fest: Themen und Einträge
in fester Reihenfolge, bis zu einem Datum. Der Server liefert ihn im Katalog
wie eine Hervorhebung (`hervorgehoben`), die Kennung beginnt aber mit `p-`
statt `h-`. Die App zeigt ihn nicht als Anlass (nicht in „Heute dran“, nicht
als Kasten), sondern nutzt ihn für „Los geht's“.

## Verhalten

- **Reihenfolge:** erst die Themen des Plans (jeweils die Listen des Themas
  in der Reihenfolge der Kacheln), dann die einzelnen Einträge. Mehrere Pläne:
  der mit dem früheren Ende zuerst. Danach der eigene Plan der Eltern.
- **Geübt:** eine Liste gilt als geübt, wenn eine Runde der Liste mit 75 %
  richtig geschafft wurde (wie beim Puzzleteil). Das merkt sich nur das Gerät
  (`plan_geuebt`, je Plan und Liste). Ein neuer Plan beginnt von vorn.
- **Welche Liste als Nächste:** „Los geht's“ nimmt nicht stur die nächste
  Zeile, sondern von den noch nicht geübten Listen die mit dem höchsten Wert:
  Gewicht des Fachs (Stunden pro Woche aus dem Stundenplan, vom Server als
  `gewichte` am Plan; doppelt, wenn in den nächsten 7 Tagen ein Anlass/Test
  dieses Fachs endet) abzüglich des Anteils, den das Fach diese Woche schon
  hatte (so wechseln sich die Fächer ab), mal dem Bedarf des Kindes (Anteil
  der Karten der Liste, die noch nicht sicher oder fällig sind; nur aus dem
  Wortkasten auf dem Gerät). Bei Gleichstand gilt die Reihenfolge des Plans.
  Ohne Gewichte zählen alle Fächer gleich. Nichts davon geht an den Server.
- **„Los geht's“:** erst ein Anlass (Schulaufgabe) aus „Heute dran“, dann die
  erste nicht geübte Liste des Plans, dann die erste Zeile von „Heute dran“,
  dann die erste Liste mit offenem Stempel. Nicht geübte Einträge bleiben
  vorn, bis sie geübt sind.
- **Nachfrist:** Ein Plan nach seinem Ende leitet „Los geht's“ noch 7 Tage
  weiter, wenn kein neuer Plan läuft und noch etwas nicht geübt ist
  („Plan der letzten Woche“). Danach greift „Heute dran“ von selbst. Der
  Server hält den Plan dafür 7 Tage länger im Katalog; alte Apps blenden ihn
  nach dem Datum aus und zeigen ihn bis dahin wie einen Anlass.
- **Startseite:** unter „Los geht's“ steht „Wochenplan: 2 von 5 geübt“ bzw.
  „Wochenplan geschafft ✅“.
- **Eigener Plan:** im Eltern-Bereich unter „Üben“ → „Eigener Wochenplan“
  wählen die Eltern Listen in der Reihenfolge des Anhakens
  (`plan_eigen`, nur auf dem Gerät). Er folgt dem Plan der Klasse.

Pflege auf dem Server: Seite „Hervorheben“ (Haken „Wochenplan“) und die
MCP-Werkzeuge `hervorhebungen`, `hervorhebung_setzen`,
`hervorhebung_entfernen`.

## Seite „Wochenplan“

Die Zeile unter „Los geht's“ („Wochenplan: 2 von 5 geübt“) ist antippbar und
öffnet eine Auswahlseite: die Listen des Plans in seiner Reihenfolge, geübte
mit Haken, die nächste als „Als Nächstes“, dazu das Enddatum. Ein Tipp auf
eine Zeile öffnet die Liste. Beim Plan der letzten Woche heißt die Seite
entsprechend.

Jede Zeile hat eines von drei Zeichen: Haken (geübt, Runde mit 75 %), Sanduhr
(begonnen: mindestens eine Karte der Liste wurde schon geübt, dazu „Begonnen:
5 von 12 Karten geübt, 3 sicher“), leerer Kreis (noch nicht begonnen). Die
nächste Liste steht als „Als Nächstes“ im Text. Der Stand kommt aus dem
Wortkasten auf dem Gerät.

## Fortschritt hängt an der Woche

Was geübt wurde, steht als „<Woche>|<Listenschlüssel>“ in den Einstellungen des
Geräts. Die Woche ist der Montag der Woche, in der der Plan endet (`bis`),
beim eigenen Plan der Eltern der Montag von heute. Wird ein Plan gelöscht und
in derselben Woche mit neuer Id angelegt, bleibt der Fortschritt. Zwei Pläne
derselben Woche teilen ihn; ein Plan der nächsten Woche beginnt bei 0. Alte
Einträge „<Plan-Id>|<Schlüssel>“ werden beim Laden umgerechnet, solange der Plan
bekannt ist; die des eigenen Plans zählen für diese Woche; sonst verfallen sie.

Rechts in jeder Zeile der Wochenplan-Seite steht der Stern „Oben anheften“, wie
auf den Kacheln der Startseite: er heftet die Liste oben an oder löst sie
wieder; der Tipp auf die Zeile selbst öffnet die Liste.

## Eltern zuerst, Herkunft sichtbar

Die Listen des eigenen Plans der Eltern stehen **vor** dem Plan der Klasse. Eine
Liste, die in beiden steht, kommt nur einmal vor, als Zeile der Eltern (sie gilt
als geübt, wenn sie in einem von beiden geübt wurde). Jede Zeile der
Wochenplan-Seite nennt ihre Herkunft: „Eltern“ oder „Klasse“. Die Gewichte der
Fächer kommen auch bei einer Zeile der Eltern vom Plan der Klasse.

## In beiden Darstellungen

Die Zeile „Wochenplan: n von m geübt ›“ steht in der verspielten Darstellung
unter „Los geht's“ (auf dem Tablet in der kompakten Kopfzeile unter „Hallo
Pilot!“) und in der sachlichen Darstellung unter „Heftpilot · n Stempel“ und
dem Tagesziel, in der Textfarbe der Seite. Der Knopf „Weiterlernen“ der
sachlichen Darstellung startet wie „Los geht's“ die Runde der nächsten Liste
des Plans. Ohne Plan steht nichts da.
