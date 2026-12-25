## Why

Geplantes Cardio lässt sich heute nur abhaken. Wer es aufzeichnen will, verlässt das Training und wählt Gerät und Dauer erneut (#1186). Außerdem hakt eine Einheit mehrere gleiche Blöcke zugleich ab.

## What Changes

- „Starten“ am Cardio-Block im laufenden Training und im gesicherten Plan; es öffnet das vorhandene Start-Sheet vorausgefüllt.
- Ein Block trägt ein Ziel: Zone, Bereich oder Intervall-Vorlage.
- Hinweis mit Ton bei Zieldauer, auch bei gesperrtem Display; die Einheit läuft weiter.
- Eine Einheit erledigt genau einen Block; eine aus einem Block gestartete genau diesen.
- Ein Plan nur aus Cardio zählt im Rhythmus als erledigt, sobald alle Blöcke daraus erledigt sind.
- „Cardio anhängen“ schlägt den offenen Block „danach“ vor.
- Die geschätzte Energie des Krafttrainings zählt gleichzeitige Cardio-Zeit nicht mit.
- MCP-Tools und Skills ziehen mit.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `training-plans`: Ziel eines Blocks, Start aus dem Plan, Sync der neuen Felder.
- `training-session`: Start im Training, Zuordnung von Einheiten zu Blöcken, Energie ohne Cardio-Zeit.
- `cardio`: Start aus einem Block, Zieldauer, Blockbezug, „Cardio anhängen“.
- `training-schedule`: Cardio-Pläne im Rhythmus.
- `ai-connector`: Ziel, Blockbezug und Cardio-Pläne über MCP.

## Non-Goals

Start aus dem Plan auf der Apple Watch, automatisches Ende, Zieldauer ohne Block, nachträgliches Verknüpfen, Zieldauer in der Live-Aktivität, Änderungen an Wochenziel oder Tagesart.

## Impact

- **Daten:** `Target` in `training_plan_cardio_blocks` und `workout_cardio_blocks`, `PlanCardioBlockId` in `workout_cardio_blocks`, `CardioBlockId` und `CompletedPlanId` in `cardio_sessions`; eine additive Migration.
- **Vertrag:** neue optionale Felder, kein Breaking Change, keine neue Sync-Protokollversion.
- **Sicherheit:** Verweise sind schwach und werden nie ohne Nutzerfilter aufgelöst; Nutzerisolation über den globalen Query-Filter. Keine neue Datenkategorie, kein neuer Empfänger.
- **Einordnung:** private Kernjourney (Training).
