## ADDED Requirements

### Requirement: Umgebungsneutrale Regeln und Skills
Regeln und Skills unter `.agents/` SHALL für alle Mitwirkenden gelten und keine Host-Pfade oder Schritte für eine bestimmte Maschine oder Agent-Umgebung enthalten. Die Retro SHALL ihre Vorschläge vor dem Anlegen darauf prüfen.

#### Scenario: Retro-Vorschlag mit Host-Angabe
- **GIVEN** ein Retro-Finding, dessen Vorschlag einen Host-Pfad oder einen Schritt nur für eine bestimmte Maschine oder Agent-Umgebung enthält
- **WHEN** die Retro in Schritt 4 den vorgeschlagenen Text prüft
- **THEN** formuliert sie den Vorschlag umgebungsneutral oder verwirft den rein umgebungsspezifischen Teil, bevor sie das Issue anlegt
