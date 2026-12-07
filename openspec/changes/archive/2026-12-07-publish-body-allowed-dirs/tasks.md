# Tasks

## 1. Meldung und Test

- [x] 1.1 Im Test `test_file_outside_working_and_temp_directories_is_rejected` in `tests/skills/test_publish_issue_body.py` `os.getcwd` und `tempfile.gettempdir` auf zwei verschiedene temporäre Verzeichnisse patchen und prüfen, dass beide in der Meldung stehen, Exit 1 und kein API-Aufruf. Prüfung: Test zunächst rot.
- [x] 1.2 In `safe_path` von `.agents/skills/refinement/scripts/publish_issue_body.py` die erlaubten Basisverzeichnisse einmal als Liste ohne Doppelte (Arbeitsverzeichnis, dann Temp-Verzeichnis) berechnen und in der Meldung als `(allowed: <cwd>, <tempdir>)` nennen; Meldungsanfang unverändert. Prüfung: Test aus 1.1 grün, `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün, manueller Aufruf mit `--body-file /etc/hostname` endet mit Exit 1 und nennt beide Verzeichnisse.

## 2. Anleitung

- [x] 2.1 In `.agents/skills/refinement/SKILL.md`, Schritt 7, „(etwa per `mktemp`)“ durch „(etwa per `mktemp -d` ohne Pfad; das folgt `TMPDIR`, ein fester Pfad wie `/tmp/…` kann außerhalb liegen)“ ersetzen. Prüfung: `git diff`, `python3 scripts/check_skill_layers.py` grün.
