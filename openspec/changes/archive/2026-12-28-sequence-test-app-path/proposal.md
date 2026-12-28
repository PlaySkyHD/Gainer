# Proposal: Folgentest über den Weg der App mit Gegenprobe

## Why

Bei #1217 enthielt der Fix nach Runde 2 wie vorgeschrieben einen Test aller kurzen Schrittfolgen gegen ein unabhängiges Soll. Runde 3 fand trotzdem zwei Lücken: Der Test baute die Eingabe selbst nach und nahm eine feste Lieferreihenfolge an, die Apple Health nicht zusichert, und ein Zweig der Entscheidungstabelle wurde nie erreicht. Der Lauf brauchte deshalb eine Nutzerfreigabe für eine vierte Review-Runde (#1340).

## What Changes

- `testing.instructions.md`, Abschnitt „Bevorzugt“, verlangt für solche Tests denselben Eingabeweg wie in der App, beide Reihenfolgen bei einer Quelle ohne zugesicherte Reihenfolge und vor dem Push eine Gegenprobe je Regel.

**Non-Goals:** bestehende Tests nachrüsten, Änderungen an `code-review/SKILL.md` oder an Code. Keine Breaking Changes.

## Capabilities

### Modified Capabilities

- `agent-workflows`: neue Anforderung „Folgentest über den Weg der App mit Gegenprobe“.

## Impact

- `.agents/instructions/testing.instructions.md`. Kein Produktcode, keine APIs, Datenmodelle oder Backend-Komponenten.
- Sicherheit: keine Auswirkungen.
