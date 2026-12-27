# Tasks

## 1. Regel ergänzen

- [x] 1.1 In `.agents/instructions/sync.instructions.md` den Absatz samt Befehl nach „Neue Tests nehmen die Konstanten“ und vor „Bekommt der Branch beim Merge eine andere Nummer“ einfügen. Prüfung: `git grep -n -A7 'Steigt das Mindestprotokoll eines bestehenden Typs' -- .agents/instructions/sync.instructions.md`.

## 2. Prüfungen

- [x] 2.1 Der Befehl mit 11 und `SequenceScheduleVersion` endet am Commit `e66a6e10` mit Exit 0 und trifft `ai-connector/spec.md:355` sowie `offline-sync/spec.md:336`, `:376`, `:378`, `:581` und `:583`.
- [x] 2.2 Der Befehl mit 20 und `TreadmillVersion` endet am Commit `e66a6e10` mit Exit 0 und trifft `offline-sync/spec.md:875`.
- [x] 2.3 `openspec validate sync-minimum-protocol-main-specs --strict` und `python3 scripts/check_skill_layers.py` grün.
