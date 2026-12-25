## ADDED Requirements

### Requirement: Pause eintragen

Der Nutzer SHALL für seinen Rhythmus in jedem Modus Pausen mit erstem und letztem Tag eintragen, ändern und löschen können, auch rückwirkend und im Voraus. Eine Pause MUST 1 bis 366 Tage lang sein und höchstens 366 Tage vor oder nach heute beginnen. Überlappende oder direkt anschließende Pausen MUST eine werden. Gainer MUST NOT nach einem Grund fragen oder einen speichern.

#### Scenario: Pause für eine Woche
- **GIVEN** heute ist Freitag, der 25. Dezember, und der Rhythmus hat keine Pause
- **WHEN** der Nutzer „Pause eintragen…“ wählt
- **THEN** schlägt das Sheet den 25. bis 31. Dezember vor, nennt „7 Tage“ und fragt nach keinem Grund

#### Scenario: Pausen schließen aneinander an
- **GIVEN** eine Pause vom 1. bis 7. Juni
- **WHEN** der Nutzer eine Pause vom 8. bis 10. Juni sichert
- **THEN** gibt es eine Pause vom 1. bis 10. Juni

#### Scenario: Von liegt nach Bis
- **GIVEN** das Sheet mit einer Pause vom 1. bis 7. Juni
- **WHEN** der Nutzer „Von“ auf den 10. Juni setzt
- **THEN** steht „Bis“ auf dem 16. Juni

### Requirement: Wirkung einer Pause

An Pausentagen MUST ein sonst geplantes oder verpasstes Training entfallen, auch ein hierher verschobenes. Erledigte, ersetzte, verschobene und übersprungene Trainings bleiben. Der Rhythmus und „als Nächstes dran“ MUST sich durch eine Pause nicht verschieben; ohne sie MUST wieder alles wie vorher gelten. Auf Pausentage MUST sich kein Training verschieben oder nachholen lassen.

#### Scenario: Feste Tage
- **GIVEN** feste Tage mit Mo Push und Mi Pull, Push am Montag ist verpasst und heute ist Dienstag
- **WHEN** der Nutzer eine Pause von Montag bis Sonntag einträgt
- **THEN** ist am Montag nichts verpasst und am Mittwoch nichts geplant, und nach dem Löschen der Pause gilt beides wieder

#### Scenario: Zyklus läuft weiter
- **GIVEN** der Zyklus `Push · Pull · Ruhe`, und am Tag nach einer dreitägigen Pause ist Push vorgesehen
- **WHEN** der Nutzer die Pause um einen Tag kürzt
- **THEN** bleibt der Plan aller anderen Tage gleich

#### Scenario: Ziel in der Pause
- **GIVEN** heute ist Push geplant, und morgen beginnt eine Pause
- **WHEN** der Nutzer „Verschieben…“ öffnet
- **THEN** fehlen morgen und übermorgen als Ziel für „Nur dieses“

### Requirement: Pause auf der Heute-Karte

An einem Pausentag ohne laufendes und ohne heute abgeschlossenes Training SHALL die Heute-Karte in Trainings-Tab und Übersicht ruhig „Pause“ mit dem letzten Tag („Bis So., 3. Jan.“, am letzten Tag „Bis heute“) und dem nächsten Training zeigen, ohne Starttaste. Ihr Menü „…“ MUST „Pause ändern…“ und „Pause beenden“ bieten. „Pause beenden“ MUST sie gestern enden lassen und eine heute begonnene löschen.

#### Scenario: Pause in der Reihenfolge
- **GIVEN** die Reihenfolge A, B, C mit B als Nächstes und eine Pause bis Sonntag, den 3. Januar
- **WHEN** der Nutzer die Übersicht öffnet
- **THEN** zeigt die Karte „Pause“ und „Bis So., 3. Jan. · Danach: B“ ohne Starttaste

#### Scenario: Pause beenden
- **GIVEN** eine Pause von gestern bis übermorgen
- **WHEN** der Nutzer „Pause beenden“ wählt
- **THEN** endet sie gestern, und die Karte zeigt sofort das Training von heute

