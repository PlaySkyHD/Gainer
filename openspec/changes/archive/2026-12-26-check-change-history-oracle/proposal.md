# Proposal

## Why

Der differenzielle Vergleich von App und Server findet nur Unterschiede. Steckt der Fehler im Entwurf, rechnen beide Seiten gleich falsch, und die gemeinsame Fixture hält ihn fest. In PR #1213 (Issue #1192) stimmten 2.000 erzeugte Fälle überein, trotzdem galt ein in derselben Woche von 5 auf 3 korrigiertes erstes Wochenziel für alle früheren Wochen. Das kostete einen Revert des Archivs, einen Fix (`e7c45d41`) und eine zweite Review-Runde.

## What Changes

- `backend.instructions.md`, Abschnitt „MCP-Connector“, verlangt für Ergebnisse, die von der Reihenfolge gespeicherter Änderungen abhängen, zusätzlich zum differenziellen Vergleich ein unabhängiges Soll im selben temporären Skript.
- Die Regel nennt drei Pflichtfolgen: erste Änderung überhaupt, zwei im selben Zeitraum, Zurücknehmen. Zufällige Folgen mit höchstens einer Änderung je Woche zeigten den Fehler in der Nachstellung nicht.

Non-Goals: Produktcode, Fixtures, dauerhafte Tests, `testing.instructions.md`, ein gemeinsames Vergleichsskript und Formularzustand (#1219). Der bestehende Punkt zum differenziellen Vergleich bleibt unverändert. Keine Breaking Changes. Security: keine Auswirkung, weil sich nur Agent-Regeln ändern. Zuordnung: Agent-Tooling, keine Produktjourney; keine APIs, Datenmodelle oder Backend-Komponenten betroffen.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung „Unabhängiges Soll für Änderungsverläufe“.

## Impact

- `.agents/instructions/backend.instructions.md`
- `openspec/specs/agent-workflows/spec.md` (beim Archivieren)
