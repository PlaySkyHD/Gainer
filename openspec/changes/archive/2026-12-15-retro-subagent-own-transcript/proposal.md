# Proposal

## Why

Retro Schritt 1 nennt für `scripts/agent-usage.py` nur den Sitzungspfad `~/.claude/projects/<slug>/<session-id>`. Ein über das Agent-Tool delegierter Subagent zählte damit die Elternsitzung samt aller Geschwister-Subagents statt des eigenen Laufs (#1066). Sein eigenes Transkript liegt als `<session-id>/subagents/agent-<id>.jsonl` daneben; der Subagent kennt seine Sitzungs-ID nicht, findet die Datei aber über seine Abschluss-ID.

## What Changes

- `.agents/skills/retro/SKILL.md` Schritt 1: Ein delegierter Subagent übergibt nur seine eigene Datei, gefunden per `grep -l '<completion ID>' ~/.claude/projects/<slug>/*/subagents/*.jsonl`; bei keiner oder mehreren Fundstellen nennt die Retro die Einschränkung statt Sitzungswerten.
- `scripts/agent-usage.py`: ein Satz im Modul-Docstring zum Einzeldatei-Aufruf, keine Logikänderung.
- `tests/skills/test_agent_usage.py`: Test, dass eine einzelne Subagent-Datei neben Hauptdatei und Geschwister genau 1 Transkript zählt.

Non-Goals: Codex-Subagents, Änderung der Zähllogik, Erkennung des eigenen Transkripts im Skript, rückwirkende Korrektur alter Retros. Über `delegate_task` gestartete Agents laufen als eigene Sitzung; dort bleibt der Sitzungspfad richtig. Keine Breaking Changes, keine APIs, Datenmodelle oder Produktkomponenten betroffen; Phase: Agent-Werkzeuge.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung zum Verbrauch eines delegierten Subagents in der Retro.

## Impact

`.agents/skills/retro/SKILL.md`, `scripts/agent-usage.py`, `tests/skills/test_agent_usage.py`.