#### Scenario: Trotz Pause trainiert
- **GIVEN** heute ist Pause
- **WHEN** der Nutzer ein Training aus der Planliste startet und beendet
- **THEN** zeigt die Karte es wie sonst als erledigt

### Requirement: Pausen verwalten

Der Editor eines gespeicherten Rhythmus SHALL die Zeile „Pausen“ zeigen. Sie öffnet eine Liste aller Pausen, neueste zuerst, mit Zeitraum, Dauer und „läuft“ oder „geplant“. Antippen öffnet die Pause, Wischen löscht sie nach Rückfrage. Änderungen MUST sofort gelten, unabhängig vom ungesicherten Entwurf des Editors. Die Liste MUST nennen, dass Trainings und die Erinnerung daran entfallen, die Tage ohne Training als Ruhetage zählen und die Wochenserie bleibt.

#### Scenario: Pause neben offenem Entwurf
- **GIVEN** der Editor mit geänderter, nicht gesicherter Planreihenfolge
- **WHEN** der Nutzer eine Pause sichert und den Editor ohne „Sichern“ schließt
- **THEN** ist die Pause gespeichert und die Planreihenfolge unverändert

#### Scenario: Speichern scheitert
- **GIVEN** das Sheet „Pause eintragen“
- **WHEN** das Speichern scheitert
- **THEN** zeigt es einen Fehlertext, und der gewählte Zeitraum bleibt stehen

### Requirement: Wochenserie

Die Wochenserie MUST die Wochen (Montag bis Sonntag) zählen, die ihr Wochenziel erreicht haben, rückwärts bis zur ersten verfehlten Woche. Eine Woche unter dem Ziel mit mindestens einem Pausentag und eine Woche ohne Ziel zählen nicht und beenden die Serie nicht; ebenso die laufende Woche, solange ihr Ziel offen ist. Die Serie MUST immer aus Trainings, Zielen und Pausen gerechnet und nie gespeichert werden.

#### Scenario: Sechs Wochen
- **GIVEN** das Wochenziel 3, sechs Vorwochen mit je 3 Trainingstagen, davor eine mit 2, und diese Woche 1 Trainingstag
- **WHEN** die Serie berechnet wird
- **THEN** ist sie 6, und mit dem dritten Trainingstag dieser Woche 7

#### Scenario: Woche mit Pause
- **GIVEN** das Wochenziel 3 und eine Vorwoche mit 2 Trainingstagen zwischen erreichten Wochen
- **WHEN** der Nutzer nachträglich einen Tag dieser Woche als Pause einträgt
- **THEN** läuft die Serie über diese Woche weiter, ohne sie zu zählen; mit 3 Trainingstagen zählt sie trotz Pause

#### Scenario: Training nachgetragen
- **GIVEN** eine verfehlte Vorwoche mit 2 von 3 Trainingstagen
- **WHEN** ein drittes Training dieser Woche nachgetragen wird
- **THEN** zählt sie sofort, und nach dem Löschen des Trainings nicht mehr

### Requirement: Wochenserie anzeigen

Ab 2 Wochen SHALL die Heute-Karte einer Reihenfolge mit Wochenziel „Wochenziel <n> Wochen in Folge erreicht“ zeigen, auch in einer Pause, und VoiceOver MUST denselben Text als eigenes Element lesen. Darunter, ohne Wochenziel und in anderen Modi MUST die Zeile fehlen. Gainer MUST NOT vor dem Ende der Serie warnen, sie mit anderen vergleichen oder dafür Abzeichen vergeben.

#### Scenario: Serie auf der Karte
- **GIVEN** eine Serie von 6 Wochen und diese Woche 2 von 3 Trainingstagen
- **WHEN** der Nutzer den Trainings-Tab öffnet
- **THEN** steht unter „Diese Woche: 2 von 3 Trainingstagen“ die Zeile „Wochenziel 6 Wochen in Folge erreicht“

#### Scenario: Serie gerissen
- **GIVEN** in der Vorwoche wurde das Ziel ohne Pause verfehlt
- **WHEN** der Nutzer die Übersicht öffnet
- **THEN** fehlt die Zeile, und kein Text erwähnt das Ende der Serie

### Requirement: Wochenziel vergangener Wochen

