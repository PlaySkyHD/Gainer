# Proposal

## Why

In der Lieferung von #1206 (PR #1252) startete das Werkzeug den nativen Review-Subagent trotz `run_in_background: false` im Hintergrund. `code-review/SKILL.md` Schritt 2 setzt voraus, dass der Aufruf bis zum Bericht blockiert, und der Brief-Satz in `deliver-issues/SKILL.md` erlaubt für diesen Fall kein Turn-Ende. Der Lauf überbrückte rund 10 Minuten mit `sleep` und Abfragen der Ausgabedatei. Der Hintergrundstart ist dokumentiertes Verhalten von Claude Code (<https://code.claude.com/docs/en/sub-agents.md>, abgerufen am 2026-12-26).

## What Changes

- `code-review/SKILL.md` Schritt 2 regelt den Hintergrundstart: auf die Abschlussmeldung warten, kein zweiter Claude-Reviewer, keine Abfrage der Ausgabedatei. Ein Lauf mit eigenem Thread beendet dafür seinen Turn. Ein Lauf ohne eigenen Thread hält ihn offen und gibt nach 30 Minuten ohne Bericht `blocked-review` zurück.
- `deliver-issues/SKILL.md` verweist im Brief-Satz und im Punkt „Kein Ersatzagent …“ auf diese Regel.

Non-Goals: `batch-delivery.md`, `pr-delivery`, `watch-pull-request`, Einstellungen der Agent-Umgebung. Der Vordergrundstart bleibt die Vorgabe. Keine Breaking Changes. Security: keine Auswirkung, weil sich nur Agent-Regeln ändern. Zuordnung: Agent-Tooling, keine Produktjourney; keine APIs, Datenmodelle oder Backend-Komponenten betroffen.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung „Review-Subagent startet trotz Vordergrund-Vorgabe im Hintergrund“, geänderte Anforderung „Brief verbietet Turn-Ende nach Teilskill“.

## Impact

- `.agents/skills/code-review/SKILL.md`
- `.agents/skills/deliver-issues/SKILL.md`
- `openspec/specs/agent-workflows/spec.md` (beim Archivieren)
