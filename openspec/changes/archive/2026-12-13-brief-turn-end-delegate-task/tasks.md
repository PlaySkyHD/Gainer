# Tasks

## 1. Skill-Text

- [x] 1.1 `.agents/skills/deliver-issues/SKILL.md` Pflichtsatz im Brief um „oder auf einen laufenden T3-`delegate_task` (etwa ein Review aus code-review)“ ergänzen; Prüfung: `git grep -n 'laufenden T3-`delegate_task`' -- .agents/skills/deliver-issues/SKILL.md` hat zwei Treffer
- [x] 1.2 `.agents/skills/deliver-issues/SKILL.md` Steuerung delegierter Agents: Vordergrundregel auf das Agent-Tool beschränken, Warten auf `delegate_task` mit Turn-Ende und `task_status`-Prüfung nach Wake oder Anstoß ohne zweiten Task derselben Runde; Prüfung: `python3 scripts/check_skill_layers.py` grün

## 2. Prüfungen

- [x] 2.1 `openspec validate brief-turn-end-delegate-task --strict` und nach Archivierung `openspec validate --specs --strict` grün
