# Tasks

## 1. Worker, Budget und Warten

- [x] 1.1 `.agents/hooks/graphify_session_start.py`: Worker-Modus `--worker <run-id>` mit Lock, Cache-Übernahme, Extract und atomarer Statusdatei; Hook startet ihn abgekoppelt und wartet höchstens `SYNC_BUDGET`; Hintergrundhinweis nach Ablauf; `--wait` mit Exit 0/1. Prüfung: Tests aus 1.2.
- [x] 1.2 `tests/skills/test_graphify_session_start.py`: Fake-CLI mit konfigurierbarem Schlaf und Exit-Code; Tests für langsamen, schnellen und fehlschlagenden Extract, Worker-Timeout, zwei gleichzeitige Starts, überholter älterer Lauf, älterer Lauf nach Startfehler eines neueren, fehlende CLI nach früherem Erfolg und `--wait` ohne laufenden Worker (AK 1–5). Prüfung: `python3 -m unittest discover -s tests/skills -p 'test_graphify_session_start.py'`.

## 2. Cache-Quelle und Hardlink

- [x] 2.1 Hook: Quelle aus Hauptcheckout und `<git-common-dir>/worktrees/*/gitdir` mit jüngstem `graph.json`, Übernahme per Hardlink in `cache/ast.seeding` mit Kopie als Rückfall. Prüfung: Tests aus 2.2.
- [x] 2.2 Tests: jüngste von drei Quellen als Hardlinks ohne `graph.json`, Linkfehler mit Kopie, Staging-Fehler mit kaltem Aufbau und Logzeile, vorhandener Cache unberührt (AK 6–8). Prüfung wie 1.2.

## 3. Dokumentation und Prüfungen

- [x] 3.1 `.agents/hooks/README.md`, `CLAUDE.md` (graphify-Regeln) und den graphify-Hinweis im Review-Brief (`.agents/skills/code-review/scripts/review_brief.py`, Prompt für Unteragenten) an Budget, Worker, Status, `--wait` und Hardlink-Quelle anpassen. Prüfung: `python3 scripts/check_skill_layers.py`.
- [x] 3.2 Gesamtprüfung: `python3 -m unittest discover -s tests/skills -p 'test_*.py'`, `scripts/lint.sh` für Python, Coverage der neuen Hook-Zeilen mindestens 80 % (Messung wie Job `lint` in `ci.yml`), `openspec validate graphify-session-budget --strict`.
- [x] 3.3 Messung (kein Gate): Hook in frischem temporärem Worktree, Rückkehr in höchstens 50 s, danach `--wait` mit `done`; Worktree entfernen. Ergebnis: Hook kehrte nach 45,1 s mit Hintergrundhinweis zurück, `--wait` meldete nach insgesamt 81,2 s `done` (99 % Cache-Treffer per Hardlink, 44.497 Knoten).
