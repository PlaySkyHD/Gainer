# Tasks

## 1. Listen aus dem Skript lesen

- [x] 1.1 Rot belegen: eine Probe-Datei samt Test nur in `scripts/check_shared_swift.sh` eintragen; `python3 -m unittest tests.skills.test_check_shared_swift` scheitert (Probe nicht committen).
- [x] 1.2 In `tests/skills/test_check_shared_swift.py` die Tupel durch `listed()` ersetzen und einen Test für fehlendes und leeres Array ergänzen. Prüfung: `python3 -m unittest tests.skills.test_check_shared_swift` grün, mit und ohne Probe aus 1.1.

## 2. Prüfungen

- [x] 2.1 `scripts/lint.sh` und `openspec validate shared-swift-test-lists --strict` grün.
