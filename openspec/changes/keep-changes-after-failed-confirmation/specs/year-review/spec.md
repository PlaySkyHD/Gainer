# Spec Delta

## ADDED Requirements

### Requirement: Gleichzeitige Änderungen an Bestätigungen

Scheitert das Speichern einer Bestätigung oder eines „Rückgängig“, SHALL der offene Rückblick für alle anderen Sätze den gespeicherten Stand zeigen, auch wenn sich dieser währenddessen geändert hat.

#### Scenario: Andere Bestätigung während eines Fehlers
- **GIVEN** Satz A wird noch gespeichert, und der Nutzer tippt im neu geöffneten Rückblick bei Satz B „Stimmt so“
- **WHEN** A gespeichert wird und B scheitert
- **THEN** zählt A im offenen Rückblick mit, und B bleibt offen
