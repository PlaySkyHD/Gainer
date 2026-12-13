# Tasks

## 1. Anlagezeit lesen

- [x] 1.1 `read_issue.py` gibt `createdAt` aus `created_at` aus; `read-issue/SKILL.md` nennt die Anlagezeit. Test in `tests/skills/test_delivery_helpers.py` prüft das Feld. Prüfung: `python3 -m unittest tests/skills/test_delivery_helpers.py` grün; `python3 .agents/skills/read-issue/scripts/read_issue.py 952 --repo PlaySkyHD/Gainer` zeigt `createdAt`.

## 2. Batch-Regel

- [x] 2.1 In `.agents/skills/batch-delivery.md` direkt nach dem Readiness-Absatz den Absatz „Zwischenstand je Issue“ einfügen (Pfade inklusive genannter Prüforte, `git log --oneline --first-parent --since=<createdAt> origin/main`, ohne `openspec/specs/`, Treffer in Preflight und Brief, kein automatisches Schließen/Überspringen, auch Refinement-Sessions pro Issue, Beispiel #814/`865ecfcf`). Prüfung: `git grep -n 'createdAt' -- .agents/skills/read-issue .agents/skills/batch-delivery.md`.

## 3. Abgleich

- [x] 3.1 `python3 -m unittest discover -s tests/skills -p 'test_*.py'`, `python3 scripts/check_skill_layers.py`, `scripts/lint.sh` und `openspec validate batch-target-files-since-created --strict` grün.

## Workflow follow-up

- Change archivieren und `openspec validate --specs --strict` ausführen.
