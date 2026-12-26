# Proposal

## Why

Ein Reviewer schaltete im Review zu PR #1303 mit `dart --disable-analytics` die Dart-Telemetrie des Rechners dauerhaft ab (#1307). Der Review-Brief verbietet nur Änderungen an versionierten Dateien.

## What Changes

- Der Abschnitt „Rolle“ des Review-Briefs verbietet auch Änderungen an Einstellungen des Rechners und seiner Werkzeuge.

Non-Goals: eine technische Sperre, Installationen im Worktree, die der Brief selbst verlangt. Keine Breaking Changes. Security: weniger Nebenwirkungen durch Reviewer, keine Daten betroffen. Zuordnung: Agent-Workflow, kein Produktverhalten.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: Anforderung zur Rolle des Reviewers im Review-Brief.

## Impact

- `.agents/skills/code-review/scripts/review_brief.py`, `tests/skills/test_review_brief.py`
