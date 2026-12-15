# Proposal

## Why

Beim Bündeln im Refinement-Paket (#969, #974) scheiterte `set_issue_status.py --status Duplicate` mit „Closing an issue as a duplicate requires the issue it duplicates“: Das Skript setzt jeden Status über `setIssueStatus` und kennt kein Original-Issue. Der Umweg war eine rohe `closeIssue`-Mutation mit `duplicateIssueId` (#1041). `refinement-readiness.md` (Paketprüfung, Punkt 6) nennt kein Werkzeug für das Schließen als Duplikat.

## What Changes

- `set_issue_status.py`: neues Argument `--duplicate-of <n>`. Bei Zielkategorie `duplicate` schließt das Skript das offene Issue per `closeIssue(stateReason: DUPLICATE, duplicateIssueId)` mit der Node-ID des Originals im selben Repository und bestätigt danach `CLOSED`, Status Duplicate und `duplicateOf`. Fehlt das Argument oder ist das Issue mit anderem Status geschlossen: Exit 2 ohne Schreiben. Ein bestehendes Duplikat bestätigt es nur (`unchanged`). Selbstverweis oder `--duplicate-of` bei anderem Ziel: Exit 1 ohne Schreiben.
- `set-issue-status/SKILL.md`: Aufruf, neue Exit-2-Fälle und die `closeIssue`-Mutation im Rückfallweg.
- `refinement-readiness.md`, Paketprüfung Punkt 6: Schließen über set-issue-status mit `--status Duplicate --duplicate-of <führendes Issue>`.
- Tests in `tests/skills/test_set_issue_status.py`.

Non-Goals: Schließen bereits geschlossener Issues als Duplikat, Duplikate über Repository-Grenzen, Änderungen an `link-issue-relations`.

Security: keine Auswirkung auf App, API oder Daten; das Skript wertet nur Nummern und IDs aus. Breaking Changes: keine.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: neue Anforderung „Duplicate-Status mit Original-Issue“.

## Impact

`.agents/skills/set-issue-status/scripts/set_issue_status.py`, `.agents/skills/set-issue-status/SKILL.md`, `.agents/skills/refinement-readiness.md`, `tests/skills/test_set_issue_status.py`.
