## 1. Regeln

- [x] 1.1 `run-with-retro/SKILL.md` Schritt 2: mehrere Ideen oder Issues nacheinander, Parallelität nur auf ausdrücklichen Nutzerauftrag mit Verweis auf `batch-delivery.md`, ein Refinement je Unteragent, Folge-Issues als Queue zurück, Unteragent setzt bei einem Paket kein Todo, Paketprüfung beim Auftraggeber vor `ready` und Todo. Prüfung: `RunWithRetroSerialTests` in `tests/skills/test_serial_work_and_search_reset.py`.
- [x] 1.2 `refinement/SKILL.md`, Absatz zu Folge-Issues: Queue nacheinander, Parallelität nur auf ausdrücklichen Nutzerauftrag, kein Link auf `run-with-retro/SKILL.md`. Prüfung: `RefinementQueueSerialTests`.
- [x] 1.3 `search-issue/SKILL.md`, letzter Absatz: Reset-Befehl, Unix-Zeit, einmal wiederholen, keine Retry-Schleife. Prüfung: `SearchIssueRateLimitTests`.

## 2. Validierung

- [x] 2.1 `openspec validate seriell-refinement-und-search-reset --strict`, `python3 scripts/check_skill_layers.py` und `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün.

## Workflow follow-up

- Change im selben PR archivieren und `openspec validate --specs --strict` ausführen.
