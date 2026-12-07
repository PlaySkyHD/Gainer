## ADDED Requirements

### Requirement: Coverage-Gate und Testregeln für Agent-Skripte
Die Instruction `.agents/instructions/agent-config.instructions.md` SHALL das Sonar-Gate von 80 % Coverage neuer Zeilen und getrennt davon `fail_under = 80` in `.coveragerc-skills` für den Gesamtbericht nennen. Sie SHALL festhalten, dass Subprozess-Läufe nicht gemessen werden, Tests neue Skripte über `main(argv)` aufrufen (Vorbild `run_script`) und lokal mit `COVERAGE_FILE` im Temp-Verzeichnis gemessen wird. Die Sonar-Liste SHALL `python:S1871` und `python:S5906` mit Abhilfe nennen.

#### Scenario: Agent schreibt einen Test für ein neues Agent-Skript
- **GIVEN** ein Agent schreibt unter `tests/skills/` einen Test für ein neues Skript unter `.agents/skills/*/scripts/`
- **WHEN** die Instruction `agent-config` geladen wird
- **THEN** nennt sie das Gate für neue Zeilen, den Aufruf über `main(argv)` mit höchstens einem Subprozess-Test für den CLI-Einstieg, das Vorbild `run_script` in `tests/skills/test_review_brief.py` und `COVERAGE_FILE` im Temp-Verzeichnis, ohne Host-Pfad

#### Scenario: Agent schreibt gleiche Zweige und eine Vergleichs-Assertion
- **GIVEN** ein Agent schreibt zwei `if`/`elif`-Zweige mit identischem Rumpf und `assertTrue(a <= b)`
- **WHEN** die Instruction `agent-config` geladen wird
- **THEN** nennt ihre Sonar-Liste `python:S1871` mit der Abhilfe, die Zweige zu einer Bedingung zusammenzuführen, und `python:S5906` mit der Abhilfe `assertLessEqual(a, b)`

### Requirement: Lokale Coverage-Daten bleiben außerhalb von Commits
Das Repository SHALL `.coverage` in `.gitignore` ausschließen, damit eine lokale Messung der Skill-Tests ohne `COVERAGE_FILE` keine Datendatei in Commits einbringt.

#### Scenario: Lokale Messung ohne COVERAGE_FILE
- **GIVEN** ein Agent führt im Repo-Root `python3 -m coverage run --rcfile=.coveragerc-skills -m unittest tests/skills/test_review_brief.py` ohne `COVERAGE_FILE` aus
- **WHEN** er danach `git status --short` prüft oder `git add -A` ausführt
- **THEN** erscheint `.coverage` nicht, und `git check-ignore -v .coverage` nennt den Eintrag in `.gitignore`
