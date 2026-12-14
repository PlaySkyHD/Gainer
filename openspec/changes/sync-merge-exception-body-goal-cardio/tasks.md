# Tasks

## 1. Sync-Instruction

- [x] 1.1 In `.agents/instructions/sync.instructions.md` die Regel „Schreibt der MCP-Server einen neuen Ressourcentyp …“ um die Ausnahme ergänzen (sichtbarer Konflikt, Typ und Grund im Doc-Kommentar von `supportsThreeWayMerge` und in `offline-sync`, Anforderung „Ausnahmen vom Zusammenführen fremder Änderungen“, keine Erzwingbarkeit nötig, heute `body-goal` und `cardio-session`); Prüfung: `git grep -n -e 'supportsThreeWayMerge' -e 'body-goal' -e 'cardio-session' -- .agents/instructions/sync.instructions.md` trifft dieselbe Zeile.
- [x] 1.2 Ist-Stand der Ausnahme belegen; Prüfung: `git grep -n "'body-goal'\|'cardio-session'" -- apps/mobile/lib/data/repositories/sync` trifft beide Typnamen, der Doc-Kommentar von `supportsThreeWayMerge` nennt Körperziele und Cardio, und `_specs` in `three_way_merge.dart` enthält keinen der beiden Typen.

## 2. Prüfungen

- [x] 2.1 `tools/openspec/node_modules/.bin/openspec validate sync-merge-exception-body-goal-cardio --strict`, `scripts/lint.sh` (lokal fehlende Werkzeuge belegt der CI-Job `lint`), `python3 scripts/check_skill_layers.py` und die Skill-Tests (`python3 -m unittest discover -s tests/skills -p 'test_*.py'`) sind grün.

## Workflow follow-up

- Archivieren mit `openspec archive sync-merge-exception-body-goal-cardio -y`, danach `openspec validate --specs --strict`.
