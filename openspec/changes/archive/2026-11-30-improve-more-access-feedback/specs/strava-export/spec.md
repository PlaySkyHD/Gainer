## ADDED Requirements

### Requirement: Strava-Verbindung mit Rückmeldung

„Verbindung trennen“ SHALL rot sein. Erfolgreiches Verbinden und Trennen SHALL kurz bestätigt werden (Haptik und VoiceOver-Ansage). Ist Strava auf dem Server nicht eingerichtet oder das Gerät offline, MUST „Mit Strava verbinden“ sichtbar deaktiviert sein und die Fußnote den Grund nennen. Ein Ladefehler beim Öffnen SHALL ohne Fehler-Haptik angesagt werden.

#### Scenario: Strava getrennt
- **GIVEN** ein mit Strava verbundenes Konto
- **WHEN** der Nutzer „Verbindung trennen“ tippt und die rote Rückfrage bestätigt
- **THEN** wird getrennt und „Strava getrennt“ bestätigt

#### Scenario: Strava nicht eingerichtet
- **GIVEN** Strava ist auf dem Server nicht eingerichtet
- **WHEN** der Nutzer den Strava-Screen öffnet
- **THEN** ist „Mit Strava verbinden“ blass und für VoiceOver deaktiviert
