## ADDED Requirements

### Requirement: Python-Bytecode bleibt außerhalb von Commits
Das Repository SHALL `__pycache__/` und `*.pyc` in `.gitignore` ausschließen und keine Bytecode-Dateien versionieren, damit Workflow-Skripte und Skill-Tests keine Artefakte in Commits einbringen und Aufräumen keinen fachfremden Diff erzeugt.

#### Scenario: Workflow-Skript erzeugt Bytecode
- **GIVEN** ein Agent führt `python3 scripts/pr_wait.py <pr> --once` oder `python3 -m unittest discover -s tests/skills -p 'test_*.py'` aus
- **WHEN** er danach `git status --porcelain` prüft oder `git add -A` ausführt
- **THEN** erscheint kein `__pycache__`- oder `.pyc`-Eintrag.

#### Scenario: Aufräumen lokaler Bytecode-Ordner
- **GIVEN** ein Agent löscht lokale `__pycache__`-Ordner im Worktree
- **WHEN** er danach `git status --porcelain` prüft
- **THEN** zeigt Git keine gelöschte versionierte Datei.
