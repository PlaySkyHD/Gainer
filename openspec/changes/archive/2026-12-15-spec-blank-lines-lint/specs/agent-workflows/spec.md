## ADDED Requirements

### Requirement: Leerzeile vor Überschriften der Hauptspecs prüfen
`scripts/lint.sh` SHALL mit der Prüfung `spec-blank-lines` jede Überschrift `##` bis `####` in `openspec/specs/*/spec.md` außerhalb von Codeblöcken melden, deren Vorzeile nicht leer ist, als `Datei:Zeile: Überschrift`, und dann mit `Failed: spec-blank-lines` und Exit 1 enden; die erste Zeile einer Datei ist ausgenommen. `batch-delivery.md` SHALL im Absatz zu `merge=union` auf diese Prüfung verweisen.

#### Scenario: Union-Merge ohne Trennzeile
- **GIVEN** nach einem lokalen Main-Merge folgt `### Requirement:` direkt auf eine Szenariozeile
- **WHEN** `scripts/lint.sh` läuft
- **THEN** nennt es Datei und Zeile und endet mit `Failed: spec-blank-lines` und Exit 1

#### Scenario: Codeblock und erste Zeile
- **GIVEN** eine Überschrift in Zeile 1 und eine in einem Codeblock
- **WHEN** `scripts/lint.sh` läuft
- **THEN** meldet `spec-blank-lines` keine davon
