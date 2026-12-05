## MODIFIED Requirements

### Requirement: Python-Sonar-Regeln für Agent-Skripte
Die Sonar-Liste in `.agents/instructions/agent-config.instructions.md` SHALL neben S3776 und `python:S5778` die in Agent-Skripten beobachteten Regeln `pythonsecurity:S8705`, `python:S6353`, `python:S1192`, `python:S8786`/`python:S6019`, `python:S2190` und `python:S3516` je mit konkreter Abhilfe nennen. Verweise auf Vorbilder SHALL auf Code zeigen, der auf `main` existiert. Die Abhilfen SHALL Rekursion mit klarem Abbruch, benötigte Rückgabewerte und verschiedene CLI-Exitcodes nicht verbieten.

#### Scenario: Agent schreibt ein Python-Skript mit Git-Aufruf und Regex
- **GIVEN** ein Agent bearbeitet eine Datei unter `scripts/**` oder `.agents/skills/*/scripts/*.py`
- **WHEN** die Instruction `agent-config` geladen wird
- **THEN** nennt ihre Sonar-Liste S8705 (Refs über stdin, Vorbild `resolve_commit`), S6353 (`\d` statt `[0-9]`), S1192 (Literal ab drei Vorkommen als Konstante) und S8786/S6019 (disjunkte Regex-Klassen, Vorbild `_HEADING`/`_BULLET`)

#### Scenario: Agent durchläuft einen Baum rekursiv
- **GIVEN** ein Agent schreibt in einem Agent-Skript eine Funktion, die Kinderknoten über eine rekursive Comprehension ohne expliziten Abbruch sammelt
- **WHEN** die Instruction `agent-config` geladen wird
- **THEN** nennt ihre Sonar-Liste direkt nach S8786/S6019 die Regel S2190 mit der Abhilfe iterative Arbeitsliste und Vorbild `nested_blocks` in `scripts/pr_wait.py`, ohne Rekursion mit erkennbarem Abbruch pauschal zu verbieten

#### Scenario: Agent schreibt einen SessionStart-Hook mit Warnpfad
- **GIVEN** ein Agent schreibt einen Hook, dessen `main` im Warn- und im Normalpfad denselben Wert zurückgibt und dessen Rückgabe niemand auswertet
- **WHEN** die Instruction `agent-config` geladen wird
- **THEN** nennt ihre Sonar-Liste die Regel S3516 mit der Abhilfe `main` ohne Wert-Rückgabe, Aufruf nur über `main()` und Subprozess-Prüfung auf Exit 0, Vorbild `main` in `.agents/hooks/stale_checkout_notice.py`, und hält fest, dass benötigte Rückgabewerte und unterschiedliche CLI-Exitcodes erhalten bleiben
