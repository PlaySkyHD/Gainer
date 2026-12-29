# training-statistics Specification

## Purpose
Deterministische Kennzahlen für Training, Gewicht und Ernährung: Volumen, 1RM, Rekorde und Übungsverlauf in App und Backend sowie die serverseitige Dashboard-Auswertung für Übersicht und MCP-Server.

## Requirements

### Requirement: Datengrundlage der Kennzahlen

Kennzahlen MUST ausschließlich aus nicht gelöschten, abgeschlossenen eigenen Trainings und deren erfassten Sätzen berechnet werden. Einträge des Blocks „Dehnen & Mobilität“ sind keine Sätze und MUST NOT in Volumen, Satz- und Wiederholungszahlen, Muskelvolumen, Rekorde, Vorwerte oder Alternativen einfließen. Aufwärmsätze werden standardmäßig ausgeschlossen, Dropsätze eingeschlossen; der Nutzer SHALL Aufwärmsätze per Einstellung einbeziehen können. Laufende Trainings fließen nicht ein.

#### Scenario: Aufwärmsätze ausgeschlossen
- **GIVEN** ein Training mit 1 Aufwärmsatz, 2 normalen Sätzen und 1 Dropsatz einer Übung
- **WHEN** die Satzanzahl mit Standardeinstellung berechnet wird
- **THEN** beträgt sie 3

#### Scenario: Gelöschtes Training
- **GIVEN** ein gelöschtes Training enthielt den bisher schwersten Satz
- **WHEN** Rekorde berechnet werden
- **THEN** wird dieser Satz nicht berücksichtigt

#### Scenario: Fremde Daten
- **GIVEN** Nutzer B besitzt Trainings mit derselben Basisübung
- **WHEN** Nutzer A seine Kennzahlen abruft
- **THEN** enthalten sie keine Sätze von Nutzer B

#### Scenario: Mobilitätseinträge ohne Wirkung auf Kennzahlen
- **GIVEN** ein abgeschlossenes Training mit zwei Sätzen Bankdrücken 60 kg × 10 und drei Mobilitätseinträgen
- **WHEN** Volumen, Satzanzahl und Muskelvolumen berechnet werden
- **THEN** sind sie gleich wie beim selben Training ohne Mobilitätseinträge

### Requirement: Körpergewicht aus Check-ins

Das für ein Training maßgebliche Körpergewicht MUST das Gewicht des jüngsten eigenen Check-ins sein, dessen lokales Datum am oder vor dem lokalen Starttag des Trainings liegt. Gibt es keinen solchen Check-in, gilt das Körpergewicht als fehlend. Änderungen oder Löschungen von Check-ins SHALL bei der nächsten Berechnung wirken.

#### Scenario: Jüngster Check-in vor dem Training
- **GIVEN** Check-ins am 10. Oktober mit 81 kg und am 14. Oktober mit 80 kg sowie ein Training am 15. Oktober
- **WHEN** das Körpergewicht des Trainings ermittelt wird
- **THEN** beträgt es 80 kg

#### Scenario: Check-in nach dem Training
- **GIVEN** der einzige Check-in liegt am 16. Oktober, das Training am 15. Oktober
- **WHEN** das Körpergewicht des Trainings ermittelt wird
- **THEN** gilt es als fehlend

#### Scenario: Check-in korrigiert
- **GIVEN** das Körpergewicht eines Trainings stammt aus einem Check-in mit 80 kg
- **WHEN** der Nutzer diesen Check-in auf 79 kg korrigiert
- **THEN** verwenden Kennzahlen und Rekorde dieses Trainings bei der nächsten Berechnung 79 kg

### Requirement: Effektives Satzgewicht

Das effektive Gewicht eines Satzes SHALL Zusatzgewicht × Zusatzgewichtsfaktor plus Körpergewicht aus Check-ins × Körpergewichtsfaktor betragen; bei assistierten Übungen wird das Unterstützungsgewicht abgezogen. Fehlt das Körpergewicht, MUST der Körpergewichtsanteil 0 sein und die Kennzahl als unvollständig gekennzeichnet werden.

#### Scenario: Klimmzug mit Zusatzlast
- **GIVEN** ein maßgebliches Körpergewicht von 80 kg und ein Klimmzugsatz mit 10 kg Zusatz bei Körpergewichtsfaktor 100 %
- **WHEN** das effektive Gewicht berechnet wird
- **THEN** beträgt es 90 kg

#### Scenario: Assistierter Klimmzug
- **GIVEN** ein maßgebliches Körpergewicht von 80 kg und ein assistierter Klimmzugsatz mit 20 kg Unterstützung
- **WHEN** das effektive Gewicht berechnet wird
- **THEN** beträgt es 60 kg

#### Scenario: Körpergewicht fehlt
- **GIVEN** ein Liegestütz-Training ohne vorherigen Check-in
- **WHEN** das Volumen berechnet wird
- **THEN** ist der Körpergewichtsanteil 0 und die Anzeige weist darauf hin, dass für korrekte Werte ein Check-in fehlt

### Requirement: Kennzahlen je Training und Übung

Das System SHALL je Training und Übung mindestens Satzanzahl, Wiederholungen gesamt, maximale Wiederholungen, Volumen (Summe effektives Gewicht × Wiederholungen), maximales Gewicht und gewichtetes Durchschnittsgewicht (Volumen / Wiederholungen) berechnen. Sätze mit 0 oder fehlenden Wiederholungen zählen nicht für das maximale Gewicht.

#### Scenario: Volumen und Durchschnitt
- **GIVEN** zwei Sätze 50 kg × 10 und 60 kg × 5 ohne Körpergewichtsanteil
- **WHEN** die Kennzahlen berechnet werden
- **THEN** beträgt das Volumen 800 kg, das Durchschnittsgewicht 53,33 kg und das maximale Gewicht 60 kg

### Requirement: Geschätztes 1RM

Das geschätzte 1RM eines Satzes MUST nach Epley als effektives Gewicht × (1 + Wiederholungen / 30) berechnet werden; bei genau einer Wiederholung gilt das effektive Gewicht, bei 0 oder fehlenden Wiederholungen 0. Das 1RM eines Trainings ist das Maximum seiner Sätze.

#### Scenario: 1RM berechnen
- **GIVEN** ein Satz 100 kg × 6 ohne Körpergewichtsanteil
- **WHEN** das geschätzte 1RM berechnet wird
- **THEN** beträgt es 120 kg

#### Scenario: Einzelwiederholung
- **GIVEN** ein Satz 140 kg × 1
- **WHEN** das geschätzte 1RM berechnet wird
- **THEN** beträgt es 140 kg

### Requirement: Persönliche Rekorde

Das System SHALL je Übung Rekordverläufe für maximales Gewicht, geschätztes 1RM, Volumen je Training und maximale Wiederholungen führen. Ein Wert MUST in chronologischer Reihenfolge nur dann als neuer Rekord gelten, wenn er den bisherigen Bestwert strikt übertrifft. Rekorde werden bei jeder Änderung der Historie neu berechnet.

#### Scenario: Gleichstand ist kein Rekord
- **GIVEN** chronologische Volumenwerte 500, 600, 600, 550, 700 einer Übung
- **WHEN** der Rekordverlauf berechnet wird
- **THEN** sind 500, 600 und 700 Rekordereignisse, der aktuelle Rekord ist 700

