## ADDED Requirements

### Requirement: Datenschutzseite nennt ihren Stand

Die Seite `/datenschutz` MUST „Stand: <Tag>. <Monat> <Jahr>“ mit dem Datum der letzten inhaltlichen Änderung ihres Textes nennen.

#### Scenario: Stand nach den Nutzungssummen
- **GIVEN** der Text wurde zuletzt am 27. Dezember 2026 inhaltlich geändert
- **WHEN** ein Browser `GET /datenschutz` aufruft
- **THEN** zeigt die Seite „Stand: 27. Dezember 2026“
