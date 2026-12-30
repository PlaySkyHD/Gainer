# Design

## Context

`_synchronizeAndRefresh` ruft `cardio.notifyExternalChange()` erst nach dem Ende von `sync.synchronize` und nur bei `report.pulledBatches > 0` auf. Wirft der Lauf, entfällt die Meldung. „Serverstand übernehmen“ und der Gerätewechsel laufen nicht durch diese Methode. Für Trainingspläne liegt die Meldung bereits im Callback `sync.onServerStateApplied`, den `SyncRepository` nach jedem dieser Wege aufruft, auch nach Fehlern.

## Decisions

- **Meldung im Callback:** `cardio.notifyExternalChange()` steht neben `training.notifyExternalPlanChange()` in `onServerStateApplied`. Der bisherige Aufruf in `_synchronizeAndRefresh` entfällt, damit es bei einer Meldung je Lauf bleibt.

## Alternatives

- `try`/`finally` in `_synchronizeAndRefresh`: verfehlt Konflikt und Gerätewechsel.
- Meldung nur bei übernommenen Seiten: `SyncRepository` müsste das für Abbruch, Konflikt und Gerätewechsel mitführen; gespart wäre nur das lokale Nachladen nach leeren Läufen.

## Risks

- Auch ein Lauf ohne neue Seite meldet. Tagebuch, Pläne und offenes Training lesen dann nur lokal neu; der Export nach Apple Health fasst Aufrufe zusammen und exportiert nur, was noch fehlt.
