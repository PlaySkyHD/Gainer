## Why

`.gitignore` schließt Python-Bytecode nicht aus. Die Workflow-Skripte (`scripts/pr_wait.py` lädt `scripts/github_api.py`) und `python3 -m unittest discover -s tests/skills` schreiben `__pycache__/` in den Worktree. In PR #489 landete `scripts/__pycache__/github_api.cpython-313.pyc` per `git add -A` in einem Commit; in PR #500 und #504 mussten Agents die Ordner von Hand löschen. Dabei fiel in PR #504 die versehentlich versionierte Datei `scripts/skills-overview/__pycache__/build.cpython-312.pyc` mit in den Commit (#490).

Die versionierte `.pyc`-Datei kam mit 2f628a1e zusammen mit `build.py` ins Repo. Nichts liest sie: `build.py` wird nur als Skript aufgerufen (`python3 -I scripts/skills-overview/build.py`), kein Modul importiert `build`, und weder ein Workflow noch ein Test verweist auf den Ordner. Sie ist ein lokales Nebenprodukt.

## What Changes

- `.gitignore` ignoriert `__pycache__/` und `*.pyc`.
- `scripts/skills-overview/__pycache__/build.cpython-312.pyc` wird aus dem Repository entfernt.

Non-Goals: `-B` oder `sys.dont_write_bytecode` in weiteren Skripten; das Ignorieren deckt alle Aufrufwege ab.

## Capabilities

### Modified Capabilities
- agent-workflows: Python-Bytecode aus Workflow-Skripten und Tests bleibt außerhalb von Commits.
