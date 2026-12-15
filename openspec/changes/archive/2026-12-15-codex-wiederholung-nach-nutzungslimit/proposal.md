# Proposal

## Why

Scheitert das Codex-Review einer Runde an einem Nutzungslimit, nennt Codex eine Reset-Uhrzeit oft nur wenige Minuten später. `code-review` behandelt jeden gescheiterten Task sofort als „nicht verfügbar“ und regelt keinen Zeitpunkt für eine Wiederholung. In zwei Läufen (PR #1085, PR #1086) starteten Wiederholungen vor dem Reset, scheiterten erneut und erzeugten zusätzliche Tasks, IDs und Wartebefehle (Issue #1088).

## What Changes

- `code-review` wiederholt einen Codex-Task, der mit einem Nutzungslimit samt Reset-Uhrzeit scheitert, genau einmal mit der neuen `clientRequestId` `review-<issue>-codex-round<n>-retry1`, frühestens ab der Minute nach der Uhrzeit (geprüft mit `date`), sofern die Uhrzeit höchstens 30 Minuten nach Abschluss des Claude-Reviews liegt; ist sie seit dem Fehlschlag schon verstrichen, sofort.
- Liegt die Uhrzeit später, liegt sie ohne Datum vor dem Fehlschlag oder scheitert die Wiederholung, gilt Codex wie bisher als nicht verfügbar; Meldung und Uhrzeit werden als Grund belegt.
- Punkt **Brief**: Die `clientRequestId` bleibt bei Wiederholungen desselben Aufrufs stabil; der Neustart nach Nutzungslimit nutzt die Endung `-retry1`.

Non-Goals: andere Codex-Fehlerarten, Wiederholung des Claude-Reviews, Änderungen an `review_brief.py` oder `merge-gate.md`. Keine Security-Auswirkungen, keine Breaking Changes; keine APIs, Datenmodelle oder Backend-Komponenten betroffen. Zuordnung: Agenten-Workflow, nicht Teil der Produkt-Kernjourney.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung „Codex-Wiederholung nach Nutzungslimit mit Reset-Zeit“; die Anforderung „Zusätzliches Codex-Review je Runde“ bleibt unverändert.

## Impact

`.agents/skills/code-review/SKILL.md`, Abschnitt „Zusätzliches Codex-Review“ (Punkte Brief und Nichtverfügbarkeit); Hauptspec `openspec/specs/agent-workflows/spec.md`.
