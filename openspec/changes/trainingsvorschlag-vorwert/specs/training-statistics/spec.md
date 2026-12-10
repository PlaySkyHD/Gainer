## ADDED Requirements

### Requirement: Schlafbremse der Empfehlung

Ist die Empfehlung „Gewicht erhöhen“ und nennt der Check-in vom Tag der Analyse (`today`) höchstens 360 Minuten Schlaf, SHALL die Analyse stattdessen „Gewicht halten“ mit Gewicht und Wiederholungen des letzten Topsatzes empfehlen, die Schlafdauer nennen und begründen: „Gewicht halten: letzte Nacht 5 h 40 min Schlaf (6 h oder weniger).“ Ohne Check-in oder Schlafwert MUST sie nicht bremsen. Andere Empfehlungen MUST unverändert bleiben. Die Bremse ist eine konservative Gainer-Heuristik.

#### Scenario: Kurze Nacht
- **GIVEN** die letzte Einheit Bankdrücken war 3 × 12 bei 90 kg, und der Check-in von heute nennt 340 Minuten Schlaf
- **WHEN** die Analyse rechnet
- **THEN** empfiehlt sie „Gewicht halten“ mit 90 kg und 12 Wdh., nennt 340 Minuten Schlaf und begründet „Gewicht halten: letzte Nacht 5 h 40 min Schlaf (6 h oder weniger).“

#### Scenario: Grenze der Bremse
- **GIVEN** dieselbe Einheit, und der Check-in von heute nennt genau 360 bzw. 361 Minuten Schlaf
- **WHEN** die Analyse rechnet
- **THEN** empfiehlt sie bei 360 Minuten „Gewicht halten“ mit 90 kg × 12 und bei 361 Minuten „Gewicht erhöhen“ auf 92,5 kg × 6

#### Scenario: Fehlender Schlafwert
- **GIVEN** dieselbe Einheit, und es gibt heute keinen Check-in oder einen Check-in ohne Schlaf
- **WHEN** die Analyse rechnet
- **THEN** empfiehlt sie „Gewicht erhöhen“ auf 92,5 kg × 6 und nennt keine Schlafdauer

#### Scenario: Wiederholungen steigern bleibt
- **GIVEN** die letzte Einheit lag im Bereich 6–12 unter dem oberen Ende, und der Check-in von heute nennt 300 Minuten Schlaf
- **WHEN** die Analyse rechnet
- **THEN** bleibt die Empfehlung „Wiederholungen steigern“ unverändert und nennt keine Schlafdauer

### Requirement: Version der Trainingsanalyse

Das Ergebnis der Trainingsanalyse SHALL in App, Server und MCP die Algorithmusversion `training-analysis-v2` tragen. Sie umfasst die Abrundung des Deloads auf die Gewichtsstufe und die Schlafbremse; das frühere, unversionierte Verhalten gilt als v1.

#### Scenario: Version in der Analyse
- **GIVEN** ein Konto mit beliebigen Trainings
- **WHEN** App oder Server die Trainingsanalyse rechnen
- **THEN** trägt das Ergebnis die Version `training-analysis-v2`
