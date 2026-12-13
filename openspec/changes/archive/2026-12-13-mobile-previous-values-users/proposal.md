# Proposal

## Why

In #897 (Vorschlag als Vorwert) wurde zuerst nur die Satzzeile umgestellt. Weitere Nutzer der Vorwerte fanden erst zwei Review-Runden: Uhr, „Als Nächstes“ (`_nextSetLabel`) und das Wieder-Öffnen eines Satzes (`_canReopen`). Das kostete einen Archiv-Revert, eine Spec-Änderung und zwei zusätzliche Fix- und Review-Runden. `.agents/instructions/mobile.instructions.md` nennt bei den Vorwerten nur die Zuordnung je Position. Dass die App sie an vielen Stellen und aus zwei Quellen liest, steht dort nicht (#907).

## What Changes

- Neuer Regelpunkt in `.agents/instructions/mobile.instructions.md`, Abschnitt „Aufbau“, direkt nach „Abgeleitete Zuordnungen …“. Ändert ein Feature, was als Vorwert gilt oder angezeigt wird, prüft der Agent jeden Nutzer beider Quellen:
  - Suche mit `grep -rlnE 'previousValues|placeholderValues' apps/mobile/lib`;
  - `previousValues` sind die Werte vom letzten Mal, `placeholderValues` der Vorschlag oder die Vorwerte.
  - Die Regel nennt die bekannten Nutzer: Satzzeile, `_canReopen`, `_nextSetLabel`, Aufwärmhinweis, Uhr, Live-Aktivität und „Mit Vorwerten beenden“.
  - Für jeden Nutzer legt der Agent die geltende Quelle fest und hält sie in der Spec fest.
  - Ändert sich, wie Vorwerte ermittelt werden, werden `PreviousValues.cs` und die Fixture `contracts/fixtures/previous-values.json` nachgezogen.
- Spec `agent-workflows`: neue Anforderung „Nutzer der Vorwerte in Mobile-Regeln prüfen“.

Non-Goals: kein App- oder Server-Code; keine automatische Prüfung (es gibt kein mechanisches Muster, welche Quelle fachlich richtig ist); nicht die Fortsetzen-Regel (#893) und nicht die Vorschlagslogik (#959).

Security-Auswirkungen: keine. Breaking Changes: keine. Keine APIs, Datenmodelle oder Backend-Komponenten betroffen; nur eine Agentenregel. Gehört zur Entwicklungsumgebung, nicht zur Produkt-Journey.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: neue Anforderung „Nutzer der Vorwerte in Mobile-Regeln prüfen“.

## Impact

`.agents/instructions/mobile.instructions.md` (Abschnitt „Aufbau“), `openspec/specs/agent-workflows/spec.md`.
