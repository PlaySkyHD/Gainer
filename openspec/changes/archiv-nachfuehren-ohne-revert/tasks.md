# Tasks

## 1. Rücknahmeregel in implement-issue

- [x] 1.1 In `.agents/skills/implement-issue/SKILL.md` den Satz zur Rücknahmeregel ersetzen: Revert nur bei Spec-Deltas; Proposal, Design und Tasks direkt im Archivordner mit Commit `docs(openspec): <change> nachführen`; gemischte Nacharbeit und aus dem Design folgende Anforderungsänderungen nehmen den Revert-Weg; Revert-Weg bleibt erlaubt; vor einem späteren Archiv-Revert erst vorhandene Nachführ-Commits rückwärts zurücknehmen und ihren Inhalt im aktiven Change neu anwenden. Prüfung: `git grep -n "Proposal, Design, Spec-Deltas oder Tasks" -- .agents openspec/specs` findet nach dem Archiv-Sync nichts mehr (AK 3).
- [x] 1.2 Schritt 4 in `implement-issue` und Schritt 1 in `pr-delivery` gegenlesen, beide unverändert. Prüfung: `git grep -n "Rücknahmeregel" -- .agents` zeigt nur stimmige Treffer (AK 2).

## 2. Prüfungen

- [x] 2.1 `tools/openspec/node_modules/.bin/openspec validate archiv-nachfuehren-ohne-revert --strict` grün; Anforderungstexte der Deltas unter 500 Zeichen (Längenprüfung per Skript).
- [x] 2.2 `python3 scripts/check_skill_layers.py` und `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün (AK 5).
