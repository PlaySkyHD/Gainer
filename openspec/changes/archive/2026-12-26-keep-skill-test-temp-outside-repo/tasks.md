# Tasks

## 1. Temp-Verzeichnis der Tests

- [x] 1.1 In `tests/skills/test_check_sonar_python.py` `tempfile.TemporaryDirectory()` ohne `dir` verwenden und `import os` entfernen. Prüfung: `python3 -m unittest discover -s tests/skills -p 'test_check_sonar_python.py'` mit 17 grünen Tests; `git grep -n 'dir=os.getcwd()' -- tests/skills` endet mit Exit 1 (vorher ein Treffer).
- [x] 1.2 Während die Testdatei läuft, `git ls-files --others --exclude-standard` wiederholt aufrufen. Prüfung: kein `tmp…`-Pfad (vorher `tmp…/case1.py` und weitere).

## 2. Prüfungen

- [x] 2.1 `scripts/lint.sh` und `openspec validate keep-skill-test-temp-outside-repo --strict` ohne neue Befunde.