Jede Woche MUST an dem Wochenziel gemessen werden, das an ihrem Ende galt; eine Änderung gilt ab der laufenden Woche. Wochen, in denen das Ziel aus war oder ein anderer Modus galt, haben kein Ziel. Das erste Wochenziel überhaupt MUST auch für alle Wochen davor gelten, in der Fassung am Ende seiner ersten Woche. Pausen und frühere Ziele MUST eine Änderung des Rhythmus überstehen und mit seinem Löschen entfallen, worauf die Rückfrage hinweist.

#### Scenario: Ziel erhöht
- **GIVEN** das Wochenziel 2 und vier Vorwochen mit je 2 Trainingstagen
- **WHEN** der Nutzer das Wochenziel auf 4 setzt
- **THEN** bleibt die Serie 4, und erst diese Woche wird an 4 gemessen

#### Scenario: Erstes Ziel korrigiert
- **GIVEN** acht Vorwochen mit je 3 Trainingstagen und noch nie ein Wochenziel
- **WHEN** der Nutzer das Wochenziel auf 5 und in derselben Woche auf 3 setzt
- **THEN** ist die Serie 8, wie wenn er gleich 3 gesetzt hätte

#### Scenario: Zwischenzeitlich feste Tage
- **GIVEN** eine Serie von 5 Wochen in der Reihenfolge, danach drei Wochen mit festen Tagen
- **WHEN** der Nutzer wieder eine Reihenfolge mit Wochenziel sichert
- **THEN** ist die Serie weiter 5

### Requirement: Gleiche Wochenserie in App und Server

App und Server MUST für jeden Fall von `contracts/fixtures/week-streak.json` dieselbe Serie, dieselben Wochenziele nach einer Änderung und dieselben zusammengefassten Pausen liefern. Pausentage der Vorschau prüft `contracts/fixtures/training-schedule.json`.

#### Scenario: Fixture der Wochenserie
- **GIVEN** die Fixture `week-streak.json`
- **WHEN** die Tests der App und des Servers sie berechnen
- **THEN** ergeben beide dieselben Werte

## MODIFIED Requirements

### Requirement: Gültig ab

Jede Änderung an Modus oder Slots MUST das Gültig-ab-Datum auf den heutigen lokalen Tag setzen und alle Verschiebungen und Ausnahmen verwerfen. Pausen bleiben.

#### Scenario: Rhythmus geändert
- **GIVEN** gestern war Push geplant und wurde verpasst, morgen wurde übersprungen
- **WHEN** der Nutzer heute die Slots ändert und speichert
- **THEN** zeigt gestern kein verpasstes Training und morgen gilt der neue Rhythmus ohne Überspringen

### Requirement: Rhythmus verschieben

Im Modus Zyklus SHALL der Nutzer ein geplantes Training von heute oder einem späteren Tag um 1 oder 2 Tage verschieben können, sodass dieses und alle folgenden Trainings entsprechend später liegen. Die frei werdenden Tage MUST „Rhythmus verschoben“ heißen und sind keine Pause. Im Modus Feste Tage MUST diese Aktion fehlen.

#### Scenario: Um einen Tag verschieben
- **GIVEN** der Zyklus `Push · Pull · Beine · Ruhe`, heute ist Push geplant
- **WHEN** der Nutzer „Rhythmus verschieben → 1 Tag“ wählt
- **THEN** ist heute frei mit „Rhythmus verschoben“, morgen Push, übermorgen Pull, danach Beine und dann ein Ruhetag

### Requirement: Verpasste Trainings

Ein geplantes Training an einem vergangenen Tag ab dem Gültig-ab-Datum MUST als „verpasst“ gelten, wenn an diesem Tag kein Training beendet wurde und er in keiner Pause liegt. Hat der Nutzer stattdessen ein anderes Training beendet, MUST der Tag „Stattdessen: <Titel>“ zeigen und nicht als verpasst gelten.

#### Scenario: Anderes Training statt Plan
- **GIVEN** gestern war Push geplant
- **WHEN** der Nutzer gestern ein Training „Beine“ beendet hat
- **THEN** zeigt gestern „Stattdessen: Beine“ und keine Markierung für verpasst

