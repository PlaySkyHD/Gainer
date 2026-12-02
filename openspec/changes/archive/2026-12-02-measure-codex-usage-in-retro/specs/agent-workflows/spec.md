## ADDED Requirements

### Requirement: Verbrauchsauswertung über alle Provider eines Threads
Die Retro SHALL Verbrauch für jeden im Thread verwendeten Provider aus dessen Transkript auswerten. `scripts/agent-usage.py` SHALL Claude- und Codex-Transkripte erkennen, mehrere Eingaben annehmen und jede Antwort genau einmal zählen. Fehlende Nutzungsdaten SHALL als fehlende Abdeckung erscheinen, nicht als gemessene Null. Der bisherige Claude-Aufruf SHALL unverändert funktionieren.

#### Scenario: Gemischter Claude-/Codex-Thread
- **GIVEN** ein Thread lief zuerst in Claude und danach in Codex
- **WHEN** die Retro beide zugeordneten Transkripte an `agent-usage.py` übergibt
- **THEN** weist die Ausgabe beide Provider mit ihrem Gewicht aus, ohne Codex-Antworten doppelt zu zählen.

#### Scenario: Transkript ohne Nutzungsdaten
- **GIVEN** ein Eingabetranskript hat ein unbekanntes Format oder keine Nutzungsdatensätze
- **WHEN** die Auswertung läuft
- **THEN** meldet sie dieses Transkript als nicht abgedeckt und gibt dafür keinen Wert 0 als Messung aus.
