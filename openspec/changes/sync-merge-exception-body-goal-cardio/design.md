# Design

## Context

Das Design steht im Refinement von #905. Die Produktentscheidung traf #833 (`openspec/changes/archive/2026-12-10-mcp-cardio-aendern-loeschen/design.md`): Cardio bleibt wie das Körperziel ohne Drei-Wege-Merge. `IConnectorWriteSession` schreibt von den Typen ohne Regeln in `_specs` (`three_way_merge.dart`) genau `body-goal` und `cardio-session`.

## Decisions

- **Eigene ADDED-Anforderung statt MODIFIED in `offline-sync`.** Das Refinement sah einen zusätzlichen Satz in „Fremde Änderungen zusammenführen“ vor. Der Anforderungstext käme damit auf über 500 Zeichen; `openspec validate --strict` warnt, und die Repo-Regel verlangt für eine neue Pflicht eine eigene Anforderung. Die neue Anforderung „Ausnahmen vom Zusammenführen fremder Änderungen“ verweist mit „Abweichend von …“ auf die bestehende, wie es die Nutzerprofil-Anforderung schon tut. Inhalt und Cardio-Szenario bleiben wie im Refinement; dazu kommt ein Szenario für das Körperziel.
- **Körperziel ohne Serverstand.** Ein offline gesetztes Körperziel ist ein Anlegen unter neuer `goalId`. Der Server lehnt es ab, wenn das erwartete aktive Ziel nicht mehr stimmt (`BodyGoalMutationHandler.EnsureExpectedActiveGoal`), kennt die neue Ressource aber nicht. Die Konfliktliste zeigt deshalb keinen Serverstand (`hasServerState` in `local_conflict_recovery.dart`); nur Cardio-Einheiten haben lokalen und Serverstand.
- **Keine Erzwingbarkeit.** `forceableAggregateTypes` enthält `cardio-session`, aber nicht `body-goal`. Die Ausnahme verlangt deshalb nur den sichtbaren Konflikt.
- Der Doc-Kommentar von `supportsThreeWayMerge` nennt beide Typen schon und bleibt unverändert.

## Risks / Trade-offs

- Ein künftiger Typ mit Ausnahme muss an drei Stellen stehen (Instruction-Liste, Doc-Kommentar, Spec). Das ist gewollt: Review und Spec sehen die Entscheidung dort, wo sie geprüft wird.
