# nutrition-day-templates

## ADDED Requirements

### Requirement: Uhrzeit übernommener Einträge

Vorlagen SHALL keine Uhrzeiten speichern. Beim Anwenden einer Vorlage MUST jeder übernommene Eintrag die Standardzeit seiner Mahlzeit erhalten, in App und MCP.

#### Scenario: Vorlage anwenden
- **GIVEN** die Vorlage „Trainingstag“ mit Haferflocken im Frühstück und Reis im Abendessen
- **WHEN** der Nutzer sie heute um 13:00 anwendet
- **THEN** tragen die Haferflocken 08:00 und der Reis 19:00
