## ADDED Requirements

### Requirement: Duplicate-Status mit Original-Issue
`set_issue_status.py --status Duplicate` SHALL ein offenes Issue nur mit `--duplicate-of <n>` per `closeIssue` mit `stateReason: DUPLICATE` und der Node-ID des Originals im selben Repository schließen und danach `CLOSED`, Status Duplicate und das Original bestätigen. Fehlt das Argument oder ist das Issue mit anderem Status geschlossen, SHALL es mit Exit 2 ohne Schreiben enden, bei Selbstverweis oder `--duplicate-of` mit anderem Ziel mit Exit 1. Ein bestehendes Duplikat SHALL es nur bestätigen.

#### Scenario: Bündelung schließt Duplikat
- **GIVEN** ein eigenes offenes Issue soll in einem führenden Issue aufgehen
- **WHEN** der Helfer mit `--status Duplicate --duplicate-of <führendes Issue>` läuft
- **THEN** ruft er `closeIssue` mit beiden Node-IDs auf, liest neu und meldet `CLOSED`, Status Duplicate und das Original.

#### Scenario: Fehlendes Original blockiert
- **GIVEN** ein offenes Issue
- **WHEN** der Helfer `--status Duplicate` ohne `--duplicate-of` erhält
- **THEN** endet er mit Exit 2 und `blocked-status`, ohne zu schreiben.

#### Scenario: Bestehendes Duplikat wird nur bestätigt
- **GIVEN** das Issue ist bereits als Duplicate geschlossen
- **WHEN** der Helfer `--status Duplicate` ohne `--duplicate-of` oder mit dem vermerkten Original erhält
- **THEN** schreibt er nicht und meldet `unchanged` mit dem vermerkten Original; ein abweichendes `--duplicate-of` endet mit Exit 1.

#### Scenario: Selbstverweis abgelehnt
- **GIVEN** `--duplicate-of` nennt dieselbe Nummer wie `--issue`
- **WHEN** der Helfer läuft
- **THEN** endet er mit Exit 1, ohne GitHub zu lesen oder zu schreiben.
