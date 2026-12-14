# Tasks

## 1. Prüfskript

- [x] 1.1 `scripts/check_shared_swift.sh` mit festen Listen, Import-Prüfung, Docker-Prüfung, Paketaufbau im Temp-Verzeichnis und Exit-Codes 0/1/2 schreiben; prüfen mit `bash -n` und `scripts/lint.sh`
- [x] 1.2 `tests/skills/test_check_shared_swift.py`: Exit 2 für nicht gelistete Foundation-only-Datei (Shared und Tests), fremden Import, fehlende Datei und fehlendes `docker`, jeweils ohne Docker-Lauf; prüfen mit `python3 -m unittest tests.skills.test_check_shared_swift`
- [x] 1.3 Akzeptanzläufe nacheinander: grün (66 Tests, Exit 0), temporärer Typfehler in `GainerWatchScreen.swift` (Exit 1 mit Datei und Zeile), `PATH` ohne Docker (Exit 2), temporäre `Shared/Tmp.swift` und zusätzlicher `import HealthKit` (Exit 2 ohne Docker); danach kein Container aus `swift:6.1` und kein `gainer-swift.*` übrig; temporäre Änderungen nicht committen

## 2. Anleitung

- [x] 2.1 `.agents/instructions/ios.instructions.md`, Abschnitt „Prüfen“: Skript nennen, Listenpflege und Reviewer-Nutzung; „Typen und Build belegt erst die CI“ nur für den übrigen Code; prüfen mit `python3 scripts/check_skill_layers.py` und `python3 -m unittest discover -s tests/skills`

## Workflow follow-up

- Change archivieren und `openspec validate --specs --strict` ausführen.
