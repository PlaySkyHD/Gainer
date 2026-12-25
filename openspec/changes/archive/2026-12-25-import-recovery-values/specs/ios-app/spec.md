## ADDED Requirements

### Requirement: Datenschutzseite nennt Erholungswerte

`/datenschutz` MUST Schlaf, Ruhepuls und HRV aus Apple Health als gespeicherte Daten nennen, den Ruhepuls als gelesenen Typ und als Zweck den Vergleich mit dem eigenen Schnitt und die Trainingsempfehlung.

#### Scenario: Erholungswerte genannt
- **WHEN** ein Browser `GET /datenschutz` aufruft
- **THEN** enthält die Seite „Erholung aus Apple Health: Schlaf, Ruhepuls und HRV“ und nennt den Ruhepuls unter „Gelesen“
