# Design

## Context

Widget und Erinnerungen hören auf `committedMutations`, also nur auf eigene Änderungen. Gezogene Daten meldete bisher `AccountScope._synchronizeAndRefresh`. `SyncViewModel` und der Gerätewechsel arbeiten direkt am `SyncRepository` und umgehen das.

## Decisions

- Das Signal sitzt im `SyncRepository`: am Ende jedes Laufs in `_startRun`, nach `completeHandover`, `recoverExpiredTargetHandover` und `acceptConflictServerState`. `beginHandover` läuft über `synchronize`. Alternative: Signal je Aufrufer; verworfen, weil jede neue Stelle es vergessen kann.
- Auch nach einem Fehler, weil schon übernommene Seiten bleiben und der nächste Lauf sie nicht mehr meldet. Der Fehler erreicht den Aufrufer unverändert.
- Ein eigenes Feld statt `committedMutations`: Der Stream löst auch einen neuen Sync aus.
- `AccountScope` setzt das Feld im Konstruktor und liest `reminders` erst beim Aufruf, da es danach gesetzt wird.
- Das ViewModel über `AccountScope.synchronize` zu leiten deckt Gerätewechsel und „Serverstand nutzen“ nicht ab; verworfen.

## Risks / Trade-offs

- Mehr Signale als bisher → beide Empfänger sammeln, und das Widget schreibt nur geänderten Inhalt.
