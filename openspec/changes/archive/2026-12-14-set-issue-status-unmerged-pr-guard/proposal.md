# Proposal

## Why

`set_issue_status.py --status Done` schloss zweimal ein Issue, obwohl der einzige schließend verknüpfte PR noch offen war: #854 mit PR #972 und #1030 mit PR #1038. Beide Male lehnte GitHub den vorangehenden `gh pr merge` wegen Konflikten ab, und der verkettete Statusaufruf lief trotzdem. `check_transition` prüft nur Wiederöffnen und Rückstufen; die Regel „Done erst nach vollständiger Akzeptanz“ steht nur als Text in `set-issue-status/SKILL.md` (#976).

## What Changes

- `QUERY` in `.agents/skills/set-issue-status/scripts/set_issue_status.py` liest am Issue `closedByPullRequestsReferences(first: 20, includeClosedPrs: true)` mit `number`, `state` und `pageInfo.hasNextPage`. Ein sichtbarer gemergter PR erlaubt Done auch bei `hasNextPage`. Ist die Liste unvollständig und kein gemergter PR sichtbar, endet nur die neue Prüfung mit `ValueError` (Exit 1); andere Übergänge, bereits gesetztes Done und das Kontrolllesen nach dem Schreiben bleiben davon unberührt (Codex-Review Runden 1 und 3).
- `check_transition` blockiert ein Ziel der Kategorie `completed` (Done) mit Exit 2 ohne Schreiben, wenn mindestens ein verknüpfter PR `OPEN` und keiner `MERGED` ist. Meldung: `blocked-status: linked PR #<n> is not merged; merge first or pass --allow-unmerged`.
- Neues Flag `--allow-unmerged` für ausdrücklich autorisierte Fälle; `SKILL.md` nennt den neuen Blockfall und das Flag, und der GraphQL-Rückfallweg liest die verknüpften PRs und wendet dieselbe Regel an.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: ADDED „Done nur nach gemergtem verknüpftem PR“.

## Impact

- Betroffen: `set_issue_status.py`, `set-issue-status/SKILL.md`, `tests/skills/test_set_issue_status.py`. Kein Produktverhalten, keine APIs oder Datenmodelle, daher keine Zuordnung zur Kernjourney.
- Non-Goals: Prüfungen für Not planned und Duplicate (sie behaupten keine erfüllte Akzeptanz), `In review` ohne offenen PR, Schließen als Duplikat (#1041), Änderungen an `pr-delivery` und `merge-pull-request`.
- Security: nur ein zusätzliches Feld in derselben lesenden GraphQL-Abfrage; keine Tokens in Meldungen. Breaking Changes: Done bei offenem, nicht gemergtem PR braucht künftig `--allow-unmerged`.
