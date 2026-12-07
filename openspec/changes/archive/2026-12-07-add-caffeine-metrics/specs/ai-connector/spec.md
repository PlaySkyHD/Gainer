## ADDED Requirements

### Requirement: Koffein-Kennzahlen über MCP

`get_caffeine_timeline` SHALL das Feld `summary` mit `averageLevelMilligrams`, `nightsOverTolerance`, `nightsCounted`, `daysNeverZero`, `daysCounted`, `averageDailyTotalMilligrams` und `daysWithCaffeine` liefern, berechnet wie die App für [max(`from`, frühester Koffein-Tag), min(Tag nach `through`, jetzt)); `summary` MUST null sein, wenn das Intervall leer ist, und nur Daten des angemeldeten Nutzers nutzen.

#### Scenario: Kennzahlen über MCP
- **GIVEN** Server-Uhr Mittwoch 12:00; Nutzer A hat Montag 300 mg und Dienstag 100 mg um 08:00, Halbwertszeit 5 h, Schlafenszeit 23:00, Toleranz 30 mg; Nutzer B hat eigenes Koffein
- **WHEN** die verbundene App von Nutzer A `get_caffeine_timeline` von Montag bis Sonntag aufruft
- **THEN** liefert `summary` 48, 1 von 2 Nächten, 1 von 2 Tagen, 200 mg an 2 Tagen und keine Werte von Nutzer B

#### Scenario: Leerer Zeitraum
- **GIVEN** der gewählte Zeitraum liegt vollständig vor dem ersten Koffein-Tag oder in der Zukunft
- **WHEN** die verbundene App `get_caffeine_timeline` aufruft
- **THEN** ist `summary` null
