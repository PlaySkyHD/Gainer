## 1. Repository

- [x] 1.1 `__pycache__/` und `*.pyc` in `.gitignore` ergänzen.
- [x] 1.2 `scripts/skills-overview/__pycache__/build.cpython-312.pyc` per `git rm --cached` entfernen; vorher belegen, dass kein Skript, Test oder Workflow die Datei liest.

## 2. Validierung

- [x] 2.1 `python3 scripts/pr_wait.py <pr> --once` und `python3 -m unittest discover -s tests/skills -p 'test_*.py'` ausführen; `git status --porcelain` zeigt danach keinen `__pycache__`-Eintrag und `git ls-files '*.pyc'` ist leer.
- [x] 2.2 `openspec validate --specs --strict` grün; Change im selben PR archivieren.
