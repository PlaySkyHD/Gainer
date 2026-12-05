# Tasks

## 1. Regel

- [x] 1.1 `.agents/instructions/sync.instructions.md`, erste Regel: Geltungsbereich `forceableAggregateTypes` (`local_conflict_recovery.dart`) nennen; neuer Typ mit Mutationsbody gleich der Arbeitskopie kommt in die Menge; jeder Typ außerhalb (etwa Teil-Body wie `user-profile`) wartet einzeln, Ausnahme im selben Change in der Spec `offline-sync`, Anforderung „Ein wartender Stand je Ressource“, ergänzen. Prüfung: Test aus 2.1.

## 2. Prüfung

- [x] 2.1 `tests/skills/test_sync_instructions.py`: Strukturtest, dass genau eine Regel „Ein wartender Stand je Ressource“ besteht und sie `forceableAggregateTypes`, `local_conflict_recovery.dart`, das Aufnahmekriterium (Mutationsbody gleich Arbeitskopie), `user-profile`, die Spec `offline-sync` und den Anforderungsnamen nennt, und dass `forceableAggregateTypes` in `local_conflict_recovery.dart` definiert ist; `python3 -m unittest tests/skills/test_sync_instructions.py` grün (vor 1.1 rot).
- [x] 2.2 `git grep -n "wartender Stand je Ressource" -- .agents` zeigt keine widersprechende Stelle; `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün; `openspec validate sync-coalescing-rule-scope --strict` grün.
