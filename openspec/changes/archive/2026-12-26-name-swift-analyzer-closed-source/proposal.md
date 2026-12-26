# Proposal

## Why

Das Refinement von #1210 brauchte das Verhalten von `swift:S1186`. `refinement-readiness.md` verlangt dafür den Quellcode des Analyzers und nennt nur Dart als nicht quelloffen; die Suche nach dem Swift-Analyzer lief deshalb ins Leere. Belegt wurde das Verhalten über die Befunde von PR #1209, die `api/issues/search` nur mit dem Parameter `pullRequest` liefert.

## What Changes

- `refinement-readiness.md`, Abschnitt „Designphase im Refinement“, nennt Dart und Swift als nicht quelloffen und die Abfrage für Befunde eines PRs mit `pullRequest=<n>`.
- Die Regel nennt die Gegenprobe über `api/project_pull_requests/list`: `total 0` belegt nur dann „kein Befund“, wenn Sonar den PR führt.
- Die Anforderung „Sonar-Regelquelle im Refinement“ nennt beide Sprachen und erhält zwei Szenarien für PR-Befunde.

Non-Goals: Skripte, Tests, CI, andere Sprachen und `merge-gate.md` (fragt offene Befunde für das Merge-Gate ab, anderer Zweck). Kein eigenes Abfrageskript, zwei `curl`-Aufrufe genügen. Keine Breaking Changes. Security: keine Auswirkung, weil sich nur Agent-Regeln ändern und die Abfragen öffentlich und lesend sind. Zuordnung: Agent-Tooling, keine Produktjourney; keine APIs, Datenmodelle oder Backend-Komponenten betroffen.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: Anforderung „Sonar-Regelquelle im Refinement“ um Swift und Befunde eines PRs erweitert.

## Impact

- `.agents/skills/refinement-readiness.md`
- `openspec/specs/agent-workflows/spec.md` (beim Archivieren)
