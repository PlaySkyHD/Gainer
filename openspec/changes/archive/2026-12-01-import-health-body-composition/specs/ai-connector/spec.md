## ADDED Requirements

### Requirement: Körperzusammensetzung im Überblick über MCP

`get_overview` SHALL je Messgröße (Körperfett in Prozent, fettfreie Masse in kg) den letzten Wert des Zeitraums mit Datum, die Veränderung seit der ersten Messung im Zeitraum und die Reihe der Tage mit Messung liefern. Fehlt eine Messgröße, MUST ihr Wert `null` sein, nie 0; ohne Messung im Zeitraum ist der Block `null`.

#### Scenario: Überblick mit Körperzusammensetzung
- **GIVEN** Nutzer A hat im Zeitraum zwei Messungen mit 23,8 % und 23,0 % Körperfett, Nutzer B eigene Messungen
- **WHEN** die verbundene App von Nutzer A `get_overview` aufruft
- **THEN** enthält die Antwort 23,0 % als letzten Wert mit Datum, −0,8 als Veränderung und beide Tage in der Reihe, ohne Werte von B