#### Scenario: Rekord nach Bearbeitung
- **GIVEN** der aktuelle Gewichtsrekord stammt aus einem Satz, der nachträglich von 120 kg auf 110 kg korrigiert wird
- **WHEN** Rekorde neu berechnet werden
- **THEN** gilt der nächstbeste verbleibende Wert als Rekord

#### Scenario: Neuer Rekord im Training
- **GIVEN** der bisherige 1RM-Rekord für Kniebeuge liegt bei 150 kg
- **WHEN** der Nutzer ein Training mit 130 kg × 6 beendet
- **THEN** hebt die Zusammenfassung einen neuen 1RM-Rekord von 156 kg hervor

### Requirement: Wiederholungsrekorde

Das System SHALL je Übung das maximale Gewicht für 1, 3, 5, 8, 10 und 12 Wiederholungen anzeigen, wobei ein Satz für eine Wiederholungszahl zählt, wenn er mindestens so viele Wiederholungen besitzt.

#### Scenario: Satz zählt für niedrigere Wiederholungszahlen
- **GIVEN** der einzige Satz einer Übung ist 100 kg × 8
- **WHEN** die Wiederholungsrekorde angezeigt werden
- **THEN** gilt 100 kg als Rekord für 1, 3, 5 und 8 Wiederholungen und für 10 und 12 gibt es keinen Wert

### Requirement: Gewichtsübersicht und Zeiträume

Das System MUST das aktuellste Gewicht, den arithmetischen 7-Tage-Durchschnitt und eine Gewichtsänderung in Kilogramm pro Woche aus den eigenen Check-ins berechnen. Es SHALL Gewichtsreihen für einen angefragten Zeitraum von 1 bis 365 Tagen (Standard 30) bereitstellen und Tage ohne Eintrag nicht als Gewicht null behandeln.

#### Scenario: 7-Tage-Durchschnitt berechnen

- **GIVEN** ein Nutzer besitzt in den letzten sieben lokalen Kalendertagen fünf Gewichtseinträge
- **WHEN** die Gewichtsübersicht berechnet wird
- **THEN** entspricht der 7-Tage-Durchschnitt dem arithmetischen Mittel genau dieser fünf Werte und die Datenabdeckung wird als fünf von sieben Tagen ausgewiesen

#### Scenario: Zeitraum auswählen

- **GIVEN** ein Nutzer besitzt Gewichtseinträge über mehr als 90 Tage
- **WHEN** die Übersicht den Zeitraum von 30 Tagen abfragt
- **THEN** enthält die Zeitreihe ausschließlich seine Einträge im definierten 30-Tage-Fenster in chronologischer Reihenfolge

### Requirement: Gewichtstrend mit ausreichender Datengrundlage

Das System SHALL die Gewichtsänderung pro Woche anhand einer dokumentierten, versionierten und für identische Eingaben reproduzierbaren Trendberechnung bestimmen. Es MUST bei weniger als drei Gewichtseinträgen im betrachteten Zeitraum statt eines Trends den Zustand `unzureichende Daten` liefern.

#### Scenario: Reproduzierbarer Trend

- **GIVEN** dieselben datierten Gewichtseinträge und dieselbe Berechnungsversion
- **WHEN** der Trend mehrfach oder für verschiedene Clients berechnet wird
- **THEN** sind Ergebnis, Einheit, Zeitraum und Berechnungsversion identisch

#### Scenario: Zu wenige Gewichtseinträge

- **GIVEN** im gewählten Zeitraum existieren nur zwei Gewichtseinträge
- **WHEN** der Gewichtstrend angefordert wird
- **THEN** liefert das System keinen numerischen Wochenwert und kennzeichnet die Datengrundlage als unzureichend

### Requirement: Ernährungskennzahlen

Das System MUST für den angefragten Zeitraum Durchschnittswerte für Kalorien, Protein, Kohlenhydrate und Fett ausschließlich über Tage berechnen, an denen der jeweilige Wert erfasst wurde. Fehlende Werte dürfen nicht als null einfließen; zu jedem Wert SHALL die Anzahl berücksichtigter Tage ausgegeben werden.

#### Scenario: Teilweise erfasste Ernährung

- **GIVEN** ein Nutzer hat in sieben Tagen an fünf Tagen Kalorien und an drei Tagen Protein erfasst
- **WHEN** die 7-Tage-Kennzahlen berechnet werden
- **THEN** verwendet der Kaloriendurchschnitt fünf und der Proteindurchschnitt drei Werte und weist beide Abdeckungen getrennt aus

#### Scenario: Keine Werte für eine Kennzahl

- **GIVEN** im Zeitraum wurde kein Fettwert erfasst
- **WHEN** die Ernährungskennzahlen berechnet werden
- **THEN** liefert das System für Fett `keine Daten` statt eines Durchschnitts von null

### Requirement: Deterministische Übungsentwicklung

Das System MUST pro Übung und Zeitraum den besten Satz, verwendetes Gewicht, Wiederholungen, Gesamtvolumen, Anzahl abgeschlossener Trainings und geschätztes 1RM ausschließlich aus abgeschlossenen eigenen Sätzen berechnen. Die Formel für das geschätzte 1RM SHALL dokumentiert und versioniert sein; nicht geeignete Sätze müssen als nicht berechenbar behandelt werden.

#### Scenario: Übungsfortschritt berechnen

- **GIVEN** ein Nutzer besitzt mehrere abgeschlossene Trainings derselben stabilen Übungs-ID im gewählten Zeitraum
- **WHEN** er den Übungsfortschritt abruft
- **THEN** werden die Kennzahlen reproduzierbar aus genau diesen Sätzen berechnet und mit Zeitraum sowie Berechnungsversion ausgegeben

#### Scenario: Laufendes Workout ausschließen

- **GIVEN** ein Nutzer besitzt ein abgeschlossenes und ein noch laufendes Training derselben Übung
- **WHEN** der Fortschritt berechnet wird
- **THEN** fließen ausschließlich Sätze des abgeschlossenen Trainings ein

#### Scenario: Fremde oder ungeeignete Sätze ausschließen

- **GIVEN** es existieren Sätze anderer Nutzer oder Sätze ohne für das geschätzte 1RM geeignete Werte
- **WHEN** die Kennzahlen des authentifizierten Nutzers berechnet werden
- **THEN** fließen fremde Sätze nie ein und ungeeignete Sätze erzeugen keinen geschätzten 1RM-Wert

### Requirement: Dashboard-Zusammenfassung

Das System SHALL für den authentifizierten Nutzer eine Übersicht aus aktivem Ziel, aktuellstem Gewicht, 7-Tage-Gewichtsdurchschnitt, Gewichtstrend, durchschnittlichen Kalorien und Protein sowie der Anzahl abgeschlossener Trainings der letzten 7 Tage bereitstellen.

#### Scenario: Vollständige Dashboard-Daten

- **GIVEN** ein Nutzer besitzt ein aktives Ziel sowie ausreichende Gewichts-, Ernährungs- und Workout-Daten
- **WHEN** er das Dashboard öffnet
- **THEN** zeigt die Übersicht ausschließlich seine deterministisch berechneten Kennzahlen mit den zugehörigen Zeiträumen

#### Scenario: Teilweise fehlende Dashboard-Daten

- **GIVEN** ein Nutzer besitzt ein Ziel und Gewichtseinträge, aber keine Ernährungs- oder Workout-Daten
- **WHEN** er das Dashboard öffnet
- **THEN** bleiben die verfügbaren Kennzahlen sichtbar und die fehlenden Bereiche werden jeweils als `keine Daten` gekennzeichnet

