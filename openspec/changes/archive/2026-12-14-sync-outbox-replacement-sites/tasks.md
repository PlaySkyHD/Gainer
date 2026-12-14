# Tasks

## 1. Sync-Instruction

- [x] 1.1 In `.agents/instructions/sync.instructions.md` direkt nach „Ein wartender Stand je Ressource …“ den Punkt aus #861 einfügen (vier Stellen mit Datei und Auslöser, `replacementMutations`, Ausschlüsse in `_coalescingTail`, Testpflicht); Prüfung: `git grep -n -e 'adoptLocalDay' -e 'replacementMutations' -- .agents/instructions/sync.instructions.md` trifft den Punkt.
- [x] 1.2 Jeder genannte Bezeichner existiert im Code; Prüfung: `git grep -n '_coalescingTail\|_requeueLocalState\|_replaceWaiting\|replacementMutations\|adoptLocalDay\|_dayMerges\|_archivesOverWaitingEdits\|bool _archives' -- apps/mobile/lib` trifft jeden Namen.

## 2. Prüfungen

- [x] 2.1 `tools/openspec/node_modules/.bin/openspec validate sync-outbox-replacement-sites --strict`, `python3 scripts/check_skill_layers.py` und die Skill-Tests (`python3 -m unittest discover -s tests/skills -p 'test_*.py'`) sind grün.

## Workflow follow-up

- Archivieren mit `openspec archive sync-outbox-replacement-sites -y`, danach `openspec validate --specs --strict`.
