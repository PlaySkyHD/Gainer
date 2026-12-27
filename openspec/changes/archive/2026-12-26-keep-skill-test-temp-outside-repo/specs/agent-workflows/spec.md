## ADDED Requirements

### Requirement: Skill-Tests legen temporäre Dateien außerhalb des Repositorys an
Skill-Tests unter `tests/skills/` SHALL temporäre Dateien außerhalb des Arbeitsbaums des Repositorys anlegen, etwa mit `tempfile.TemporaryDirectory()` ohne `dir`, damit ein gleichzeitig laufendes `scripts/lint.sh` sie nicht als neue Dateien prüft.

#### Scenario: Lint läuft neben den Skill-Tests
- **GIVEN** `tests/skills/test_check_sonar_python.py` läuft im Repo-Root
- **WHEN** gleichzeitig `scripts/lint.sh` seine Dateien mit `git ls-files --cached --others --exclude-standard` auflistet
- **THEN** enthält die Liste keine temporäre Datei der Tests