### Requirement: Verpasstes nachholen

Für ein verpasstes Training, das höchstens 7 Tage zurückliegt, SHALL außerhalb einer Pause der Nutzer „Heute nachholen“ wählen können; das verschiebt nur dieses Training auf heute. Im Modus Zyklus SHALL zusätzlich „Ab heute weiter“ angeboten werden; das verschiebt den Rhythmus ab dem verpassten Tag, sodass das Training heute liegt.

#### Scenario: Nachholen bei festen Tagen
- **GIVEN** feste Tage mit Mo Push, heute ist Mittwoch und am Montag wurde nichts trainiert
- **WHEN** der Nutzer bei Montag „Heute nachholen“ wählt
- **THEN** zeigt Montag „Verschoben auf Mi“ und heute ist zusätzlich Push geplant

#### Scenario: Ab heute weiter im Zyklus
- **GIVEN** der Zyklus `Push · Pull · Beine · Ruhe`, vorgestern war Push geplant und wurde verpasst
- **WHEN** der Nutzer bei vorgestern „Ab heute weiter“ wählt
- **THEN** ist heute Push, morgen Pull geplant und die beiden Tage davor sind frei

#### Scenario: Zu alt zum Nachholen
- **GIVEN** ein verpasstes Training vor 9 Tagen
- **WHEN** der Nutzer den Tag öffnet
- **THEN** wird es als verpasst angezeigt, aber ohne Aktion zum Nachholen

### Requirement: Heutiges Training im Trainings-Tab

Der Trainings-Tab (Pläne) und die Übersicht SHALL eine Karte für heute zeigen:
- Offenes Training: im Trainings-Tab das Jetzt-Panel mit Kicker „HEUTE“, Plannamen, bis zu drei Übungen des Plans und „Starten“.
- Erledigt: „Heute erledigt: <Plan>“.
- Ruhetag oder verschoben: „Ruhetag“ mit dem nächsten Training und dessen Tag.
- Ohne Rhythmus: „Rhythmus einrichten“.

Die Übungen MUST wie in der Übersicht ermittelt werden; „Starten“ MUST wie aus der Planliste starten.

#### Scenario: Ruhetag
- **GIVEN** heute ist Ruhetag und Donnerstag ist Pull geplant
- **WHEN** der Nutzer den Trainings-Tab öffnet
- **THEN** zeigt die Karte „Ruhetag · Nächstes: Pull am Do“

#### Scenario: Übungen in der Heute-Karte
- **GIVEN** heute ist Push mit Kniebeuge, Bankdrücken, noch einmal Kniebeuge und einer gelöschten Übung geplant
- **WHEN** der Nutzer im Trainings-Tab die Pläne oder das Tagebuch öffnet
- **THEN** nennt die Karte „Kniebeuge · Bankdrücken“ in Planreihenfolge, ohne Doppelte und ohne die unbekannte Übung

### Requirement: Überspringen und als Nächstes festlegen

In der Reihenfolge SHALL die Heute-Karte neben „Pause eintragen…“ genau die Tagesaktionen „Überspringen“ und „Als Nächstes festlegen“ anbieten. „Überspringen“ MUST den nächsten aktiven Plan nach dem fälligen festlegen, „Als Nächstes festlegen“ einen gewählten aktiven Plan der Liste. Im Pull-down-Menü der Taste „…“ wirken beide ohne weiteres Sheet. Beide werden wie jede Rhythmusänderung offline gespeichert und synchronisiert.

#### Scenario: Überspringen
- **GIVEN** die Reihenfolge A, B, C und B ist als Nächstes dran
- **WHEN** der Nutzer auf der Heute-Karte „…“ tippt und „Überspringen“ wählt
- **THEN** nennt der Untertitel vorher „Danach: C“, die Karte zeigt sofort „Als Nächstes: C“, und nach dem Sync zeigt ein anderes Gerät ebenfalls C

#### Scenario: Festlegen im Menü
- **GIVEN** die Reihenfolge A, B, C und B ist als Nächstes dran
- **WHEN** der Nutzer auf der Heute-Karte „…“ tippt
- **THEN** zeigt das Menü unter der Überschrift „Als Nächstes festlegen“ A, B und C mit Haken bei B, keine Aktion „Verschieben“ oder „Nachholen“, und die Wahl von A wirkt sofort

