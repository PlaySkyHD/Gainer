## ADDED Requirements

### Requirement: Merge-Base als Basis des Review-Briefs
`review_brief.py` SHALL als Basis des Briefs die Merge-Base der übergebenen Basis und des Heads verwenden. Dateiliste, gelöschte Dateien, die genannte Basis-SHA und der Diff-Befehl im Brief SHALL sich auf diese Merge-Base beziehen. Haben Basis und Head keinen gemeinsamen Vorfahren, SHALL das Skript mit Exit 1 und einer Meldung auf stderr enden, ohne einen Brief auszugeben.

#### Scenario: Abgezweigter Branch
- **GIVEN** `main` hat nach der Abzweigung eines Branches einen eigenen Commit mit der Datei `mainonly.txt`, und der Branch ändert `own.txt`
- **WHEN** der Agent `review_brief.py --base main --head <branch-head> --level low` aufruft
- **THEN** nennt der Brief als Basis und im Diff-Befehl die SHA von `git merge-base main <branch-head>`, listet `own.txt` und nicht `mainonly.txt`

#### Scenario: Basis ist Vorfahr
- **GIVEN** die übergebene Basis ist bereits Vorfahr des Heads
- **WHEN** der Agent das Skript aufruft
- **THEN** nennt der Brief die übergebene Basis-SHA unverändert als Basis

#### Scenario: Kein gemeinsamer Vorfahr
- **GIVEN** Basis und Head stammen aus zwei Historien ohne gemeinsamen Commit
- **WHEN** der Agent das Skript aufruft
- **THEN** endet es mit Exit 1 und einer Meldung auf stderr, ohne einen Brief auszugeben