### Requirement: Verlauf im Statistikbereich

Die App SHALL im Statistikbereich einen Bereich „Verlauf“ mit Zeitraum-Umschalter (4 Wochen, 3 Monate, 1 Jahr, Alle; Standard 3 Monate) und je einer Kachel für Trainings pro Woche, Ø Trainingsdauer, Gesamtzeit, Volumen, Sätze, Wiederholungen, Ø Wiederholungen pro Satz und Körpergewicht anzeigen. Ohne gezähltes Training und ohne Check-in MUST der Bereich fehlen. Hat nur der gewählte Zeitraum keine Daten, SHALL statt der Kacheln ein Hinweis erscheinen.

#### Scenario: Zeitraum wechseln
- **GIVEN** heute ist Samstag, 17. Oktober 2026, und es gibt drei beendete Trainings
- **WHEN** der Nutzer „4 W“ wählt
- **THEN** beginnt der Zeitraum am Montag, 21. September 2026, und die Kachel Krafttrainings zeigt „Ø 0,8 pro Woche“

#### Scenario: Zeitraum ohne Daten
- **GIVEN** das einzige Training liegt mehr als drei Monate zurück
- **WHEN** der Nutzer die Statistik mit dem Zeitraum 3 Monate öffnet
- **THEN** erscheint statt der Kacheln ein Hinweis, und mit „Alle“ erscheinen die Kacheln

#### Scenario: Große Schrift
- **GIVEN** die Textgröße ist 2,0
- **WHEN** der Bereich „Verlauf“ erscheint
- **THEN** stehen die Kacheln untereinander und nichts läuft über

### Requirement: Abschnitte des Verlaufs

Jede Verlaufskachel MUST einen Wert für den ganzen Zeitraum und eine Linie je Woche (4 Wochen, 3 Monate) oder je Kalendermonat (1 Jahr, Alle) zeigen. Wochen beginnen montags, der letzte Abschnitt enthält den heutigen Tag. „Alle“ beginnt im Monat des ersten gezählten Trainings oder Check-ins.

#### Scenario: Ein Jahr
- **GIVEN** heute ist der 26. November 2026
- **WHEN** der Verlauf für 1 Jahr berechnet wird
- **THEN** beginnt er am 1. Dezember 2025 und hat zwölf Monatsabschnitte

### Requirement: Kennzahlen des Verlaufs

Sätze, Wiederholungen und Volumen im Verlauf MUST derselben Datengrundlage und denselben Formeln folgen wie Rekorde und Übungsstatistik, einschließlich der Einstellung für Aufwärmsätze. Die Dauer eines Trainings ist die Zeit von Start bis Ende. Trainings pro Woche ist die Zahl der Trainings im Zeitraum geteilt durch die Tage vom ersten Tag des Zeitraums bis heute, geteilt durch sieben.

#### Scenario: Werte für drei Monate
- **GIVEN** heute ist Samstag, 17. Oktober 2026, und es gibt drei beendete Trainings à 60 Minuten mit zusammen 6 gezählten Sätzen, 38 Wiederholungen und 3.550 kg Volumen
- **WHEN** der Nutzer die Statistik mit dem Zeitraum 3 Monate öffnet
- **THEN** zeigen die Kacheln „Ø 0,2 pro Woche“, „Ø 60 min“, „3:00 h“, „3.550 kg“, „6“, „38“ und „Ø 6,3“

### Requirement: Körpergewicht im Verlauf

Die Körpergewichtskachel MUST als Wert den jüngsten Check-in im Zeitraum zeigen und als Linie den Durchschnitt der Check-ins je Abschnitt. Abschnitte ohne Check-in MUST leer bleiben und nicht als 0 gelten; die Linie überbrückt sie nicht.

#### Scenario: Woche ohne Check-in
- **GIVEN** Check-ins in der ersten und letzten von vier Wochen
- **WHEN** der Verlauf für 4 Wochen berechnet wird
- **THEN** hat die Körpergewichtslinie Punkte nur für diese zwei Wochen

### Requirement: Gleiche Kennzahlen in App und Server

Rechnet die App eine Kennzahl selbst, MUST der Server sie für den MCP-Server gleich rechnen: Verlauf, Trainingstage, Muskelvolumen, Cardio-Kennzahlen, Ernährungsdurchschnitt, Rhythmus (Vorschau, Tagesart, Reihenfolge), Trainingsanalyse mit Gründen, Übungskontext und Alternativen. Je Berechnung SHALL eine Fixture unter `contracts/fixtures/` Eingaben und Ergebnisse festhalten, die App- und Server-Tests prüfen. Nur Werte aus Einstellungen, die allein auf dem Telefon liegen, DÜRFEN fehlen.

#### Scenario: Fixture des Verlaufs
- **GIVEN** die Fixture `training-trends.json` mit Wochen über das Ende der Sommerzeit und Aufwärmsätzen
- **WHEN** die Tests der App und des Servers sie berechnen
- **THEN** ergeben beide dieselben Abschnitte, Summen und Durchschnitte

#### Scenario: Automatische Tagesart
- **GIVEN** ein erfasster Ernährungstag ohne festgelegte Tagesart unter einem Ziel mit Ruhetag-Ziel
- **WHEN** der Server den Ernährungsdurchschnitt rechnet
- **THEN** leitet der Server die Tagesart wie die App aus beendeten Trainings und der Rhythmus-Vorschau ab und nutzt am Ruhetag das Ruhetag-Ziel

#### Scenario: Fixture der Rhythmus-Vorschau
- **GIVEN** die Fixture `training-schedule.json` mit Zyklus, festen Tagen und Reihenfolge, Verschiebungen, Überspringen, Festlegen, archivierten Plänen, gleichzeitig endenden Trainings und Trainings rund um Mitternacht und die Zeitumstellung
- **WHEN** die Tests der App und des Servers sie berechnen
- **THEN** ergeben beide je Tag dieselbe Tagesart, dieselben Trainings mit Status und dieselbe automatische Tagesart sowie dasselbe nächste offene Training, denselben Plan „als Nächstes“ und denselben Wochenfortschritt

#### Scenario: Fixture der Trainingsanalyse
- **GIVEN** die Fixture `training-analysis.json` mit Fortschritt, Stagnation, Rückschritt mit Ermüdung, Körpergewichtsübungen, Aufwärmsätzen und einem Fall mit jeder Art von Grund und Alternativen
- **WHEN** die Tests der App und des Servers sie berechnen
- **THEN** ergeben beide dieselben Einheiten, Trends, Status, Signale, Empfehlungen mit identischem Begründungstext und Alternativen, dieselben Gründe und denselben Gesamtteil

#### Scenario: Fixture mit Körperzielen
- **GIVEN** die Fixture `training-analysis.json` mit der Eingabe `bodyGoals` (Art, Starttag, Endzeitpunkt) und Fällen für Erhalt und Cut, darunter e1RM-Änderungen von −2,49, −2,50, −9,99, −10,00 und −10,01 %, ein künftiges und ein beendetes Ziel
- **WHEN** die Tests der App und des Servers sie berechnen
- **THEN** ergeben beide dasselbe berücksichtigte Ziel, dieselben Status und Empfehlungen mit identischem Text; Fälle ohne `bodyGoals` rechnen wie mit leerer Liste