#### Scenario: Kontext-Sheet
- **GIVEN** die Reihenfolge A, B, C und B ist als Nächstes dran
- **WHEN** der Nutzer die Heute-Karte lange drückt oder die VoiceOver-Aktion „Tagesaktionen“ wählt
- **THEN** öffnet sich das Kontext-Sheet mit „Überspringen“ und „Als Nächstes festlegen…“, das wie „Verschieben…“ zur Auswahl der Pläne mit Haken bei B führt

#### Scenario: Festlegung abgelöst
- **GIVEN** die Reihenfolge A, B, C und der Nutzer hat C als Nächstes festgelegt
- **WHEN** er danach ein Training aus B beendet
- **THEN** ist C als Nächstes dran, weil C auf B folgt

### Requirement: Tagesaktionen der Heute-Karte

Gibt es für heute Tagesaktionen, SHALL die Karte in Trainings-Tab und Übersicht oben rechts die Werkzeugtaste „…“ (VoiceOver „Tagesaktionen“) zeigen. Sie MUST direkt an der Taste ein Pull-down-Menü mit den zulässigen Aktionen öffnen, Hinweise als Untertitel, und die gewählte Aktion ohne weiteres Sheet ausführen; „Verschieben…“ führt zur Tagauswahl. Langes Drücken und die VoiceOver-Aktion „Tagesaktionen“ öffnen das Kontext-Sheet.

#### Scenario: Tagesaktionen über den Knopf
- **GIVEN** heute ist Push geplant und noch offen
- **WHEN** der Nutzer auf der Heute-Karte „…“ tippt und „Überspringen“ wählt
- **THEN** öffnet sich kein Sheet mit Titel, und die Karte zeigt „Push: Übersprungen“

#### Scenario: Mehrere Trainings heute
- **GIVEN** heute sind Push und das von gestern verschobene Pull geplant
- **WHEN** der Nutzer auf der Heute-Karte „…“ tippt
- **THEN** nennt das Menü die Einträge mit ihrem Training, etwa „Push: Überspringen“ und „Pull: Überspringen“

#### Scenario: Langes Drücken
- **GIVEN** heute ist Push geplant und noch offen
- **WHEN** der Nutzer die Heute-Karte lange drückt
- **THEN** öffnet sich das Kontext-Sheet mit den Tagesaktionen

#### Scenario: Pause aus dem Menü
- **GIVEN** heute ist Push geplant und noch offen
- **WHEN** der Nutzer auf der Heute-Karte „…“ tippt
- **THEN** steht nach den Aktionen für Push der Eintrag „Pause eintragen…“, der das Sheet für die Pause öffnet

### Requirement: Wochenziel

Mit Wochenziel SHALL die Heute-Karte, sofern sie keine Pause zeigt, die Zeile „Diese Woche: <n> von <Ziel> Trainingstagen“ (bei Ziel 1 „Trainingstag“) zeigen, ab Erreichen mit Haken, und VoiceOver MUST denselben Text lesen. <n> MUST die lokalen Tage der laufenden Woche von Montag bis Sonntag zählen, an denen mindestens ein Krafttraining beendet wurde, aus beliebigem oder ohne Plan; mehrere Trainings an einem Tag zählen einmal, Cardio zählt nicht. Ohne Wochenziel MUST die Zeile fehlen.

#### Scenario: Fortschritt
- **GIVEN** das Wochenziel 3 und in dieser Woche je ein Training am Montag und zwei am Mittwoch, dazu Cardio am Dienstag
- **WHEN** der Nutzer am Donnerstag den Trainings-Tab öffnet
- **THEN** zeigt die Karte „Diese Woche: 2 von 3 Trainingstagen“

#### Scenario: Neue Woche
- **GIVEN** das Wochenziel 3 und drei Trainingstage in der Vorwoche
- **WHEN** der Nutzer am Montag vor dem Training die Übersicht öffnet
- **THEN** zeigt die Karte „Diese Woche: 0 von 3 Trainingstagen“
