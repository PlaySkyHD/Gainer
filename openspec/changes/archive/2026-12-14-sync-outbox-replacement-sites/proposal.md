# Proposal

## Why

In PR #853 (#828) gingen wartende Änderungen eines gespeicherten Lebensmittels beim Archivieren verloren, nacheinander auf zwei Wegen: erst beim Erzwingen (`_requeueLocalState`), dann bei einer fremden Änderung (`_replaceWaiting`). Der erste Fix deckte nur einen Weg ab; der zweite kostete einen weiteren Head, CI-Lauf und eine Review-Runde (#861). `.agents/instructions/sync.instructions.md` nennt die Stellen nicht, die wartende Outbox-Einträge einer Ressource zusammenfassen oder ersetzen. Neben den drei Stellen aus dem Befund ersetzt auch `adoptLocalDay` (`day_adoption.dart`) beim Pull die wartenden Einträge eines nie bestätigten Tags.

## What Changes

- `.agents/instructions/sync.instructions.md`: neuer Punkt direkt nach „Ein wartender Stand je Ressource …“. Er nennt die vier Stellen mit Datei und Auslöser (`_coalescingTail`, `_requeueLocalState`, `_replaceWaiting`, `adoptLocalDay` nur für `_dayMerges`), `replacementMutations` als Aufteilung beim Ersetzen, die Ausschlüsse in `_coalescingTail` (`_archives`, `_archivesOverWaitingEdits`) als Weg beim Speichern und die Pflicht, eine Typregel an jeder betroffenen Stelle umzusetzen und zu testen.
- Spec `agent-workflows`: neue Anforderung „Stellen für wartende Outbox-Einträge in den Sync-Instructions“.

Non-Goals: kein Code unter `apps/mobile/lib/data/repositories/sync/**`, kein Vereinheitlichen von Zusammenfassen und Ersetzen, keine neuen Tests im Code, keine Änderung an `offline-sync`. MCP-Skills unter `src/Gainer.Api/Mcp/Skills` bleiben unverändert, kein Verhalten ändert sich.

Security: keine Auswirkung. Breaking Changes: keine.

## Capabilities

### New Capabilities

- keine

### Modified Capabilities

- `agent-workflows`: neue Anforderung zu den Stellen, die wartende Outbox-Einträge zusammenfassen oder ersetzen.

## Impact

Nur Agent-Instruction und Spec. Keine APIs, Datenmodelle, App- oder Backend-Komponenten betroffen; Phase: Agent-Workflow, keine Kernjourney.
