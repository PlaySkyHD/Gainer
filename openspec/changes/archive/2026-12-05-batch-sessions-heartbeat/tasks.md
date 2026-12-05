# Tasks

## 1. Skills und Batch-Vertrag

- [x] 1.1 `deliver-issues/SKILL.md`: Absatz „Session pro Issue“ statt „Kein automatischer Wechsel in einen neuen Top-Level-Thread“, Subagent-Weg als Rückfall, Brief-Pflichtinhalt „Turn nie nach einem Teilskill beenden“; geprüft per `grep -n "Top-Level-Thread\|Session pro Issue\|Teilskill"`.
- [x] 1.2 `batch-delivery.md`: Abschnitte „Heartbeat und Stillstand“ und „Folgerunden“; geprüft per `grep -n "## Heartbeat\|## Folgerunden"`.
- [x] 1.3 `deliver-retro-issues/SKILL.md` verweist auf Session pro Issue, Heartbeat und Folgerunden ohne Kopie; `architecture.md` grenzt das Session-Verbot auf Refinement-Übergaben ein; geprüft per grep.

## 2. Prüfungen

- [x] 2.1 Umgebungsneutralität: grep der geänderten Dateien auf Host-Pfade (`/home/`, `/srv/`, `~/`, `.cache`) und Pacer-Pfade ohne Treffer; T3 nur mit „falls verfügbar“.
- [x] 2.2 `python3 scripts/check_skill_layers.py` (bei Bedarf `--write-registry`) und `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün.
- [x] 2.3 `openspec validate batch-sessions-heartbeat --strict` grün; nach Archivierung `openspec validate --specs --strict` grün.

## Workflow follow-up

- Archivierung mit Spec-Sync und PR über pr-delivery.
