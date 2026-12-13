## ADDED Requirements

### Requirement: Skill-Tests einzeln per Dateipfad ausführbar
Jede Datei `tests/skills/test_*.py` SHALL im Repo-Root sowohl per `python3 -m unittest tests/skills/<datei>` als auch per `python3 -m unittest discover -s tests/skills -p '<datei>'` ohne Importfehler laufen. Gemeinsame Testhelfer unter `tests/skills/` SHALL dafür über den Modulpfad ab Repo-Root importiert werden.

#### Scenario: Einzelne Testdatei per Dateipfad
- **GIVEN** ein Agent steht im Repo-Root und `tests/skills/test_pr_wait.py` nutzt den Helfer `load_script`
- **WHEN** er `python3 -m unittest tests/skills/test_pr_wait.py` ausführt
- **THEN** laufen die Tests ohne `ModuleNotFoundError` und mit demselben Ergebnis wie `python3 -m unittest discover -s tests/skills -p 'test_pr_wait.py'`

#### Scenario: Neue Testdatei mit dem Helfer
- **GIVEN** ein Agent legt eine neue Datei `tests/skills/test_<name>.py` an, die `load_script` braucht
- **WHEN** er die Datei mit `git grep -n '^from script_module import' -- tests/skills` prüft
- **THEN** gibt es keinen Treffer, weil der Import `from tests.skills.script_module import load_script` lautet
