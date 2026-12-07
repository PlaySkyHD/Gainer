# Tasks

## 1. Prüfung und Dokumentation

- [x] 1.1 `tests/skills/test_mcp_skill_evals.py` anlegen (`unittest`, nur Standardbibliothek): je Fall unter `tests/mcp-skill-evals/*/evals/*/` per `subTest` mit `files/` die letzte nichtleere `prompt.md`-Zeile `Input files:` mit der Dateimenge unter `files/` (rekursiv, relativ) vergleichen, `scaffold_script: place-files.sh` in `case.yaml` und ein ausführbares `place-files.sh` verlangen; ohne `files/` keine `Input files:`-Zeile und kein `scaffold_script`; Wächter gegen null gefundene Fälle. Prüfung: `python3 -m unittest tests.skills.test_mcp_skill_evals` grün; Negativproben (Zeile entfernt, `scaffold_script` entfernt, zusätzliche Datei unter `files/`) jeweils rot mit Fallpfad, danach zurückgenommen.
- [x] 1.2 In `tests/mcp-skill-evals/README.md`, Absatz „Aufbau je Fall“, die Konvention ergänzen und den Test nennen. Prüfung: `git grep -n "test_mcp_skill_evals.py" -- tests/mcp-skill-evals/README.md` trifft.

## 2. Prüfungen

- [x] 2.1 `python3 -m unittest discover -s tests/skills -p 'test_*.py'` und `python3 scripts/check_skill_layers.py` sind grün.
- [x] 2.2 `tools/openspec/node_modules/.bin/openspec validate check-mcp-skill-eval-case-format --strict` ist grün.

## Workflow follow-up

- Change archivieren (`openspec archive check-mcp-skill-eval-case-format -y`) und `openspec validate --specs --strict` ausführen.
