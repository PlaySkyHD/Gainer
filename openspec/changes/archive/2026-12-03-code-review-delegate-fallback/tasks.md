# Tasks

## 1. Regel in code-review

- [x] 1.1 `.agents/skills/code-review/SKILL.md` Schritt 2 um den `parent_not_active`-Fallback ergänzen, Schritt 6 und den Ergebnisabsatz auf den Subagent-Fallback abstimmen; Prüfung: `git grep -n parent_not_active -- .agents` findet die Regel in Schritt 2, und Schritte 3 und 6 widersprechen ihr nicht.

- [x] 1.2 Folgestellen angleichen: `.agents/skills/pr-delivery/references/merge-gate.md` und `.agents/skills/pr-delivery/SKILL.md` verlangen „Task- beziehungsweise Subagent-ID“, `.agents/skills/deliver-issues/SKILL.md` nennt Folgerunden im Fallback als neuen nativen Subagent; Prüfung: `git grep -n "Task-ID" -- .agents/skills/pr-delivery` ist leer und `git grep -n parent_not_active -- .agents` findet code-review und deliver-issues.

## 2. Prüfungen

- [x] 2.1 `python3 scripts/check_skill_layers.py` und `python3 -m unittest discover -s tests/skills -p 'test_*.py'` sind grün.
- [x] 2.2 `tools/openspec/node_modules/.bin/openspec validate code-review-delegate-fallback --strict` ist grün.
