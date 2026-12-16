## ADDED Requirements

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

## MODIFIED Requirements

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

### Requirement: Version der Trainingsanalyse

Das Ergebnis der Trainingsanalyse SHALL in App, Server und MCP die Algorithmusversion `training-analysis-v3` tragen. Sie umfasst die Ausrichtung am aktiven Körperziel; v2 brachte die Abrundung des Deloads auf die Gewichtsstufe und die Schlafbremse, das frühere, unversionierte Verhalten gilt als v1.

#### Scenario: Version in der Analyse
- **GIVEN** ein Konto mit beliebigen Trainings
- **WHEN** App oder Server die Trainingsanalyse rechnen
- **THEN** trägt das Ergebnis die Version `training-analysis-v3`

