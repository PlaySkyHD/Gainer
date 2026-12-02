## Why

Jede Delivery setzt den nativen Issue-Status zwei- bis dreimal (In progress, In review, gegebenenfalls Done). Der Skill set-issue-status enthält dafür nur GraphQL-Vorlagen, deshalb baut jeder Lauf dieselbe Folge als Temporärskript nach: Node-ID und Status-Werte lesen, Namen auflösen, `setIssueStatus` aufrufen, GraphQL-`errors` prüfen, neu lesen (#519, beobachtet bei #499/PR #518). Im Repository gibt es keinen Helfer mit `setIssueStatus`.

## What Changes

- Neuer Helfer `.agents/skills/set-issue-status/scripts/set_issue_status.py --repo <owner/repo> --issue <n> --status "<Name>" [--dry-run]`: löst die Status-ID eindeutig per Namen mit Pagination auf, schreibt nicht bei bereits passendem Status, behandelt GraphQL-`errors` bei HTTP 200 als Fehler, liest danach neu und prüft Status sowie erwartetes open/closed. Ausgabe als JSON mit vorher/nachher.
- Schutz ohne Schreiben (Exit 2): fremder Assignee, Wiederöffnen eines geschlossenen Issues ohne `--allow-reopen`, Rückstufung gestarteter Arbeit auf Backlog/Todo ohne `--allow-downgrade`.
- Der Skill deklariert den Helfer in `direct_scripts` und verweist darauf; die fachliche Besitzprüfung bleibt im Skill.
- Offline-Tests mit gefaktem GitHub-Transport unter `tests/skills/`.

Non-Goals: keine Änderung an Lifecycle-Regeln, Assignees oder anderen Skills; keine Produktänderung.

## Capabilities

### Modified Capabilities
- agent-workflows: Statuswechsel über einen geprüften Helfer.
