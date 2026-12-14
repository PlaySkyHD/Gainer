# Tasks

## 1. Regeltext

- [x] 1.1 `code-review/SKILL.md` Schritt 2: Wahlregel nativer Vordergrund-Subagent ohne Modell-Override (Katalogmodell = Sitzungsmodell oder `parent_not_active`) sonst `delegate_task`, Ausweis von Methode, Modell-ID und Subagent-ID, Reihenfolge Codex vor nativem Claude-Subagent; Prüfung: `git grep -n 'parent_not_active' -- .agents/skills/code-review/SKILL.md` trifft nur Schritt 2 und den Codex-Abschnitt, `git grep -n 'Sitzung' -- .agents/skills/code-review/SKILL.md` trifft Schritt 2
- [x] 1.2 `code-review/SKILL.md` Schritt 6 und Codex-Abschnitt „Start“: neue Runde als neuer Subagent oder Task, Request-ID nur für `delegate_task`, Codex-Task vor dem nativen Claude-Subagent; Prüfung: `git grep -n 'Fallback' -- .agents/skills/code-review/SKILL.md` ohne Treffer
- [x] 1.4 Abschlussabsatz `code-review/SKILL.md`: Merge-Nachprüfung übernimmt Task- beziehungsweise Subagent-ID; Delta MODIFIED „Merge-Nachprüfung nach Main-Merge“ und „Zusätzliches Codex-Review je Runde“ (Triage nach beiden Reviews); Prüfung: `git grep -n 'samt Task-ID\|beider Tasks' -- .agents/skills/code-review/SKILL.md openspec/specs` nach Archivierung ohne Treffer
- [x] 1.3 `deliver-issues/SKILL.md`: T3-Review-Runde als neuer Task oder neuer nativer Subagent nach code-review; Prüfung: `git grep -n 'parent_not_active' -- .agents/skills/deliver-issues/SKILL.md` ohne Treffer

## 2. Prüfungen

- [x] 2.1 `tools/openspec/node_modules/.bin/openspec validate review-native-subagent --strict` grün; `python3 scripts/check_skill_layers.py` grün; `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün
- [ ] 2.2 Nach Archivierung `tools/openspec/node_modules/.bin/openspec validate --specs --strict` grün und `git grep -n 'parent_not_active' -- openspec/specs` trifft nur die Anforderung „Claude-Review als nativer Subagent in T3“
