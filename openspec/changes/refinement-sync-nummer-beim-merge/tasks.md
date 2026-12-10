## 1. Regel

- [x] 1.1 Test `RefinementSyncCounterTests` in `tests/skills/test_refinement_sync_counter.py`: findet in `refinement-readiness.md` genau einen Punkt, der mit „- Gewählte Lösung mit Begründung“ beginnt. Prüft, dass direkt nach „… Offline-/Sync- und Sicherheitsentscheidungen.“ die Zählerregel steht, mit `nativeSyncProtocolVersion`, dem Pfad `apps/mobile/lib/data/repositories/sync/sync_protocol.dart`, „keine feste Nummer“, „die beim Merge nächste freie Nummer (heute N)“ mit dem Stand N auf `origin/main` und den offenen Issues, die den Zähler ebenfalls erhöhen. Prüft außerdem, dass der Punkt weiter mit „Nicht betroffene Bereiche müssen kein künstliches Design erhalten.“ endet und dass die genannte Datei existiert und `nativeSyncProtocolVersion` definiert. Prüfung: Test rot vor 1.2.
- [x] 1.2 `refinement-readiness.md` Z. 21: nach „… Offline-/Sync- und Sicherheitsentscheidungen.“ den Satz zur Zählerregel einfügen. Prüfung: Test aus 1.1 grün.

## 2. Validierung

- [x] 2.1 `openspec validate refinement-sync-nummer-beim-merge --strict`, `python3 scripts/check_skill_layers.py` und `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün.

## Workflow follow-up

- Change im selben PR archivieren und `openspec validate --specs --strict` ausführen.