#### Scenario: Fixtures von Kontext und Alternativen
- **GIVEN** die Fixtures `exercise-context.json` und `exercise-alternatives.json`
- **WHEN** die Tests der App und des Servers sie berechnen
- **THEN** ergeben beide dieselben Planeinträge, letzten Einheiten, Muskelanteile und dieselbe Rangfolge mit Punkten und Muskeln

### Requirement: Trainingsanalyse im Statistikbereich

Die App SHALL im Statistikbereich einen Eintrag „Trainingsanalyse“ anbieten. Der Screen MUST einen Zeitraum-Umschalter (4 W, 3 M, 1 J; Standard 3 M), einen Gesamtteil mit Wochenvolumen-Trend und Ermüdung sowie je Übung des Zeitraums Status, Empfehlung und Ermüdungshinweis zeigen. Das Detail einer Übung SHALL Empfehlung mit Begründung, Trends, Ermüdungssignale mit Belegen und die Einheiten zeigen. Die Daten MUST aus dem lokalen Speicher kommen.

#### Scenario: Analyse öffnen
- **GIVEN** der Nutzer hat in den letzten drei Monaten Bankdrücken und Kreuzheben trainiert
- **WHEN** er in der Statistik „Trainingsanalyse“ öffnet
- **THEN** zeigt die Liste beide Übungen mit Status-Badge und Empfehlung, die zuletzt trainierte zuerst

#### Scenario: Große Schrift
- **GIVEN** die Textgröße ist 2,0
- **WHEN** Liste und Detail erscheinen
- **THEN** steht der Status in der Unterzeile statt als Badge und nichts läuft über

### Requirement: Wochenwerte einer Übung

Volumen und Arbeitssätze je Woche einer Übung MUST App und Server als Summe mal 7 durch die Tage des Zeitraums rechnen und erst das Ergebnis auf zwei Nachkommastellen runden, damit beide denselben Wert nennen.

#### Scenario: Wert genau auf der Rundungsgrenze
- **GIVEN** der Zeitraum vier Wochen am 25. November 2026 (24 Tage) und eine Übung mit 21 Arbeitssätzen und zusammen 225 kg Volumen
- **WHEN** App und Server die Trainingsanalyse rechnen
- **THEN** nennen beide 65,63 kg und 6,13 Arbeitssätze je Woche

### Requirement: Fortschrittsstatus einer Übung

Die Trainingsanalyse MUST je Übung die Einheiten (Trainings mit mindestens einem Arbeitssatz ohne Aufwärmsätze) zählen und das geschätzte 1RM des ersten Drittels mit dem des letzten Drittels der Einheiten vergleichen (je mindestens eine Einheit). Unter drei Einheiten SHALL der Status „Zu wenig Daten“ sein, bei einer Änderung von höchstens −2,5 % „Sinkt“, bei mindestens +2,5 % und einem Bestwert in den letzten drei Einheiten „Steigt“, sonst „Stagniert“.

#### Scenario: Plateau nach Anstieg
- **GIVEN** sieben Einheiten Kniebeuge mit je 3 × 5 bei 100 kg
- **WHEN** die Analyse rechnet
- **THEN** ist der Status „Stagniert“ mit sechs Einheiten seit dem Bestwert

### Requirement: Ermüdungssignale

Die Trainingsanalyse MUST Ermüdung als Signale mit Belegen melden: sinkende Wiederholungen der Topsätze zweimal in Folge bei gleichem oder geringerem Gewicht, RIR 0 bei mehr als der Hälfte der bewerteten Arbeitssätze in zwei Einheiten in Folge, sowie mindestens 20 % weniger Volumen und 5 % weniger 1RM der letzten Einheit gegenüber dem Mittel der bis zu drei Einheiten davor.

#### Scenario: Kreuzheben ermüdet
- **GIVEN** Kreuzheben mit 3 × 6, 3 × 5 und 3 × 4 bei 140 kg und danach 3 × 3 bei 135 kg, die letzten zwei Einheiten mit RIR 0 in allen Sätzen
- **WHEN** die Analyse rechnet
- **THEN** meldet sie alle drei Signale und der Gesamtteil zeigt erhöhte Ermüdung

### Requirement: Empfehlung je Übung

Die Trainingsanalyse SHALL je Übung eine regelbasierte Empfehlung mit deutscher Begründung geben: bei Ermüdung oder sinkender Leistung Deload auf 90 % des eingetragenen Gewichts, auf die Gewichtsstufe abgerundet; bei Stagnation seit mindestens vier Einheiten einen Reizwechsel; sonst doppelte Progression im Wiederholungsbereich der letzten Einheit (3–5, 6–12 oder 13–20). Bei den Körperzielen Erhalt und Cut gelten zusätzlich die Regeln aus „Körperziel in der Empfehlung“.

#### Scenario: Gewicht erhöhen
- **GIVEN** die letzte Einheit Bankdrücken war 3 × 12 bei 90 kg und im Zeitraum wurde in 2,5-kg-Schritten gesteigert
- **WHEN** die Analyse rechnet
- **THEN** lautet die Empfehlung „Oberes Ende von 6–12 Wdh. in allen Sätzen erreicht: nächstes Mal 92,5 kg mit 6 Wdh.“

#### Scenario: Deload
- **GIVEN** das Kreuzheben aus „Kreuzheben ermüdet“
- **WHEN** die Analyse rechnet
- **THEN** empfiehlt sie einen Deload auf 120 kg (90 % von 135 kg, auf 2,5 kg abgerundet)

### Requirement: Wiederholungsziel in der Empfehlung

Die doppelte Progression MUST das Wiederholungsziel des maßgeblichen Plans als Bereich nehmen: des gewählten Plans mit der Übung, sonst des einzigen aktiven mit ihr; ohne Ziel gilt der Bereich aus der letzten Einheit. Enthält ein weiterer aktiver Plan die Übung, MUST sie samt „Halten“ von der letzten Einheit aus dem maßgeblichen Plan ausgehen. Status, Ermüdung, Deload und Gewichtsstufe SHALL über alle Einheiten rechnen.

#### Scenario: Oberes Ende des Ziels erreicht
- **GIVEN** Ziel 8–10, Gewichtsstufe 2,5 kg und zuletzt 3 × 10 mit 80 kg
- **WHEN** die Analyse rechnet
- **THEN** empfiehlt sie 82,5 kg mit 8 Wdh.

#### Scenario: Im Ziel und darunter
- **GIVEN** Ziel 8–10 und zuletzt 80 kg
- **WHEN** die Analyse mit 10, 9, 8 und mit 10, 9, 7 Wdh. rechnet
- **THEN** empfiehlt sie 80 kg mit 9 Wdh. beziehungsweise „Gewicht halten“ mit 80 kg und 8 Wdh.

#### Scenario: Zwei Pläne
- **GIVEN** Bankdrücken in Plan A mit Ziel 4–6 und in Plan B mit 10–12, zuletzt trainiert aus A
- **WHEN** die Analyse für Plan B rechnet
- **THEN** geht sie von der letzten Einheit aus B und dem Bereich 10–12 aus; ohne gewählten Plan rechnet sie ohne Ziel

### Requirement: Ziel ohne Einheit aus dem Plan

