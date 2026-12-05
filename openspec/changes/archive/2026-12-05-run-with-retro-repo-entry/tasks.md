# Tasks

## 1. Regel

- [x] 1.1 `.agents/skills/run-with-retro/SKILL.md`: vor Schritt 1 den Absatz zum Repository-Einstieg ergänzen (vorhandene Einstiegsdateien prüfen, `CLAUDE.md` lesen, fehlende `AGENTS.md` ersetzt die Prüfung nicht, nur existierende Dateien, gelesene oder automatisch geladene Fassungen wiederverwenden). Prüfung: Test aus 2.1.

## 2. Prüfung

- [x] 2.1 `tests/skills/test_run_with_retro_entry.py`: Strukturtest, dass der Absatz vor Schritt 1 steht und `CLAUDE.md`, `AGENTS.md` sowie die Wiederverwendung gelesener Fassungen nennt; `python3 -m unittest tests/skills/test_run_with_retro_entry.py` grün (vor 1.1 rot).
- [x] 2.2 `python3 scripts/check_skill_layers.py` grün ohne Registry-Änderung (`git diff --exit-code .agents/skills/layers.json`), `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün; `openspec validate run-with-retro-repo-entry --strict` grün.
