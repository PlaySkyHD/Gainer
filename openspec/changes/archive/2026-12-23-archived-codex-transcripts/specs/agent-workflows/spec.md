## ADDED Requirements

### Requirement: Archivierte Codex-Transkripte in der Verbrauchsauswertung
Die Retro SHALL Codex-Transkripte des eigenen Threads unter `~/.codex/sessions/` und `~/.codex/archived_sessions/` suchen und die Zahl der gefundenen Dateien mit der Zahl der vom Thread gestarteten Codex-Tasks abgleichen, plus eins, wenn der Thread selbst in Codex lief. Weicht sie ab, SHALL die Retro die Lücke berichten. Das Verbot, fremde Sitzungen auszuwerten oder ein Transkript nur nach Ordner oder Datum zuzuordnen, SHALL für beide Ordner gelten.

#### Scenario: Ein Teil der Transkripte ist archiviert
- **GIVEN** ein Thread startete sechs Codex-Tasks, ein Transkript liegt unter `sessions/`, fünf liegen unter `archived_sessions/`
- **WHEN** die Retro den Verbrauch auswertet
- **THEN** übergibt sie alle sechs Dateien an `scripts/agent-usage.py`

#### Scenario: Ein Transkript fehlt in beiden Ordnern
- **GIVEN** ein Thread startete sechs Codex-Tasks, in beiden Ordnern zusammen finden sich nur fünf zugehörige Transkripte
- **WHEN** die Retro den Verbrauch auswertet
- **THEN** berichtet sie, dass ein Transkript fehlt, statt die Auswertung als vollständig auszuweisen

#### Scenario: Der Thread lief selbst in Codex
- **GIVEN** ein Thread lief selbst in Codex und startete zwei Codex-Tasks
- **WHEN** die Retro drei zugehörige Transkripte findet
- **THEN** übergibt sie alle drei Dateien an `scripts/agent-usage.py` und berichtet keine Lücke
