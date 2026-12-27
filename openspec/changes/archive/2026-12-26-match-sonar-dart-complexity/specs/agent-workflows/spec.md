## ADDED Requirements

### Requirement: Sonar-Zählweise für ?: in Bedingungen und when
Die lokale S3776-Prüfung in `tools/dart-complexity` SHALL ein `?:` in der Bedingung eines `if` oder eines anderen `?:` je umschließender Bedingung eine Ebene tiefer zählen und für `when` keinen Punkt vergeben. Nicht an Sonar-Befunden beobachtete Fälle, etwa `?:` im Kopf einer Schleife oder eines `switch`, SHALL sie unverändert nach dem Paket zählen und im Code als solche nennen.

#### Scenario: Regression aus PR #1296
- **GIVEN** `mergeForeignChange` im Stand `c949e1b3` mit einem `?:` in einer `if`-Bedingung
- **WHEN** die Werkzeugtests laufen
- **THEN** misst der Check wie Sonar 16 und meldet einen Verstoß

#### Scenario: Muster mit when
- **GIVEN** eine Funktion mit 15 Punkten, davon keiner aus einem zusätzlichen `when`
- **WHEN** der Check läuft
- **THEN** bleibt sie bei 15 und wird nicht gemeldet
