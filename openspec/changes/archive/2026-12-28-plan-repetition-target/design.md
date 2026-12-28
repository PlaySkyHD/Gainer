## Context

`TrainingPlanEntry`/`PlanEntry` haben kein Ziel. `DoubleProgression` (C#) und `_doubleProgression` (Dart) wählen den Bereich aus den höchsten Wiederholungen der Topsätze der letzten Einheit. App und Server rechnen dieselbe Analyse über die Fixture `contracts/fixtures/training-analysis.json`.

## Goals / Non-Goals

**Goals:** Bereich des Nutzers je Planeintrag, gleiche Rechnung in App, Server und MCP, kein Verlust durch ältere Apps.

**Non-Goals:** siehe „Nicht enthalten“ im Proposal.

## Decisions

### Rechenregel v5

1. Maßgeblicher Plan je Übung: der gewählte Plan, wenn er die Übung enthält (auch archiviert); sonst der einzige nicht archivierte Plan mit ihr; sonst keiner.
2. Ziel: das des ersten Eintrags der Übung im maßgeblichen Plan, der eines hat. Sonst rechnet alles wie v4.
3. Vergleichseinheit für doppelte Progression und „Halten“: Gibt es außer dem maßgeblichen Plan einen weiteren nicht archivierten Plan mit der Übung, die letzte Einheit aus einem Training mit `sourcePlanId` = maßgeblicher Plan; sonst die letzte Einheit.
4. Fehlt diese Einheit, bleibt die Empfehlung aus v4 mit `planTargetWithoutSession = true`. Training, Zusammenfassung und „Heute wichtig“ zeigen dann nichts aus doppelter Progression oder „Halten“; Deload und Reizwechsel aus Stagnation bleiben.
5. Der Bereich des Ziels ersetzt 3–5, 6–12 und 13–20; der Rest der doppelten Progression bleibt.
6. Status, Trends, Ermüdung, Deload-Gewicht und Gewichtsstufe rechnen über alle Einheiten. Die Bremsen gelten wie bisher und halten die Werte der Vergleichseinheit.
7. `targetPlanId` nennt den Plan, wenn ein Ziel gilt.

Alternative: immer die letzte Einheit nehmen. Verworfen, weil ein schwerer Tag den Vorschlag des leichten Plans verfälscht.

Neu sind nur die Eingabegrenzen 1–100 und die Vorgabe 6–12 (der vorhandene mittlere Bereich). Die doppelte Progression im gewählten Bereich ist in `progression-and-periodization.md`, Abschnitt 2, belegt.

### Wer den Plan angibt

Training und Zusammenfassung: `sourcePlanId`. „Heute wichtig“: der heute offene Plan, bei mehreren je Übung der erste mit ihr. Trainingsanalyse, Kontext und `get_exercise_context`: keiner. `get_training_analysis`: optionales `planId`.

### Sync

`repetitionTarget` am Eintrag: `{"type":"range","low":8,"high":10}` setzt, `{"type":"none"}` entfernt, fehlend behält den Stand des Eintrags mit derselben ID. Vorbild ist `target` der Cardio-Blöcke. Der Server liefert das Ziel oder null. `PlanEntry` hält „fehlt“ und „kein Ziel“ auseinander; der Merge ergänzt ein fehlendes Feld aus der Basis und behandelt das Ziel als einen Wert. Die Protokollversion bleibt, weil das Feld optional ist.

Verworfen: Ziel am Training mitspeichern. Das braucht eine neue Protokollversion und nützt dem Vorschlag nicht.

### Anzeige

Das Ziel im Training kommt aus dem aktuellen Stand des Plans; ein offenes Training liest geänderte und gezogene Pläne neu (`planChanges`). Ein Ziel an einer Übung auf Zeit oder Strecke ist zulässig, wird aber weder gezeigt noch gerechnet, weil sich die Art einer eigenen Übung ändern kann.

## Risks / Trade-offs

- Liegt die letzte Einheit weit außerhalb eines neuen Ziels (100 kg × 5, Ziel 8–10), bleibt das Gewicht und das Ziel lautet 8. Der Nutzer senkt das Gewicht selbst; ein geschätztes neues Gewicht ist nicht Teil des Changes.
- App und Server könnten abweichen → gemeinsame Fixture und einmaliger differenzieller Vergleich mit festem Seed.

## Migration Plan

Zwei nullbare Spalten mit Check, abwärtskompatibel. Rollback entfernt die Spalten.
