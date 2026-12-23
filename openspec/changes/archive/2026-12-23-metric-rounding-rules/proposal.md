# Proposal

## Why

Die Delivery von #1149 (PR #1155) brauchte fünf Review-Runden. Fast alle Befunde hatten eine Wurzel: Die App rechnet mit `double`, der Server mit `decimal`, und gleiche oder genau auf der Rundungsgrenze liegende Werte trennen sich. Die Regel „Rechnet die App eine Kennzahl selbst, rechnet der Server sie gleich“ behandelt nur Werte mit festen Nachkommastellen und verlangt vor dem ersten Review keinen Vergleich beider Rechenwege. Ein temporäres Vergleichsskript fand danach in einem Lauf alle verbliebenen Abweichungen (#1159).

## What Changes

- `backend.instructions.md`, Abschnitt „MCP-Connector“: neue Regel für Kennzahlen aus nicht endlichen Quotienten (1RM, Mittel und Prozentwerte daraus), mit Abgrenzung zur bestehenden Regel für Werte mit festen Nachkommastellen, zu Fachspecs, die Runden vor dem Vergleich verlangen, und zu einstelligen Anzeigen.
- Ebenda: neue Regel, geänderte gemeinsame Rechnungen, Rundungen und Schwellen vor dem ersten Review differenziell zwischen Dart und C# zu vergleichen.

Non-Goals: kein dauerhaftes Vergleichsskript, keine Änderung an Produktcode, keine Kopien der Regel in anderen Instructions, kein universeller Rundungsmodus. Keine Breaking Changes, keine Security-Auswirkungen. Zuordnung: Agent-Tooling, keine Produktjourney; keine APIs, Datenmodelle oder Backend-Komponenten betroffen.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderungen „Rundung von Kennzahlen aus nicht endlichen Quotienten“ und „Differenzieller Vergleich vor dem ersten Review“. „Gemeinsame Fixtures decken Schwellen und Rundung ab“ und „Mittel und Quotienten in ganzen Einheiten der letzten Stelle“ sowie „Vergleich mit dem letzten Mal“ in `training-statistics` bleiben unverändert.

## Impact

- `.agents/instructions/backend.instructions.md`
- `openspec/specs/agent-workflows/spec.md` (beim Archivieren)
