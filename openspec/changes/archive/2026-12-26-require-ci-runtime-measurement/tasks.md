# Tasks

## 1. Regel ergänzen

- [x] 1.1 In `.agents/skills/refinement-readiness.md` den Punkt zu CI-Laufzeitproblemen direkt nach „Bei Bug-Issues die Nachstellung …“ einfügen. Prüfung: `git grep -c 'actions/runner-images' -- .agents/skills/refinement-readiness.md` zählt `1`, und `git grep -n -A1 'Bei Bug-Issues die Nachstellung' -- .agents/skills/refinement-readiness.md` zeigt den neuen Punkt in der Folgezeile.

## 2. Prüfungen

- [x] 2.1 Regel und Anforderung nebeneinander gelesen: gleiche Bedingungen für `ready` und gleiche Ausnahme für Änderungen, die erst auf `main` wirken.
- [x] 2.2 Log-Befehl mit Lauf 51888428542 und Job 160423941085: Exit 0, `Image: xcode-27-arm64`, `Version: 20261216.0451.1`.
- [x] 2.3 Suchbefehl mit `xcode-27-arm64 simulator`: Exit 0, 6 Treffer, darunter #15553.
- [x] 2.4 `openspec validate require-ci-runtime-measurement --strict` und `python3 scripts/check_skill_layers.py` grün.
