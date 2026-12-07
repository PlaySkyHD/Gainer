# Tasks

## 1. Cache-Übernahme im Hook

- [x] 1.1 In `.agents/hooks/graphify_session_start.py` vor dem Extract unter dem Lock `graphify-out/cache/ast` aus dem Hauptcheckout kopieren, wenn er im Worktree fehlt; Fehler ins Log, Extract läuft kalt weiter. Prüfung: Tests aus 1.2.
- [x] 1.2 In `tests/skills/test_graphify_session_start.py` Tests ergänzen: Übernahme vor dem Extract (Fake-Extract prüft die Datei), keine Quelle ohne Warnung, `OSError` beim Kopieren mit Erfolg und Logzeile, vorhandener Cache wird nicht überschrieben. Prüfung: `python3 -m unittest discover -s tests/skills -p 'test_graphify_session_start.py'`.

## 2. Dokumentation und Prüfungen

- [x] 2.1 `.agents/hooks/README.md` um einen Absatz zur Cache-Übernahme ergänzen (Quelle, Fallback, nur `cache/ast`). Prüfung: `python3 scripts/check_skill_layers.py`.
- [x] 2.2 Gesamtprüfung: `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün, Coverage der neuen Hook-Zeilen mindestens 80 % (Messung wie in `sonar-backend.yml`), `openspec validate share-graphify-ast-cache --strict` grün.
- [x] 2.3 Messung (kein Gate): Hook in einem frischen temporären Worktree mit vorhandenem Hauptcheckout-Cache aufrufen und Dauer im PR nennen. Ergebnis: 39,5 s (Graphify 0.9.126, 36.295 Knoten).

## Workflow follow-up

- Change archivieren und `openspec validate --specs --strict` ausführen.
