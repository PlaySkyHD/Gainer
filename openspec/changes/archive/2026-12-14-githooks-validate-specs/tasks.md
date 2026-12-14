# Tasks

## 1. Hook-Skript

- [x] 1.1 `tests/skills/test_githooks.py` mit Fake-CLI anlegen (Spec-Pfad + CLI Exit 1 → Exit 1 und Ausgabe auf stderr; CLI Exit 0 → Exit 0; nur `openspec/changes/x/tasks.md` und `src/a.cs` → kein Aufruf; CLI fehlt → Exit 1 mit `npm ci`-Hinweis; Hook meldet Format- und Spec-Fehler gemeinsam) und Rot beobachten
- [x] 1.2 `.githooks/check-openspec.sh` anlegen (Shell-Regeln S7679, S131), Tests grün
- [x] 1.3 `.githooks/pre-commit` und `.githooks/pre-push` rufen beide Skripte auf und enden mit dem gemeinsamen Status

## 2. Dokumentation und Prüfungen

- [x] 2.1 `CONTRIBUTING.md`, Abschnitt „Git-Hooks“, um die OpenSpec-Prüfung ergänzen
- [x] 2.2 Nachstellung: Commit mit über 500 Zeichen langer Anforderung scheitert im echten `pre-commit`-Hook ohne neuen Commit; `pre-push` bricht ebenso ab; Laufzeit messen
- [x] 2.3 `scripts/lint.sh`, Skill-Tests mit Coverage und `openspec validate --specs --strict` grün
