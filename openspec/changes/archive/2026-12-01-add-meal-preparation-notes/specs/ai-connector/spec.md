## ADDED Requirements

### Requirement: Zubereitung von Gerichten über MCP

`list_saved_meals` MUST je Gericht `preparationNotes` liefern. `save_saved_meal` SHALL den optionalen Parameter `preparationNotes` (höchstens 4.000 Zeichen, leer löscht) setzen; ohne Angabe MUST der vorhandene Wert erhalten bleiben. Ändert sich der Wert, MUST die Rückfrage das nennen.

#### Scenario: Zubereitung setzen und erhalten
- **GIVEN** Nutzer A hat ein Gericht ohne Zubereitung, Nutzer B ein Gericht mit Zubereitung
- **WHEN** die verbundene App von Nutzer A `save_saved_meal` mit `preparationNotes` „190 °C, 26 Min.“ aufruft und der Nutzer bestätigt
- **THEN** liefert `list_saved_meals` den Text für A, und B bleibt unverändert
- **AND** ein weiterer Aufruf nur mit neuem Namen lässt den Text unverändert
