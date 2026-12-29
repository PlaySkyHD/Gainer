## ADDED Requirements

### Requirement: Wiederholungsziel über MCP

`get_training_plan` MUST das Wiederholungsziel je Eintrag liefern; `save_training_plan` MUST es nach Bestätigung setzen und entfernen und ein weggelassenes behalten. `get_training_analysis` SHALL optional einen eigenen Plan annehmen, einen fremden oder unbekannten ablehnen und wie `get_exercise_context` je Übung den Plan des Ziels und eine fehlende Einheit daraus nennen.

#### Scenario: Ziel setzen und entfernen
- **GIVEN** Nutzer A hat einen Plan mit 3 Sätzen Bankdrücken
- **WHEN** sein Assistent das Ziel 8–10 setzt, A bestätigt und der Assistent es später ebenso entfernt
- **THEN** nennt die Rückfrage „3 Sätze, Ziel 8–10 Wdh.“, `get_training_plan` liefert erst 8 und 10 und danach kein Ziel

#### Scenario: Analyse mit Plan
- **GIVEN** Nutzer A hat Bankdrücken in einem aktiven Plan mit Ziel 8–10 und zuletzt 3 × 10 mit 80 kg trainiert, Nutzer B hat eigene Pläne
- **WHEN** A `get_training_analysis` aufruft und B dasselbe mit der Plan-ID von A versucht
- **THEN** erhält A `IncreaseWeight` auf 82,5 kg mit 8 Wdh. und die Plan-ID, B nur einen Fehler

## MODIFIED Requirements

### Requirement: Trainingsanalyse über MCP

Der MCP-Server SHALL das lesende Tool `get_training_analysis(period, exerciseId?)` anbieten, das die Trainingsanalyse der App für 4 Wochen, 3 Monate (Standard) oder 1 Jahr liefert: Algorithmusversion, je Übung Einheiten, Trends, Status, Ermüdungssignale, Empfehlung mit Text, Bremswerten und Alternativen sowie Gründe, dazu den Gesamtteil. Die Beschreibung MUST Regeln und Schwellen samt Deload-Abrundung und Bremsen nennen und sagen, dass die Empfehlungen keine medizinische Beratung sind.

#### Scenario: Analyse des Nutzers
- **GIVEN** Nutzer A hat eine eigene Übung in drei Trainings gesteigert, zuletzt 3 × 12 bei 65 kg, Nutzer B hat eine eigene Übung trainiert
- **WHEN** die verbundene App von Nutzer A `get_training_analysis` aufruft
- **THEN** enthält die Antwort nur die Übung von A mit Status `Progressing`, der Empfehlung `IncreaseWeight` auf 67,5 kg ohne Alternativen und ohne Gründe

#### Scenario: Fremde Übung und unbegrenzter Zeitraum
- **WHEN** die verbundene App von Nutzer A `get_training_analysis` mit der Übung von B oder mit dem Zeitraum `all` aufruft
- **THEN** meldet das Tool einen Fehler statt Daten

#### Scenario: Version und Schlafbremse
- **GIVEN** Nutzer A hat zuletzt 3 × 12 bei 65 kg trainiert und heute einen Check-in mit 340 Minuten Schlaf, Nutzer B hat heute 300 Minuten eingetragen
- **WHEN** die verbundene App von Nutzer A `get_training_analysis` aufruft
- **THEN** trägt die Antwort `training-analysis-v5`, und die Empfehlung ist `KeepWeight` mit 65 kg × 12 und `SleepMinutes` 340

#### Scenario: Erholungsbremse über MCP
- **GIVEN** Nutzer A hat zuletzt 3 × 12 bei 65 kg trainiert, und Ruhepuls 62 bpm und HRV 38 ms von heute sind beide auffällig schlechter als sein Schnitt
- **WHEN** die verbundene App von Nutzer A `get_training_analysis` aufruft
- **THEN** ist die Empfehlung `KeepWeight` mit 65 kg × 12, beiden Werten und beiden Schnitten

### Requirement: Körperziel in der Trainingsanalyse über MCP

`get_training_analysis` und `get_exercise_context` MUST das aktive Körperziel des angemeldeten Nutzers aus derselben Lesetransaktion wie die Trainings verwenden und das berücksichtigte Ziel nennen. Die Beschreibung von `get_training_analysis` SHALL die Körperziel-Regeln samt −10-%-Heuristik, `Holding` und `Hold` nennen.

#### Scenario: Körperziel Cut
- **GIVEN** Nutzer A hat ein aktives Cut-Ziel und eine eigene Übung, die seit mindestens vier Einheiten bei 3 × 8 mit 60 kg stagniert; Nutzer B hat dieselben Trainings, ein beendetes Cut-Ziel und ein aktives Bulk-Ziel
- **WHEN** die verbundenen Apps von A und B `get_training_analysis` und `get_exercise_context` für ihre Übung aufrufen
- **THEN** liefern beide Tools für A `BodyGoal` `Cut`, Status `Holding` und Empfehlung `Hold` mit 60 kg × 8, für B `BodyGoal` `Bulk`, Status `Stagnating` und `ChangeStimulus`; die Analyse trägt Version `training-analysis-v5`
