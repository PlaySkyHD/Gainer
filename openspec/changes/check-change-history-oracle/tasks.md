# Tasks

## 1. Regel aufnehmen

- [x] 1.1 In `.agents/instructions/backend.instructions.md` den Regelpunkt direkt nach dem Punkt zum differenziellen Vergleich einfügen. Prüfung: `grep -n -A1 -F 'beide Seiten differenziell vergleichen' .agents/instructions/backend.instructions.md` zeigt in der Folgezeile „Hängt ein solches Ergebnis von der Reihenfolge gespeicherter Änderungen ab“.
- [x] 1.2 Den bestehenden Punkt unverändert lassen. Prüfung: `git diff --numstat origin/main...HEAD -- .agents/instructions/backend.instructions.md` zeigt eine hinzugefügte und keine entfernte Zeile.

## 2. Prüfungen

- [x] 2.1 `openspec validate check-change-history-oracle --strict` grün, `scripts/lint.sh` und Skill-Tests ohne neue Befunde.