Fehlt die Einheit aus dem maßgeblichen Plan, MUST die Analyse die Empfehlung ohne Ziel liefern und das kennzeichnen. Laufendes Training, Zusammenfassung und „Heute wichtig“ MUST dann keinen Vorschlag aus doppelter Progression oder „Halten“ zeigen; Deload und Reizwechsel aus Stagnation bleiben sichtbar.

#### Scenario: Erstes Training aus Plan B
- **GIVEN** Bankdrücken in den Plänen A und B mit Ziel und nur Einheiten aus A
- **WHEN** der Nutzer das erste Training aus B startet
- **THEN** zeigt es die Vorwerte ohne Vorschlag

### Requirement: Gewichtsstufe der Empfehlung

Die Gewichtsstufe einer Empfehlung MUST der kleinste positive Abstand der eingetragenen Gewichte der Übung im Zeitraum sein, höchstens 2,5 kg; ohne Abstand gilt 2,5 kg.

#### Scenario: Kleinere Stufe
- **GIVEN** Dips mit 10 kg und danach 3 × 12 mit 12 kg Zusatzgewicht
- **WHEN** die Analyse rechnet
- **THEN** empfiehlt sie 14 kg, weil die kleinste genutzte Stufe 2 kg ist

### Requirement: Übungskontext

Die App SHALL in der Übungsstatistik einen Tab „Kontext“ anbieten, der offline für die letzten 3 Monate Status und Empfehlung mit den letzten Einheiten, Haupt- und Hilfsmuskeln, je Muskel den Anteil der Übung an den Wochensätzen aller Übungen, die Einträge aktiver Pläne und die Alternativen zeigt. Ohne Einheit im Zeitraum MUST er Muskeln, Pläne und Alternativen trotzdem zeigen.

#### Scenario: Kontext einer stagnierenden Übung
- **GIVEN** Latzug (Latissimus; Bizeps) steht im aktiven Plan „Zug“ an erster Stelle mit 1 Aufwärm- und 3 Arbeitssätzen und ist in den letzten 3 Monaten die einzige Übung für Latissimus
- **WHEN** der Nutzer den Tab „Kontext“ von Latzug öffnet
- **THEN** zeigt die App „Stagniert“, die letzten Einheiten, Latissimus mit 100 % Anteil, den Plan „Zug“ mit „Übung 1 von 1 · 1 Aufwärmsatz“ und Klimmzug als Alternative

#### Scenario: Alternative öffnen
- **WHEN** der Nutzer im Kontext auf eine Alternative tippt
- **THEN** öffnet die App den Kontext dieser Übung, auch wenn sie im Zeitraum nicht trainiert wurde

### Requirement: Alternativen nach Muskelüberschneidung

App und Server SHALL Alternativen aus Basiskatalog und eigenen Übungen deterministisch ranken: Kandidaten teilen mindestens einen Hauptmuskel als Hauptmuskel, die Übung selbst und archivierte fallen weg. Punkte: 4 je gemeinsamem Hauptmuskel, 2 je gekreuztem Haupt- und Hilfsmuskel, 1 je gemeinsamem Hilfsmuskel; bei Gleichstand weniger fremde Hauptmuskeln, dann Name, dann ID. Das Gerät MUST vermerkt sein und DARF NICHT zählen. „Reiz wechseln“ SHALL die ersten drei nennen.

#### Scenario: Gleichstand nach Namen
- **GIVEN** Bankdrücken (Brust; Trizeps, vordere Schulter), Dips (Trizeps, Brust; vordere Schulter) und Schrägbankdrücken KH (Brust, vordere Schulter; Trizeps)
- **WHEN** die Alternativen von Bankdrücken berechnet werden
- **THEN** stehen Dips und Schrägbankdrücken KH mit je 7 Punkten vorn, Dips zuerst

#### Scenario: Reiz wechseln mit Alternativen
- **GIVEN** Latzug stagniert seit fünf Einheiten und Rudern, Einarmiges Rudern, Klimmzug und Pullover haben Latissimus als Hauptmuskel
- **WHEN** die Trainingsanalyse „Reiz wechseln“ empfiehlt
- **THEN** nennt die Empfehlung Rudern (6 Punkte), Einarmiges Rudern und Klimmzug (je 5 Punkte), aber nicht Pullover

### Requirement: Ursachen bei Stagnation und Rückschritt

Die Trainingsanalyse SHALL für stagnierende und sinkende Übungen Gründe nennen, für gehaltene (`Holding`) keine: je Muskel der Übung eine Änderung der gewichteten Wochensätze aller Übungen um mindestens 20 % zwischen erster und zweiter Zeitraumhälfte (Teilung bei Tage / 2 abgerundet, Rundung auf 2 Stellen vor dem Vergleich), ermüdete Übungen mit gleichem Hauptmuskel und die Gesamtermüdung. Die App MUST sie unter „Mögliche Ursachen“ zeigen.

#### Scenario: Latissimus-Sätze sinken
- **GIVEN** im Zeitraum von 24 Tagen fallen 19 Latissimus-Sätze in die ersten 12 und 8 in die zweiten 12 Tage, und Latzug stagniert
- **WHEN** die Trainingsanalyse rechnet
- **THEN** nennt sie für Latzug „Latissimus“ mit −57,89 % und 11,08 → 4,67 Sätzen je Woche

#### Scenario: Keine Gründe beim Fortschritt
- **GIVEN** eine Übung mit Status `Progressing` oder `Holding`
- **WHEN** die Trainingsanalyse rechnet
- **THEN** hat die Übung keine Gründe

### Requirement: Übungsstatistik im Statistikbereich

Die App SHALL im Statistikbereich eine Übungsliste mit aktuellem Rekord sowie je Übung einen Verlauf von 1RM, maximalem Gewicht und Volumen über die Zeit anzeigen. Der Bereich MUST offline aus lokal vorhandenen Daten mit denselben Formeln wie das Backend berechnet werden.

#### Scenario: Offline-Statistik
- **GIVEN** das Gerät ist offline und lokal liegen zehn abgeschlossene Trainings vor
- **WHEN** der Nutzer die Statistik einer Übung öffnet
- **THEN** werden Verlauf und Rekorde aus den lokalen Daten berechnet und stimmen nach dem Sync mit den Backend-Werten überein

#### Scenario: Gleiche Formel für den MCP-Server
- **GIVEN** eine verbundene KI-App fragt über den MCP-Server die Übungsentwicklung eines Nutzers ab
- **WHEN** das Backend die Kennzahl liefert
- **THEN** entspricht sie dem in der App angezeigten Wert derselben Datengrundlage

### Requirement: Gewählte Kennzahl mit Werten

Die Übungsstatistik MUST eine gewählte Kennzahl nur behalten, solange mindestens eine gezeigte Einheit der Übung dafür einen Wert hat. Sonst, etwa nach dem Ausschalten der Aufwärmsätze, wählt sie eine Kennzahl mit Werten nach der jüngsten Einheit.

#### Scenario: Aufwärmsätze ausgeschaltet
- **GIVEN** eine Übung mit Sätzen auf Zeit und in Wiederholungen nur Aufwärmsätzen, eingeschaltete Aufwärmsätze und die gewählte Kennzahl 1RM
- **WHEN** der Nutzer die Aufwärmsätze ausschaltet
- **THEN** zeigt der Graph die längste Zeit mit ihren Werten

#### Scenario: Kennzahl hat weiter Werte
- **GIVEN** eine Übung mit Arbeits- und Aufwärmsätzen in Wiederholungen und die gewählte Kennzahl Volumen
- **WHEN** der Nutzer die Aufwärmsätze aus- oder einschaltet
- **THEN** bleibt Volumen gewählt

