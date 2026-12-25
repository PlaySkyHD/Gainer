## ADDED Requirements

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

## MODIFIED Requirements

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

Das Ergebnis der Trainingsanalyse SHALL in App, Server und MCP die Algorithmusversion `training-analysis-v4` tragen. v4 brachte die Erholungsbremse und Schlaf aus Apple Health, v3 die Ausrichtung am aktiven Körperziel; v2 brachte die Abrundung des Deloads auf die Gewichtsstufe und die Schlafbremse, das frühere, unversionierte Verhalten gilt als v1.

#### Scenario: Version in der Analyse
- **GIVEN** ein Konto mit beliebigen Trainings
- **WHEN** App oder Server die Trainingsanalyse rechnen
- **THEN** trägt das Ergebnis die Version `training-analysis-v4`
