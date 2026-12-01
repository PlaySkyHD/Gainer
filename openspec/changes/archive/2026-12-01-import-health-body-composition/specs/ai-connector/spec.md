## ADDED Requirements

### Requirement: Körperzusammensetzung über MCP

`list_check_ins` SHALL je Check-in Körperfett in Prozent (`bodyFatPercent`) und Magermasse in kg (`leanBodyMassKg`) liefern. `get_overview` SHALL je Messgröße den letzten Wert mit Datum, die Veränderung im Zeitraum und die Reihe der Tage mit Messung liefern. Fehlt eine Messung, MUST der Wert `null` sein, nie 0; die Reihe enthält nur Tage mit Messung, ohne Messung im Zeitraum ist der Block `null`. `save_check_in` MUST gespeicherte Waagenwerte behalten.

#### Scenario: Check-ins mit Waagenwerten
- **GIVEN** Nutzer A hat am 1. Dezember 23,0 % Körperfett und 62,79 kg Magermasse, am 30. November nur ein Gewicht; Nutzer B hat am 1. Dezember Waagenwerte
- **WHEN** die verbundene App von Nutzer A `list_check_ins` für diese Tage aufruft
- **THEN** enthält der Check-in vom 1. Dezember beide Werte, der vom 30. November `null` für beide, und Werte von B erscheinen nicht

#### Scenario: Überblick mit Körperzusammensetzung
- **GIVEN** Nutzer A hat im Zeitraum zwei Messungen mit 23,8 % und 23,0 % Körperfett
- **WHEN** die verbundene App `get_overview` aufruft
- **THEN** enthält die Antwort 23,0 % als letzten Wert mit Datum, −0,8 als Veränderung und beide Tage in der Reihe

#### Scenario: Korrektur behält Waagenwerte
- **GIVEN** ein Check-in mit Körperfett und Magermasse
- **WHEN** die verbundene App mit `save_check_in` das Gewicht korrigiert
- **THEN** bleiben Körperfett und Magermasse erhalten
