# Proposal

## Why

#1283 gab `scripts/ci_test_results.py` als fertigen Code vor, der zwei Zusagen desselben Issues nicht einhielt: Exit 2 bei nicht lesbarem Bericht und gekürzte Namen in jeder Ausgabe. Aufgefallen ist das erst im Review von PR #1284 und kostete einen Fix-Commit und eine weitere Review-Runde. Bisher verlangt das Refinement für fertigen Code nur den Abgleich mit der Sonar-Liste (Issue #1285).

## What Changes

- `refinement-readiness.md`, Punkt zu den Umsetzungsschritten: Gibt das Design fertigen Code vor, prüft das Refinement ihn vor `ready` gegen jede Zusage des Issues zu dessen Verhalten, auch für Ausgaben und Fehlerwege. Für Python und Shell gilt zusätzlich weiter die Sonar-Liste.

Non-Goals: bestehende Skripte und Tests, `agent-config.instructions.md`, andere Skills, automatische Prüfung. Keine Breaking Changes; keine APIs, Datenmodelle oder Backend-Komponenten betroffen. Security: keine Auswirkung. Zuordnung: Agenten-Workflow, nicht Teil der Produkt-Kernjourney.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung „Vorgegebener Code gegen die Zusagen des Issues im Refinement“.

## Impact

`.agents/skills/refinement-readiness.md`; Hauptspec `openspec/specs/agent-workflows/spec.md`.
