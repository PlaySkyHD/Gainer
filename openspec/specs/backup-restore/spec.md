# backup-restore Specification

## Purpose
Legt fest, wie der Backup-Job das restic-Repository im S3-Ziel prüft, anlegt und bei falscher Konfiguration abbricht.

## Requirements

### Requirement: Repository-Prüfung vor dem Backup
Der Backup-Job SHALL das restic-Repository vor dem Datenbank-Dump mit einer Zeitgrenze von 60 Sekunden prüfen und die Meldungen von restic ausgeben. Er SHALL `restic init` nur ausführen, wenn restic meldet, dass das Repository nicht existiert (Exit-Code 10). Bei jedem anderen Fehler oder bei Zeitüberschreitung SHALL der Job ohne `restic init` mit einem Exit-Code ungleich 0 abbrechen.

#### Scenario: Nicht existierender Bucket
- **WHEN** `RESTIC_REPOSITORY` auf einen Bucket zeigt, den es nicht gibt
- **THEN** endet der Backup-Job nach höchstens etwa einer Minute mit einem Exit-Code ungleich 0, die Ausgabe enthält die Meldung von restic, und der Bucket wird nicht angelegt

#### Scenario: Leeres, erreichbares Ziel
- **WHEN** der Bucket existiert, aber noch kein Repository enthält
- **THEN** legt der Backup-Job das Repository an und sichert

#### Scenario: Bestehendes Repository
- **WHEN** das Repository bereits existiert
- **THEN** sichert der Backup-Job ohne `restic init`
