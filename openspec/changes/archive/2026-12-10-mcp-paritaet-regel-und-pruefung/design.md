## Context

Siehe proposal.md, „Why“. Die Abgleichstabelle App-Eingaben gegen MCP-Tools und die bestätigten Entscheidungen 818-1 bis 818-4 stehen in #818. Die synchronisierten Datenarten zählt `enum ResourceKind` (`src/Gainer.Core/Mutations/ResourceKey.cs`); Schreib-Tools sieht ein Assistent nur über eine Verbindung mit Schreibrecht in `tools/list`.

## Goals / Non-Goals

**Goals:**
- Eine Regel an einer Stelle; die anderen Regeln verweisen nur.
- Eine neue synchronisierte Datenart ohne Zuordnung macht die CI rot, mit der Datenart in der Meldung.

**Non-Goals:**
- Parität einzelner Felder oder Eingabewege prüfen (bleibt Review).
- Die bekannte Lücke `CardioSession` schließen (#833).

## Decisions

1. **Prüfung über `tools/list` statt Reflection über `[McpServerTool]`.** `tools/list` ist das, was ein Assistent tatsächlich sieht, einschließlich Filter nach Schreibrecht und der Annotation `readOnlyHint`. Reflection würde ein registriertes, aber herausgefiltertes Tool als vorhanden werten. Die Verbindung entsteht wie in den übrigen `ConnectorFlowTests` (Passkey, Zustimmung mit `allowWrite: true`).
2. **Tabelle als `Dictionary<ResourceKind, Parity>` im Test**, Vorbild `SaveOperations` in `SyncPersistenceTests`. `Parity` hat drei Fabriken: Schreib-Tools (mindestens eines), Ausnahme (Nummer aus `backend.instructions.md` und Grund), bekannte Lücke (Issue-URL im Repository). Alternative eine Attribut-Markierung am Enum: verworfen, weil Gainer.Core dann Wissen über MCP-Tools trüge.
3. **Alle Abweichungen sammeln, eine Meldung.** Der Test sammelt fehlende Datenarten, fehlende oder lesende Tools und ungültige Einträge und scheitert einmal mit allen Zeilen, damit ein PR mit zwei neuen Datenarten beide auf einmal sieht.
4. **Zuordnung je Datenart nach Fachlichkeit.** Ein Tool steht bei der Datenart, die es schreibt (z. B. `set_day_kind` bei `NutritionDay`, `apply_calculated_nutrition_targets` bei `NutritionTargetSchedule`). Tools ohne Datenart (`update_strava_settings`, Gedächtnis, Feedback) stehen nicht in der Tabelle; die Prüfung verlangt nicht, dass jedes Schreib-Tool vorkommt.
5. **`SavedFood`** (neu seit dem Refinement, #828) bekommt `save_saved_food` und `archive_saved_food`, wie #818 für Datenarten aus #817 festlegt.

## Risks / Trade-offs

- [Eine Zuordnung nennt ein vorhandenes Tool, das die Datenart gar nicht schreibt] → Der Test prüft nur Existenz und Schreib-Annotation; die fachliche Richtigkeit prüft das Review des PRs, der die Zeile ändert.
- [Eine Ausnahmenummer passt nach einer Änderung der Liste nicht mehr] → Die Nummern stehen mit Grund im Test; wer die Liste in `backend.instructions.md` ändert, findet die Einträge über die Datei `ConnectorFlowTests.Parity.cs`, auf die die Regel verweist.
- [Datenarten, die nur auf dem Gerät liegen (Intervall-Vorlagen), sieht der Test nicht] → Regeltext: Nutzerinhalte nur auf dem Gerät gehören zuerst in den Sync (#837).
