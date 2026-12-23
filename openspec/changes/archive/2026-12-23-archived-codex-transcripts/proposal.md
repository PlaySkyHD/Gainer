# Proposal

## Why

Codex verschiebt archivierte Sitzungen nach `~/.codex/archived_sessions/`. Schritt 1 der Retro und der Kopfkommentar von `scripts/agent-usage.py` nennen nur `~/.codex/sessions/`. In der Retro zu #1150 (PR #1160) fand die Suche deshalb nur eines von sechs Codex-Transkripten; die Auswertung wies für Codex 2,9 % statt 22,9 % des Verbrauchs aus, ohne Hinweis auf die Lücke (#1168).

## What Changes

- Retro Schritt 1 nennt beide Ordner und verlangt, die Zahl der gefundenen Dateien mit der Zahl der gestarteten Codex-Tasks (plus eins, wenn der Thread selbst in Codex lief) abzugleichen und eine Lücke zu berichten.
- Der Kopfkommentar von `scripts/agent-usage.py` nennt den Ordner archivierter Transkripte.

Non-Goals: keine Codeänderung am Skript und keine automatische Suche darin, weil es die Zuordnung zum Thread nicht kennt. Die Regel, keine fremden Sitzungen auszuwerten oder nur nach Ordner oder Datum zuzuordnen, bleibt und gilt für beide Ordner. Keine Breaking Changes, keine Security-Auswirkungen. Zuordnung: Agent-Tooling, keine Produktjourney; keine APIs, Datenmodelle oder Backend-Komponenten betroffen.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung „Archivierte Codex-Transkripte in der Verbrauchsauswertung“. „Verbrauchsauswertung über alle Provider eines Threads“ und die Anforderung zum Subagent-Transkript bleiben unverändert.

## Impact

- `.agents/skills/retro/SKILL.md`
- `scripts/agent-usage.py` (nur Kopfkommentar)
- `openspec/specs/agent-workflows/spec.md` (beim Archivieren)