### Requirement: Kennzahlen ohne Sprachmodell

Das System MUST alle numerischen Fortschrittskennzahlen ohne Beteiligung eines Sprachmodells berechnen und SHALL sie über denselben nutzergebundenen Vertrag an UI und MCP-Server liefern.

#### Scenario: OpenAI ist nicht erreichbar

- **GIVEN** der externe KI-Dienst ist nicht verfügbar
- **WHEN** der Nutzer Dashboard oder Übungsfortschritt abruft
- **THEN** werden alle deterministischen Kennzahlen weiterhin vollständig bereitgestellt

#### Scenario: UI und MCP-Server verwenden dieselbe Kennzahl

- **GIVEN** UI und MCP-Server fragen dieselbe Kennzahl für denselben Nutzer, Zeitraum und Datenstand ab
- **WHEN** das Backend beide Anfragen verarbeitet
- **THEN** erhalten beide denselben Wert und dieselbe Berechnungsversion

### Requirement: Wochenrückschau in der Statistik

Das Segment Statistik des Trainings-Tabs SHALL oben die Zeile „Wochenrückschau“ mit dem Zeitraum der Vorwoche zeigen; Tippen MUST das Sheet „Wochenrückschau“ öffnen. Gibt es noch keine Woche mit Daten, MUST die Zeile fehlen. Die Wochenrückschau gehört zu den Kennzahlen, die App und Server gleich rechnen (Fixture `week-review.json`).

#### Scenario: Zeile öffnet das Sheet
- **GIVEN** die Vorwoche hat Daten
- **WHEN** der Nutzer im Statistik-Segment „Wochenrückschau“ tippt
- **THEN** öffnet sich das Sheet mit der Vorwoche

#### Scenario: Noch keine Daten
- **GIVEN** ein neues Konto ohne Einträge
- **WHEN** der Nutzer das Statistik-Segment öffnet
- **THEN** fehlt die Zeile „Wochenrückschau“

### Requirement: Jahresrückblick in der Statistik

Das Segment Statistik SHALL unter „Wochenrückschau“ die Zeile „Dein <Vorjahr>“ zeigen, wenn das letzte abgeschlossene Jahr mindestens 5 Trainingstage hat; Tippen MUST den Jahresrückblick öffnen. Darunter MUST die Zeile fehlen. Das Ausblenden der Karte in der Übersicht ändert die Zeile nicht.

#### Scenario: Zeile im Sommer
- **GIVEN** 2026 hat 5 Trainingstage, und die Karte der Übersicht ist ausgeblendet
- **WHEN** der Nutzer im Juli 2027 die Statistik öffnet
- **THEN** steht unter „Wochenrückschau“ die Zeile „Dein 2026“ und öffnet den Rückblick

#### Scenario: Zu wenige Trainingstage
- **GIVEN** 2026 hat 4 Trainingstage
- **WHEN** der Nutzer 2027 die Statistik öffnet
- **THEN** fehlt die Zeile

### Requirement: Cardio-Blöcke ohne Wirkung auf Kennzahlen

Cardio-Blöcke aus Plänen und Trainings sind keine Sätze und MUST NOT in Volumen, Satz- und Wiederholungszahlen, Muskelvolumen, Rekorde, Vorwerte oder Alternativen einfließen.

#### Scenario: Training mit Cardio-Blöcken
- **GIVEN** ein abgeschlossenes Training mit zwei Sätzen Bankdrücken 60 kg × 10 und zwei erledigten Cardio-Blöcken
- **WHEN** Volumen, Satzanzahl und Muskelvolumen berechnet werden
- **THEN** sind sie gleich wie beim selben Training ohne Cardio-Blöcke

### Requirement: Aktive Cardio-Dauer in der Statistik

Heatmap, Cardio-Fortschritt und Cardio-Kennzahlen MUST mit der aktiven Dauer einer Einheit rechnen: Ende minus Start abzüglich gespeicherter Pausen. App und Server MUST dieselbe Regel nach den Fixtures `training-heatmap.json` und `cardio-analysis.json` rechnen.

#### Scenario: Heatmap mit pausierter Einheit
- **GIVEN** an einem Tag eine Einheit von 25:00 Uhrzeit mit einer Pause von 2:20
- **WHEN** die Heatmap berechnet wird
- **THEN** zählt der Tag 1360 s Cardio

### Requirement: Schlafbremse der Empfehlung

Ist die Empfehlung „Gewicht erhöhen“ und beträgt der Schlaf am Analysetag höchstens 360 Minuten (Check-in, sonst Apple Health), SHALL die Analyse stattdessen „Gewicht halten“ mit Gewicht und Wiederholungen des letzten Topsatzes empfehlen, die Schlafdauer nennen und begründen: „Gewicht halten: letzte Nacht 5 h 40 min Schlaf (6 h oder weniger).“ Ohne Schlafwert MUST sie nicht bremsen. Andere Empfehlungen MUST unverändert bleiben. Die Bremse ist eine konservative Gainer-Heuristik.

#### Scenario: Kurze Nacht
- **GIVEN** die letzte Einheit Bankdrücken war 3 × 12 bei 90 kg, und der Check-in von heute nennt 340 Minuten Schlaf
- **WHEN** die Analyse rechnet
- **THEN** empfiehlt sie „Gewicht halten“ mit 90 kg und 12 Wdh., nennt 340 Minuten Schlaf und begründet „Gewicht halten: letzte Nacht 5 h 40 min Schlaf (6 h oder weniger).“

#### Scenario: Grenze der Bremse
- **GIVEN** dieselbe Einheit, und der Check-in von heute nennt genau 360 bzw. 361 Minuten Schlaf
- **WHEN** die Analyse rechnet
- **THEN** empfiehlt sie bei 360 Minuten „Gewicht halten“ mit 90 kg × 12 und bei 361 Minuten „Gewicht erhöhen“ auf 92,5 kg × 6

#### Scenario: Fehlender Schlafwert
- **GIVEN** dieselbe Einheit, und es gibt heute weder im Check-in noch aus Apple Health einen Schlafwert
- **WHEN** die Analyse rechnet
- **THEN** empfiehlt sie „Gewicht erhöhen“ auf 92,5 kg × 6 und nennt keine Schlafdauer

#### Scenario: Wiederholungen steigern bleibt
- **GIVEN** die letzte Einheit lag im Bereich 6–12 unter dem oberen Ende, und der Check-in von heute nennt 300 Minuten Schlaf
- **WHEN** die Analyse rechnet
- **THEN** bleibt die Empfehlung „Wiederholungen steigern“ unverändert und nennt keine Schlafdauer

#### Scenario: Schlaf aus Apple Health
- **GIVEN** dieselbe Einheit, 340 Minuten Schlaf aus Apple Health und kein Schlaf im Check-in von heute
- **WHEN** die Analyse rechnet
- **THEN** empfiehlt sie „Gewicht halten“ und nennt 340 Minuten; mit 420 Minuten im Check-in von heute empfiehlt sie „Gewicht erhöhen“

### Requirement: Version der Trainingsanalyse

Das Ergebnis der Trainingsanalyse SHALL in App, Server und MCP die Algorithmusversion `training-analysis-v5` tragen. v5 brachte das Wiederholungsziel aus dem Plan, v4 die Erholungsbremse und Schlaf aus Apple Health, v3 die Ausrichtung am aktiven Körperziel; v2 brachte die Abrundung des Deloads auf die Gewichtsstufe und die Schlafbremse, das frühere, unversionierte Verhalten gilt als v1.

