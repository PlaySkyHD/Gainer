## ADDED Requirements

### Requirement: Duplicate-Status mit Original-Issue
`set_issue_status.py --status Duplicate` SHALL `--duplicate-of <n>` verlangen und das offene Issue per `closeIssue` mit `stateReason: DUPLICATE` und der Node-ID des Originals im selben Repository schließen. Fehlt das Argument oder ist das Issue bereits geschlossen, SHALL es mit Exit 2 ohne Schreiben enden; ein Original gleich dem Issue oder `--duplicate-of` bei anderem Ziel SHALL mit Exit 1 ohne Schreiben enden. Danach SHALL es `CLOSED`, Status Duplicate und das Original bestätigen.

#### Scenario: Bündelung schließt Duplikat
- **GIVEN** ein eigenes offenes Issue soll in einem führenden Issue aufgehen
- **WHEN** der Helfer mit `--status Duplicate --duplicate-of <führendes Issue>` läuft
- **THEN** ruft er `closeIssue` mit beiden Node-IDs auf, liest neu und meldet `CLOSED`, Status Duplicate und das Original.

#### Scenario: Fehlendes Original blockiert
- **GIVEN** ein offenes Issue
- **WHEN** der Helfer `--status Duplicate` ohne `--duplicate-of` erhält
- **THEN** endet er mit Exit 2 und `blocked-status`, ohne zu schreiben.

#### Scenario: Selbstverweis abgelehnt
- **GIVEN** `--duplicate-of` nennt dieselbe Nummer wie `--issue`
- **WHEN** der Helfer läuft
- **THEN** endet er mit Exit 1, ohne GitHub zu lesen oder zu schreiben.
