## ADDED Requirements

### Requirement: Verbrauch eines delegierten Subagents in der Retro
Retro Schritt 1 SHALL festlegen, dass ein über das Agent-Tool delegierter Subagent für `scripts/agent-usage.py` nur sein eigenes Transkript `<session-id>/subagents/agent-<id>.jsonl` übergibt, gefunden über seine Abschluss-ID in `~/.claude/projects/<slug>/*/subagents/*.jsonl`. Findet die Suche keine oder mehrere Dateien, SHALL die Retro die Einschränkung nennen statt Werte der ganzen Sitzung zu berichten. `agent-usage.py` SHALL für eine solche Datei nur diese auswerten.

#### Scenario: Eigenes Subagent-Transkript
- **GIVEN** eine Sitzung mit Hauptdatei und zwei Subagent-Transkripten
- **WHEN** der Subagent seine Retro mit seiner Datei ausführt
- **THEN** zählt `agent-usage.py` genau 1 Transkript