#### Scenario: Version in der Analyse
- **GIVEN** ein Konto mit beliebigen Trainings
- **WHEN** App oder Server die Trainingsanalyse rechnen
- **THEN** trägt das Ergebnis die Version `training-analysis-v5`

### Requirement: Körperziel der Trainingsanalyse

Die Trainingsanalyse MUST das aktive Körperziel berücksichtigen: das Ziel, das nicht beendet ist und dessen Starttag nicht nach dem Analysetag liegt. Ohne solches Ziel oder beim Ziel Aufbau MUST sie wie in v2 rechnen. Das Ergebnis SHALL das berücksichtigte Ziel nennen.

#### Scenario: Künftiges oder beendetes Ziel
- **GIVEN** ein Cut-Ziel beginnt erst nach dem Analysetag oder ist beendet
- **WHEN** die Analyse rechnet
- **THEN** rechnet sie wie ohne Ziel und nennt kein Ziel

#### Scenario: Ziel ab heute
- **GIVEN** ein aktives Cut-Ziel beginnt am Analysetag
- **WHEN** die Analyse rechnet
- **THEN** nennt sie das Ziel Cut und wendet dessen Regeln an

### Requirement: Status „Gehalten“

Ist das berücksichtigte Ziel Erhalt oder Cut, SHALL statt „Stagniert“ der Status „Gehalten“ (`Holding`) gelten, ohne Reizwechsel aus Stagnation; die doppelte Progression entscheidet. Die App MUST „Gehalten“ in derselben positiven Farbe wie „Steigt“ zeigen.

#### Scenario: Erhalt steigert weiter
- **GIVEN** das aktive Ziel ist Erhalt, eine Übung stagniert seit mindestens vier Einheiten, die letzte Einheit war 3 × 8 bei 60 kg
- **WHEN** die Analyse rechnet
- **THEN** ist der Status „Gehalten“ ohne Gründe, und die Empfehlung ist „Wiederholungen steigern“ auf 9 Wdh. mit dem Text aus v2

#### Scenario: Gehalten in der App
- **GIVEN** das aktive Ziel ist Cut und Bankdrücken hat den Status `Holding`
- **WHEN** Trainingsanalyse oder der Tab „Kontext“ der Übungsstatistik erscheinen
- **THEN** zeigt die Trainingsanalyse „Gehalten“ als Badge, bei Textgröße ab 1,5 in der Unterzeile, der Tab „Kontext“ „Gehalten“ als Wert der Zeile „Status“ wie die übrigen Status, und keiner zeigt den Abschnitt „Mögliche Ursachen“

### Requirement: Deload bei Erhalt und Cut

Bei Erhalt und Cut SHALL ein Ermüdungssignal wie in v2 zum Deload führen. Ohne Signal MUST „Sinkt“ nur bei einer e1RM-Änderung von höchstens −10,00 % zum Deload führen (konservative Gainer-Heuristik), sonst zur Empfehlung „Halten“ mit eingetragenem Topgewicht und kleinster Topsatz-Wdh. der letzten Einheit: „Im Cut ist ein leichter Rückgang normal: 25 kg mit 10 Wdh. halten.“ (bei Erhalt „Im Erhalt …“).

#### Scenario: Grenzen des leichten Rückgangs
- **GIVEN** das aktive Ziel ist Cut, es gibt kein Ermüdungssignal, und die e1RM-Änderung beträgt −2,49, −2,50, −9,99, −10,00 oder −10,01 %
- **WHEN** die Analyse rechnet
- **THEN** ist bei −2,49 % der Status „Gehalten“ mit „Halten“, bei −2,50 und −9,99 % „Sinkt“ mit Gründen und „Halten“ („Im Cut ist ein leichter Rückgang normal: … halten.“), bei −10,00 und −10,01 % „Sinkt“ mit Deload

#### Scenario: Ermüdung im Cut
- **GIVEN** das aktive Ziel ist Cut, die Übung meldet „Versagen in den meisten Sätzen“ und die e1RM-Änderung beträgt −3 %
- **WHEN** die Analyse rechnet
- **THEN** empfiehlt sie den Deload wie in v2

### Requirement: Halten im Cut

Im Cut SHALL im Wiederholungsbereich unter dem oberen Ende statt „Wiederholungen steigern“ die Empfehlung „Halten“ mit eingetragenem Topgewicht und kleinster Topsatz-Wdh. stehen: „Im Cut: 60 kg mit 8 Wdh. halten. Mehr Wdh. sind ein Plus.“; ohne Gewicht entfällt der Gewichtsteil. Am oberen Ende und unter dem Bereich gilt v2. Die Schlafbremse MUST „Halten“ nicht ändern. „Halten“ SHALL Ziel und Grund nennen.

#### Scenario: Cut hält eine stagnierende Übung
- **GIVEN** das aktive Ziel ist Cut, eine Übung stagniert seit mindestens vier Einheiten, die letzte Einheit war 3 × 8 bei 60 kg
- **WHEN** die Analyse rechnet
- **THEN** ist der Status „Gehalten“ ohne Gründe, und die Empfehlung ist „Halten“ mit 60 kg × 8 und dem Text „Im Cut: 60 kg mit 8 Wdh. halten. Mehr Wdh. sind ein Plus.“

#### Scenario: Oberes Ende im Cut
- **GIVEN** das aktive Ziel ist Cut und die letzte Einheit war 3 × 12 bei 90 kg
- **WHEN** die Analyse rechnet
- **THEN** empfiehlt sie „Gewicht erhöhen“ auf 92,5 kg × 6; mit 340 Minuten Schlaf heute greift die Schlafbremse wie in v2, unter dem Bereich bleibt „Gewicht halten“

#### Scenario: Körpergewichtsübung im Cut
- **GIVEN** das aktive Ziel ist Cut und eine Körpergewichtsübung ohne Zusatz liegt mit 8 Wdh. im Bereich 6–12
- **WHEN** die Analyse rechnet
- **THEN** ist die Empfehlung „Halten“ ohne Gewicht mit dem Text „Im Cut: 8 Wdh. halten. Mehr Wdh. sind ein Plus.“

### Requirement: Vergleich mit dem letzten Mal

Je Übung eines beendeten Trainings SHALL das System den besten Satz mit dem besten Satz des letzten früheren gezählten Trainings vergleichen, in dem die Übung einen erfassten Satz hat. Gewichte und 1RM MUST vor dem Vergleich kaufmännisch auf 2 Stellen gerundet werden. Die Richtung folgt 1RM, dann Gewicht, dann Wiederholungen. Fehlt das Körpergewicht in genau einem der Trainings, MUST die Änderung fehlen. App und Server MUST gleich rechnen.

#### Scenario: Mehr Gewicht
- **GIVEN** Kniebeugen am 10. Oktober mit 125 kg × 6 und heute mit 130 kg × 6
- **WHEN** das System das heutige Training zusammenfasst
- **THEN** ist die Änderung +5 kg und 0 Wdh., die Richtung aufwärts (1RM 156 statt 150 kg)

