# Tasks

## 1. Skills

- [x] 1.1 `.agents/skills/implement-issue/SKILL.md`: nach dem Satz zur Rücknahme per `git revert` die Prüfung `git diff --exit-code origin/main...HEAD -- openspec/specs`, die Wiederherstellung aus `git merge-base origin/main HEAD`, das Amend in den Revert-Commit und „anderer Exit-Code unbekannt“ ergänzen. Prüfung: `git grep -n 'merge=union' -- .agents/skills/implement-issue/SKILL.md`.
- [x] 1.2 `.agents/skills/batch-delivery.md`, nach dem Satz zu `spec-blank-lines`: Bereinigungen per `git commit --amend --no-edit` in den Merge-Commit, Grund `review_brief.py --merge-of`. Prüfung: `git grep -n 'amend' -- .agents/skills/batch-delivery.md`.
- [x] 1.3 Implement-issue: Wiederherstellung nur bei leerem `git status --porcelain -- openspec/specs`, sonst anhalten (Codex-Befund Runde 1). Prüfung: `git grep -n 'status --porcelain -- openspec/specs' -- .agents/skills/implement-issue/SKILL.md`.

## 2. Prüfungen

- [x] 2.1 `tools/openspec/openspec.sh validate union-merge-folgen-bereinigen --strict`, `python3 scripts/check_skill_layers.py` und `scripts/lint.sh` grün.
