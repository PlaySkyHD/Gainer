## ADDED Requirements

### Requirement: Zeit- und Streckensätze im Strava-Text

Der Beschreibungstext eines Krafttrainings SHALL Sätze auf Zeit und Strecke mit ihren Einheiten nennen und gleiche aufeinanderfolgende Sätze zusammenfassen.

#### Scenario: Drei gleiche Haltezeiten
- **GIVEN** ein Training mit drei Sätzen Unterarmstütz zu je 45 Sekunden
- **WHEN** es zu Strava gesendet wird
- **THEN** enthält der Text für den Unterarmstütz „3 × 45 s“