#### Scenario: Mehr Gewicht, weniger Kraft
- **GIVEN** eine Übung zuvor mit 125 kg × 10 und heute mit 130 kg × 6
- **WHEN** das System das heutige Training zusammenfasst
- **THEN** ist die Änderung +5 kg und −4 Wdh., die Richtung abwärts (1RM 156 statt 166,67 kg)

#### Scenario: Was als letztes Mal zählt
- **GIVEN** zwischen dem Training mit 60 kg × 12 und heute liegen ein Training nur mit Aufwärmsätzen der Übung, ein gelöschtes und ein laufendes; ein weiteres begann später als das heutige
- **WHEN** das System das heutige Training zusammenfasst
- **THEN** ist der Vorwert 60 kg × 12

#### Scenario: Übung in zwei Blöcken
- **GIVEN** eine Übung steht heute in zwei Blöcken mit 80 kg × 8 und 90 kg × 5
- **WHEN** das System das heutige Training zusammenfasst
- **THEN** erscheint sie einmal mit 90 kg × 5 (1RM 105 statt 101,33 kg)

#### Scenario: Körpergewicht fehlt nur beim letzten Mal
- **GIVEN** Klimmzüge ohne Zusatz, zuvor 10 Wdh. ohne Check-in und heute 10 Wdh. mit 80 kg Körpergewicht
- **WHEN** das System das heutige Training zusammenfasst
- **THEN** nennt es den Vorwert, aber weder Änderung noch Richtung

### Requirement: Erholungsbremse der Empfehlung

Ist die Empfehlung nach der Schlafbremse „Gewicht erhöhen“ und sind am Analysetag Ruhepuls und HRV aus Apple Health beide auffällig schlechter als der eigene Schnitt (`body-tracking`), SHALL die Analyse „Gewicht halten“ mit Gewicht und Wiederholungen des letzten Topsatzes empfehlen und beide Werte mit Schnitt nennen. Fehlt ein Wert oder Vergleich oder ist nur einer auffällig, MUST sie nicht bremsen. Andere Empfehlungen bleiben. Die Bremse ist eine konservative Gainer-Heuristik.

#### Scenario: Beide Werte schlechter
- **GIVEN** zuletzt 3 × 12 bei 90 kg, heute Ruhepuls 62 bpm bei Schnitt 56 und HRV 38 ms bei Schnitt 52, beide auffällig
- **WHEN** die Analyse rechnet
- **THEN** empfiehlt sie „Gewicht halten“ mit 90 kg und 12 Wdh. und begründet „Gewicht halten: Ruhepuls 62 bpm (Schnitt 56) und HRV 38 ms (Schnitt 52) deutlich schlechter als dein Schnitt.“

#### Scenario: Nur ein Wert schlechter
- **GIVEN** dieselbe Einheit, und nur der Ruhepuls ist auffällig, die HRV ist üblich, besser oder fehlt
- **WHEN** die Analyse rechnet
- **THEN** empfiehlt sie „Gewicht erhöhen“ auf 92,5 kg × 6

#### Scenario: Kurze Nacht und schlechtere Werte
- **GIVEN** dieselbe Einheit, 340 Minuten Schlaf und beide Werte auffällig schlechter
- **WHEN** die Analyse rechnet
- **THEN** begründet sie „Gewicht halten“ nur mit dem Schlaf

### Requirement: Kennzahlen für Zeit und Strecke

Erfasste Sätze auf Zeit oder Strecke SHALL als Sätze zählen, auch je Muskel. Sie MUST NOT in Wiederholungen, Volumen, 1RM, maximales Gewicht und Wiederholungsrekorde eingehen; „Wdh. je Satz“ im Verlauf teilt nur durch Sätze in Wiederholungen. Je Training und Übung kommen längste Zeit, weiteste Strecke und höchstes Gewicht (eingetragenes Gewicht × Gewichtsfaktor, ohne Körpergewicht) dazu. „Auf Zeit“ hat kein Gewicht; ein gespeicherter Wert zählt dort nicht. App und Server MUST gleich rechnen.

#### Scenario: Gemischtes Training
- **GIVEN** ein Training mit zwei Sätzen Bankdrücken 50 kg × 10 und drei Sätzen Unterarmstütz mit 60, 50 und 45 Sekunden
- **WHEN** die Kennzahlen berechnet werden
- **THEN** sind es 5 Sätze, 20 Wiederholungen und 1.000 kg Volumen, und die längste Zeit ist 60 Sekunden

### Requirement: Übungsliste mit Zeit und Strecke

Hat das jüngste Training einer Übung nur Sätze auf Zeit oder Strecke, SHALL ihre Zeile in der Statistik statt des 1RM die weiteste Strecke, ohne Strecke die längste Zeit zeigen, dazu das höchste Gewicht, wenn es eines gibt.

#### Scenario: Unterarmstütz in der Übungsliste
- **GIVEN** Unterarmstütz mit einer längsten Zeit von 90 Sekunden
- **WHEN** der Nutzer die Statistik öffnet
- **THEN** zeigt die Zeile „Max. 1:30 min“ und kein 1RM

### Requirement: Rekorde für Zeit und Strecke

Das System SHALL je Übung Rekordverläufe für längste Zeit, weiteste Strecke und höchstes Gewicht bei Zeit- und Streckensätzen führen; ein Rekord MUST den Bestwert strikt übertreffen. Rekorde in Wiederholungen aus der Zeit vor einem Typwechsel bleiben daneben bestehen und werden nicht umgerechnet. Die Übungsstatistik zeigt jede Messart mit ihrer Einheit.

#### Scenario: Längere Haltezeit
- **GIVEN** Unterarmstütz mit bisher 60 Wiederholungen und danach 45 Sekunden als Bestwerte
- **WHEN** der Nutzer 50 Sekunden hält
- **THEN** ist die längste Zeit mit 50 Sekunden ein neuer Rekord, und „Max. Wdh.“ bleibt 60

### Requirement: Vergleich bei Zeit und Strecke

Der beste Satz auf Zeit oder Strecke SHALL der mit dem höchsten Gewicht sein, dann der weitesten Strecke, dann der längsten Dauer. Verglichen MUST er mit dem letzten Training derselben Messart werden. Hat nur einer der beiden Sätze eine Strecke, fehlen Änderung und Richtung.

#### Scenario: Gleiches Gewicht, mehr Strecke
- **GIVEN** Farmer's Walk zuletzt mit 32 kg über 30 m
- **WHEN** das heutige Training 32 kg über 40 m enthält
- **THEN** ist die Änderung +10 m und die Richtung aufwärts

#### Scenario: Strecke gegen Dauer
- **GIVEN** Farmer's Walk zuletzt mit 32 kg über 30 m
- **WHEN** das heutige Training 32 kg für 45 Sekunden enthält
- **THEN** stehen beide Werte ohne Änderung und Richtung

### Requirement: Trainingsanalyse ohne Zeit und Strecke

Misst der jüngste erfasste Block einer Übung im Zeitraum auf Zeit oder Strecke, SHALL die Trainingsanalyse für sie weder Status noch Ermüdung oder Empfehlung ausgeben. Ihre Arbeitssätze MUST in den Wochensätzen zählen. Der Kontext der Übung sagt, dass es dafür keine Empfehlung gibt.

#### Scenario: Unterarmstütz in der Analyse
- **GIVEN** vier Trainings mit je drei Sätzen Unterarmstütz auf Zeit
- **WHEN** die Analyse rechnet
- **THEN** fehlt der Unterarmstütz in den Übungen, und die Wochensätze enthalten seine Sätze
