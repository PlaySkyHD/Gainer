# Tasks

## 1. Batch-Regel

- [x] 1.1 In `.agents/skills/batch-delivery.md` nach dem Absatz „Zwischenstand je Issue“ den Absatz zu gesammelten Bestätigungen, Feld `waiting` und kritischem Pfad einfügen (eine Nachricht vor dem ersten Start, unabhängige bereite Issues starten, erneuter Preflight nach Bestätigung, `waiting` mit Grund und Abhängigen, Änderung über `.tmp-batch-<lauf-id>` und `mv`, längste Kette zuerst, Beispiel #824 → #842 → #843 → #844). Prüfung: `git grep -n 'waiting\|kritischen Pfad' -- .agents/skills/batch-delivery.md`.
- [x] 1.2 Feldliste der Batch-Datei um das optionale Feld `waiting` ergänzen. Prüfung: wie 1.1.

## 2. Abgleich

- [x] 2.1 `python3 scripts/check_skill_layers.py`, `scripts/lint.sh` und `openspec validate batch-confirmations-critical-path --strict` grün.

## Workflow follow-up

- Change archivieren und `openspec validate --specs --strict` ausführen.
