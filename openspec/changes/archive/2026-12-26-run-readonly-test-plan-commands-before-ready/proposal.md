# Proposal

## Why

Prüfplan Punkt 3 des als `ready` übergebenen Issues #1262 nutzte `git grep -n -x`. `git grep` kennt `-x` nicht (Exit 129, „unknown switch“). Die Delivery (PR #1268) musste den Befehl ersetzen und die Abweichung erklären. Keine Regel verlangt, die Befehle des Prüfplans vor `ready` auszuführen (#1271).

## What Changes

- `refinement-readiness.md`, Designphase: Das Refinement führt jeden kurzen, nur lesenden Befehl des Prüfplans vor `ready` einmal aus und behebt Syntax- und Optionsfehler. Alle übrigen Befehle kennzeichnet es mit „nicht ausgeführt“ und Grund.

Non-Goals: keine Änderung an anderen Skills, kein Skript, das Befehle aus Issue-Text ausführt, keine Nachpflege bereits veröffentlichter Issues. Keine Breaking Changes. Security: Schreibende Befehle führt das Refinement ausdrücklich nicht aus; sonst keine Auswirkungen. Zuordnung: Agent-Tooling, keine Produktjourney; keine APIs, Datenmodelle oder Backend-Komponenten betroffen.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung „Lesende Prüfplan-Befehle vor ready ausführen“.

## Impact

- `.agents/skills/refinement-readiness.md`
- `openspec/specs/agent-workflows/spec.md` (beim Archivieren)
