## Why

Im Refinement-Lauf `rwr-20261209-training-feedback` legte die Fassung von #804 vom 2026-12-09 „Protokoll 13“ fest, und der Entwurf für #820 baute mit „13 → 14“ darauf auf. #817 und #819 erhöhen dieselbe `nativeSyncProtocolVersion`, also hätte nach dem ersten Merge jede feste Nummer nicht mehr gestimmt. Der Koordinator musste die Issues auf „die beim Merge nächste freie Nummer“ umschreiben (#838). `refinement-readiness.md` verlangt Sync-Entscheidungen im Design, sagt aber nichts zu fortlaufenden Zählern, die mehrere offene Issues erhöhen.

## What Changes

- `.agents/skills/refinement-readiness.md`, Punkt „Gewählte Lösung mit Begründung …“ im Abschnitt „Designphase im Refinement“: Erhöht ein Issue einen fortlaufenden Zähler wie `nativeSyncProtocolVersion` (`apps/mobile/lib/data/repositories/sync/sync_protocol.dart`), schreibt das Refinement keine feste Nummer fest, sondern „die beim Merge nächste freie Nummer (heute N)“ mit dem Stand N auf `origin/main`. Es nennt außerdem die offenen Issues, die den Zähler ebenfalls erhöhen.
- Neuer Test `tests/skills/test_refinement_sync_counter.py`, der Ort und Inhalt des Satzes und den genannten Pfad prüft.

Non-Goals: keine Regel für Implementierung oder Merge. Die Vorgabe „beim Merge nächste freie Nummer“ steht im Issue selbst, und `merge-pull-request` regelt bereits die Deploy-Reihenfolge beim Erhöhen. Keine Änderung an `sync.instructions.md`, an Produktcode oder am Sync-Protokoll. Keine Security-Auswirkungen, kein Breaking Change, keine APIs, Datenmodelle oder Backend-Komponenten betroffen. Agent-Werkzeug außerhalb der Produkt-Journey.

## Capabilities

### New Capabilities

### Modified Capabilities
- agent-workflows: Refinement schreibt für fortlaufende Zähler die beim Merge nächste freie Nummer mit heutigem Stand statt einer festen Nummer fest und nennt die parallel erhöhenden Issues.

## Impact

Nur `.agents/skills/refinement-readiness.md` und der neue Test. Keine Frontmatter-Metadaten betroffen; `layers.json` und `docs/skill-graph.html` ändern sich nicht.
