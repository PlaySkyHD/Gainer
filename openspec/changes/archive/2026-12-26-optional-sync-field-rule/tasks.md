# Tasks

## 1. Regel ergänzen

- [x] 1.1 In `.agents/instructions/sync.instructions.md` die Regel zwischen „Neue Sync-Ressource“ und „Erhöht ein Change die Protokollversion“ einfügen. Prüfung: `git grep -n -A7 'Neues optionales Feld einer bestehenden Ressource' -- .agents/instructions/sync.instructions.md` zeigt Server, Modell, Codec, Merge und den Merge-Test.

## 2. Prüfungen

- [x] 2.1 Jeder in der Regel genannte Name existiert (`git grep` nach `CardioBlockRows`, `PlanCardioBlock`, `_cardioBlock(`, `_keepCardioFields(` und dem Test in `cardio_block_sync_test.dart`, je Exit 0).
- [x] 2.2 `openspec validate optional-sync-field-rule --strict` und `python3 scripts/check_skill_layers.py` grün.
