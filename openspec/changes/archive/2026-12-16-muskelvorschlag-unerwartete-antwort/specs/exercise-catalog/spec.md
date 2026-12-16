## MODIFIED Requirements

### Requirement: Kontingent und Fehler

Der Server SHALL KI-Anfragen pro Nutzer und Tag begrenzen und bei Überschreitung 429 mit `daily_budget_exhausted` antworten. Die App MUST Fehler verständlich anzeigen und einen erneuten Versuch anbieten.

#### Scenario: Tageslimit
- **GIVEN** das Tageslimit ist erreicht
- **WHEN** der Nutzer „Mit KI ermitteln“ tippt
- **THEN** zeigt das Sheet „Das Tageslimit für KI-Anfragen ist erreicht. Morgen geht es wieder.“

#### Scenario: Unerwartete Antwort der KI
- **GIVEN** der Anbieter liefert eine Antwort ohne lesbaren Ausgabetext
- **WHEN** der Nutzer „Mit KI ermitteln“ tippt
- **THEN** antwortet der Server mit 502 `invalid_provider_response`, und das Sheet bietet einen erneuten Versuch an
