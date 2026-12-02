## Why

Delegierte Issue-Läufe (Subagent über das Agent-Tool, delegierter L4-Lauf eines deliver-issues-Batches) besitzen keinen eigenen T3-Thread. `link_pull_request` scheitert dort mit „The calling provider no longer owns an active thread run“, und `watch_pull_request` ist laut Tool-Beschreibung für Subagents nicht möglich. create-pull-request, pr-delivery und watch-pull-request verlangen beides aber vom ausführenden Agenten; deliver-issues regelt nicht, wer bei delegierten Läufen verknüpft und beobachtet (#461). Im Batch agent-retro-2026-12-01 scheiterte die Verknüpfung in jedem Delivery-Subagenten; der Orchestrator verknüpfte alle PRs nachträglich, einmal erst im zweiten Versuch nach einer Turn-Grenze.

## What Changes

- deliver-issues: Ein delegierter Lauf ohne eigenen Thread meldet die PR-URL sofort an den Orchestrator (ohne Kanal dafür spätestens in der Übergabe) und ruft keine thread-gebundenen T3-PR-Tools auf. Der Orchestrator ruft `link_pull_request` auf, legt keinen zusätzlichen Watch an und wiederholt einen fehlgeschlagenen Aufruf einmal nach der nächsten Turn-Grenze. Der delegierte Lauf wartet ohne T3-Watch mit `python3 scripts/pr_wait.py <pr> --timeout 110` in unterstützter Hintergrundausführung; ein fehlgeschlagener T3-Aufruf ist ein Umweg, kein Blocker.
- create-pull-request, read-pull-request, pr-delivery, merge-pull-request und watch-pull-request verweisen für delegierte Läufe ohne eigenen Thread auf diese Regel.

Non-Goals: keine Änderung an T3 oder an der GitHub-Issue-Verknüpfung (`issue_linkage.py`). Keine Produktänderung.

## Capabilities

### Modified Capabilities
- agent-workflows: T3-Registrierung und Watch bei delegierten Delivery-Läufen.
