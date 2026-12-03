## ADDED Requirements

### Requirement: Python-Sonar-Regeln für Agent-Skripte
Die Sonar-Liste in `.agents/instructions/agent-config.instructions.md` SHALL neben S3776 und `python:S5778` die in Agent-Skripten beobachteten Regeln `pythonsecurity:S8705`, `python:S6353`, `python:S1192` und `python:S8786`/`python:S6019` je mit konkreter Abhilfe nennen. Verweise auf Vorbilder SHALL auf Code zeigen, der auf `main` existiert.

#### Scenario: Agent schreibt ein Python-Skript mit Git-Aufruf und Regex
- **GIVEN** ein Agent bearbeitet eine Datei unter `scripts/**` oder `.agents/skills/*/scripts/*.py`
- **WHEN** die Instruction `agent-config` geladen wird
- **THEN** nennt ihre Sonar-Liste S8705 (Refs über stdin, Vorbild `resolve_commit`), S6353 (`\d` statt `[0-9]`), S1192 (Literal ab drei Vorkommen als Konstante) und S8786/S6019 (disjunkte Regex-Klassen, Vorbild `_HEADING`/`_BULLET`)
