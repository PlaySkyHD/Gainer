## ADDED Requirements

### Requirement: Übungskontext und Alternativen über MCP

Der MCP-Server SHALL die lesenden Tools `get_exercise_context(exerciseId oder name, period, sessions)` und `get_exercise_alternatives(exerciseId, limit)` anbieten, die Kontext und Alternativen wie die App liefern; die Analyse im Kontext MUST ohne Einzeleinheiten kommen. Die Beschreibungen MUST die Regeln nennen. Fremde oder unbekannte Übungen, mehrdeutige oder zu lange Namen, der Zeitraum `all` und Grenzen außerhalb von 1 bis 20 MUST einen Tool-Fehler ergeben.

#### Scenario: Kontext der eigenen Übung
- **GIVEN** Nutzer A hat eine eigene Brustübung dreimal trainiert und an zweiter Stelle eines aktiven Plans mit 4 Arbeitssätzen, Nutzer B hat eine eigene Brustübung
- **WHEN** die verbundene App von Nutzer A `get_exercise_context` mit der ID oder dem Namen in anderer Schreibweise aufruft
- **THEN** enthält die Antwort den Plan mit Position 2 und 4 Arbeitssätzen, drei Einheiten mit der neuesten zuerst und Brust mit 100 % Anteil

#### Scenario: Name mit vielen Treffern
- **GIVEN** Nutzer A hat neben der aktiven Übung „Schrägbank Kontext“ eine archivierte gleichen Namens und elf Übungen, deren Name ihn enthält
- **WHEN** die verbundene App `get_exercise_context` mit „schrägbank kontext“ aufruft
- **THEN** liefert das Tool die aktive Übung; „Kontext“ allein ergibt einen Fehler, der die Treffer mit ID nennt

#### Scenario: Alternativen ohne fremde Übungen
- **WHEN** die verbundene App von Nutzer A `get_exercise_alternatives` für ihre Brustübung aufruft
- **THEN** enthält die Antwort ihre zweite Brustübung, aber weder die Übung selbst noch die Übung von B

#### Scenario: Fremde Übung
- **WHEN** die verbundene App von Nutzer A eines der Tools mit der Übung von B aufruft
- **THEN** meldet das Tool einen Fehler statt Daten

## MODIFIED Requirements

### Requirement: Trainingsanalyse über MCP

Der MCP-Server SHALL das lesende Tool `get_training_analysis(period, exerciseId?)` anbieten, das die Trainingsanalyse der App für 4 Wochen, 3 Monate (Standard) oder 1 Jahr liefert: je Übung Einheiten, Trends, Status, Ermüdungssignale, Empfehlung mit Text und Alternativen sowie Gründe, dazu den Gesamtteil. Die Beschreibung MUST Regeln und Schwellen nennen und sagen, dass die Empfehlungen keine medizinische Beratung sind.

#### Scenario: Analyse des Nutzers
- **GIVEN** Nutzer A hat eine eigene Übung in drei Trainings gesteigert, zuletzt 3 × 12 bei 65 kg, Nutzer B hat eine eigene Übung trainiert
- **WHEN** die verbundene App von Nutzer A `get_training_analysis` aufruft
- **THEN** enthält die Antwort nur die Übung von A mit Status `Progressing`, der Empfehlung `IncreaseWeight` auf 67,5 kg ohne Alternativen und ohne Gründe

#### Scenario: Fremde Übung und unbegrenzter Zeitraum
- **WHEN** die verbundene App von Nutzer A `get_training_analysis` mit der Übung von B oder mit dem Zeitraum `all` aufruft
- **THEN** meldet das Tool einen Fehler statt Daten
