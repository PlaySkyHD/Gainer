## ADDED Requirements

### Requirement: Strecken bei Export und Löschung

Der Datenexport MUST im Abschnitt `cardioTracks` je Strecke die Session-ID, Offsets, Breiten, Längen und Höhen enthalten, nur eigene, ohne Strecken gelöschter Einheiten. Die Kontolöschung MUST alle Strecken des Kontos entfernen; der Wächtertest MUST `CardioTrack` abdecken.

#### Scenario: Export mit Strecke
- **GIVEN** Nutzer A hat einen Lauf mit Strecke, Nutzer B ebenfalls
- **WHEN** Nutzer A exportiert
- **THEN** enthält `cardioTracks` genau seine Strecke

#### Scenario: Konto gelöscht
- **GIVEN** ein Konto mit Läufen mit Strecke
- **WHEN** ein Admin das Konto löscht
- **THEN** bleibt keine Zeile in `cardio_tracks` mit dessen `UserId`
