## ADDED Requirements

### Requirement: Berührungen fremder Ansichten

Die App SHALL nur Berührungen verarbeiten, die in ihrer Flutter-Ansicht oder einer darin liegenden Plattformansicht begonnen haben. Berührungen, die iOS aus einer nativen Ansicht darüber (etwa Kamera oder Barcode-Scanner) weiterreicht, MUST in jeder Phase ohne Wirkung bleiben.

#### Scenario: Tipp in der Kamera
- **GIVEN** die Kamera liegt über der App
- **WHEN** iOS eine in der Kamera begonnene Berührung an die App weiterreicht
- **THEN** reagiert die App darunter nicht

#### Scenario: Berührung einer Plattformansicht
- **GIVEN** eine Seite mit eingebetteter Karte
- **WHEN** der Nutzer die Karte berührt
- **THEN** verarbeitet die App Beginn, Bewegung und Ende dieser Berührung
