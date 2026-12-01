## ADDED Requirements

### Requirement: Hinweis zur Neuberechnung über MCP

`get_nutrition_targets` MUST für die heute gültige berechnete Zielphase `recalculationHint` liefern, wenn die App eine Neuberechnung vorschlägt: Grund, Beginn und Alter der Zielphase sowie Gewichts- oder Umsatzänderung oder neue Alltagsstufe. Der Server rechnet wie die App (Fixture `recalculation-hint.json`) aus den eigenen Daten des Nutzers. Ohne Anlass und bei manuellen Zielen fehlt das Feld; das Ausblenden auf dem Gerät gilt hier nicht.

#### Scenario: Gewicht seit der Berechnung
- **GIVEN** Nutzer A mit einer berechneten Zielphase von vor 20 Tagen aus 80,47 kg und einem Check-in mit 76 kg, Nutzer B mit 99 kg
- **WHEN** die verbundene App von Nutzer A `get_nutrition_targets` aufruft
- **THEN** nennt `recalculationHint` den Grund Gewicht mit −4,47 kg und 20 Tagen, ohne Daten von B

#### Scenario: Manuelles Ziel
- **GIVEN** ein manuelles Ziel
- **WHEN** die App `get_nutrition_targets` aufruft
- **THEN** fehlt `recalculationHint`
