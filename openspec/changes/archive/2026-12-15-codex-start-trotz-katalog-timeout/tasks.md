# Tasks

## 1. code-review-Skill

- [x] 1.1 `.agents/skills/code-review/SKILL.md`, Punkt **Nichtverfügbarkeit**: nach dem ersten Satz die Regel zum Timeout der Statusprüfung als einziger Einschränkung ergänzen (genau ein `delegate_task` je Runde nach Punkt Start, Ablehnung etwa `provider_unavailable` oder Scheitern → übrige Regeln, andere Einschränkungen → kein Start). Prüfung: `git grep -n 'provider status' -- .agents/skills/code-review/SKILL.md` trifft genau eine Zeile im Punkt Nichtverfügbarkeit.

## 2. Prüfungen

- [x] 2.1 `tools/openspec/openspec.sh validate codex-start-trotz-katalog-timeout --strict`, `python3 scripts/check_skill_layers.py` und `scripts/lint.sh` grün.
