# Proposal

## Why

Sonar meldet `pythonsecurity:S8705` in `gh_api` (Code-Scanning-Alert #46, Issue #1313): Der API-Pfad kann Werte aus der Kommandozeile enthalten und erreicht `gh` ungeprüft. Bisher hängt der Schutz an jedem einzelnen Aufrufer.

## What Changes

- `gh_api` in `scripts/pr_wait.py` lässt nur `user` und `repos/…` mit erlaubten Zeichen zu und lehnt alles andere ab, bevor `gh` startet.

Non-Goals: Aufrufe von `gh` außerhalb von `gh_api`, Unterdrücken der Sonar-Regel. Security: engere Eingabeprüfung, keine neuen Rechte. Keine Breaking Changes; keine APIs, Datenmodelle oder Backend-Komponenten betroffen. Zuordnung: Agenten-Workflow, nicht Teil der Produkt-Kernjourney.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung „Geprüfter API-Pfad vor dem Start von gh“.

## Impact

`scripts/pr_wait.py`, `tests/skills/test_pr_wait.py`; mittelbar `scripts/ci_test_results.py` und `scripts/gitar_unrecognized.py`, die `gh_api` nutzen; Hauptspec `openspec/specs/agent-workflows/spec.md`.
