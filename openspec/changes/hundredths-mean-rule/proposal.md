# Proposal

## Why

In #753 (PR #764) rechneten App und Server die „Ø Tagessumme“ des Koffeins zweimal verschieden; beide Fehler fand erst das Review nach grünen Fixture-Tests. Zuletzt rechnete die App das Mittel in `double`: (167,89 + 35,10) / 2 ergibt dort `101.49499999999999` und damit 101 mg, der Server mit `decimal` 101,495 → 101,50 → 102 mg. Die Fixture hatte keinen Fall, dessen Mittel genau auf der Hundertstel-Grenze liegt. `backend.instructions.md` verlangt Werte genau auf der Rundungsgrenze, nennt aber die Kante bei Mitteln und Quotienten nicht (#765).

## What Changes

- `.agents/instructions/backend.instructions.md`, Abschnitt „MCP-Connector“, Punkt „Rechnet die App eine Kennzahl selbst …“: nach dem Satz zur Fixture-Dokumentation die Regel einfügen, dass die App Mittel und Quotienten von Werten mit festen Nachkommastellen in ganzen Einheiten der letzten Stelle rechnet und erst danach rundet (bei Mitteln erst auf diese Stelle, dann auf die Anzeigestelle: 101,495 → 101,50 → 102 mg), mit Fixture-Fall genau auf der Grenze (Beispiel #753). Das Beispiel #709 bleibt.

Non-Goals: Codeänderungen (die App-Rechnung aus #753 ist mit `b2d33122` korrekt), `cardio_progress.dart` (keine Server-Parität), Prüfung weiterer Kennzahlen, eine zweite Fassung in `mobile.instructions.md`. Security: keine Secrets, Tokens oder Fitnessdaten.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung „Mittel und Quotienten in ganzen Einheiten der letzten Stelle“.

## Impact

- `.agents/instructions/backend.instructions.md`
- `openspec/specs/agent-workflows/spec.md` (beim Archivieren)
