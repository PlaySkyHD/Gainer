# Proposal

## Why

Beim Design zu #1137 (PR #1138) stand, bei vollständigem Satz sei `onTap` ohnehin `null`, „Vorwert übernehmen“ und „abhaken“ kämen also nicht gleichzeitig vor. Für `ExerciseKind.bodyweightLoaded` stimmt das nicht. Der Satz ist schon mit Wdh. vollständig, und das leere Kg-Feld kann noch einen Gewichts-Platzhalter zeigen. Erst das Codex-Review hat das gefunden. Die Folge waren ein Archiv-Revert, ein nachgeschärftes Spec-Delta und eine zusätzliche Review-Runde. Was einen Satz vollständig macht, legt `isSetRecorded` in `apps/mobile/lib/domain/models/training/workout_rules.dart` je Übungstyp fest. `.agents/instructions/mobile.instructions.md` hat eine Prüfliste für Vorwerte, aber keine für die Vollständigkeit je Übungstyp (#1139).

## What Changes

- Neuer Regelpunkt in `.agents/instructions/mobile.instructions.md`, Abschnitt „Aufbau“, direkt nach dem Punkt zu Vorwerten und ihren Quellen. Hängt Verhalten davon ab, ob ein Satz vollständig ist (Haken, Statusfeld, Pausenvorwahl, „Als Nächstes“), geht der Agent jeden `ExerciseKind` gegen `isSetRecorded` durch:
  - `strength` und `assisted` sind erst mit Gewicht und Wdh. vollständig;
  - `bodyweightLoaded` und `bodyweightOnly` sind schon mit Wdh. vollständig;
  - bei `bodyweightLoaded` kann ein leeres Kg-Feld dann noch einen Gewichts-Platzhalter zeigen. `bodyweightOnly` hat kein Kg-Feld.
- Spec `agent-workflows`: neue Anforderung „Satzvollständigkeit je Übungstyp in Mobile-Regeln prüfen“.

Non-Goals: kein App-Code, keine Änderung an `isSetRecorded`, keine automatische Prüfung. Die Vorwert-Regel bleibt unverändert.

Security-Auswirkungen: keine. Breaking Changes: keine. Keine APIs, Datenmodelle oder Backend-Komponenten betroffen, nur eine Agentenregel.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: neue Anforderung „Satzvollständigkeit je Übungstyp in Mobile-Regeln prüfen“.

## Impact

`.agents/instructions/mobile.instructions.md` (Abschnitt „Aufbau“), `openspec/specs/agent-workflows/spec.md`.
