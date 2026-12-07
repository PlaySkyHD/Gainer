# Proposal

## Why

In PR #741 war das Sonar-Gate `playskyhd_gainer_backend` rot: Die Coverage neuer Zeilen lag unter 80 %, weil Tests das neue Skript nur per `subprocess` starteten, dazu kamen `python:S1871` und `python:S5906`. Die Instruction `agent-config` nennt dieses Gate und beide Regeln nicht. Bei der lokalen Messung entstand außerdem `.coverage` im Repo-Root, die nicht gitignored ist und per `git add -A` in einen Commit geriet (Issue #742).

## What Changes

- `.agents/instructions/agent-config.instructions.md`: Die Sonar-Liste nennt zusätzlich `python:S1871` und `python:S5906` mit Abhilfe. Ein neuer Punkt direkt danach nennt das Sonar-Gate (80 % Coverage neuer Zeilen), getrennt davon `fail_under = 80` in `.coveragerc-skills` für den Gesamtbericht, den Hinweis, dass Subprozess-Läufe nicht gemessen werden, das Vorbild `run_script` und die lokale Messung mit `COVERAGE_FILE` im Temp-Verzeichnis.
- `.gitignore`: neue Zeile `.coverage` bei den Python-Einträgen.
- Keine Breaking Changes.

**Non-Goals:** keine Änderung an `.coveragerc-skills`, an der CI oder an `backend.instructions.md`; kein neues Check-Skript, keine neuen Tests; `.coverage.*` (Parallel-Modus) bleibt außen vor.

**Security:** keine Auswirkungen; es ändern sich weder App-Daten noch Tool-Ergebnisse. Der Instruction-Text enthält keine Host-Pfade.

**Phase:** Agent-Workflow-Pflege, keine Funktion der privaten Kernjourney.

## Capabilities

### New Capabilities

- keine

### Modified Capabilities

- `agent-workflows`: zwei neue Anforderungen (Coverage-Gate und Testregeln für Agent-Skripte; lokale Coverage-Daten bleiben außerhalb von Commits).

## Impact

- Betroffen: `.agents/instructions/agent-config.instructions.md`, `.gitignore`, `openspec/specs/agent-workflows/spec.md`.
- Keine APIs, Datenmodelle oder Backend-Komponenten betroffen.
