# Tasks

## 1. Skript

- [x] 1.1 Tests in `tests/skills/test_move_spec_requirement.py` über `main(argv)`: Verschieben vom Dateiende und aus der Mitte, „steht schon dort“, Überschrift im Codeblock, fehlender, doppelter und gleicher Name, ungültige Capability, fehlende Datei. Prüfung: rot ohne Skript.
- [x] 1.2 `scripts/move_spec_requirement.py` anlegen. Prüfung: Tests aus 1.1 grün.
- [x] 1.3 Aufruf in `implement-issue/SKILL.md` (auch `direct_scripts`) und `batch-delivery.md` nennen. Prüfung: `git grep -n 'move_spec_requirement' -- .agents` trifft beide, `layers.json` neu erzeugt, `python3 scripts/check_skill_layers.py` grün.

## 2. Regeln

- [x] 2.1 Regel zu zusammengehörigen Werten in `sync.instructions.md`. Prüfung: `git grep -l -F 'nur zusammen (von/bis' -- .agents` nennt genau diese Datei.
- [x] 2.2 Regel zu offenen Ansichten in `mobile.instructions.md`. Prüfung: ``git grep -l -F 'nicht Code nach `sync.synchronize`' -- .agents`` nennt genau diese Datei.
- [x] 2.3 Lieferstand in `pr-delivery/SKILL.md` (auch `direct_skills`) und `read-pull-request/SKILL.md`. Prüfung: `git grep -n 'Lieferstand: angehalten' -- .agents` trifft beide, `python3 scripts/check_skill_layers.py` grün.

## 3. Prüfungen

- [x] 3.1 `python3 -m unittest discover -s tests/skills -p 'test_*.py'`, `scripts/lint.sh` und `openspec validate add-spec-move-script-and-agent-rules --strict` grün.
