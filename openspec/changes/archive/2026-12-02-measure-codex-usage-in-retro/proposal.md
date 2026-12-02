## Why

Ein T3-Thread kann nacheinander in Claude und Codex laufen. `scripts/agent-usage.py` liest nur Claude-Nachrichten mit `message.usage`; ein Codex-Transkript ergibt 0 Turns und Gewicht 0, obwohl es Nutzungsdaten enthält. Die Retro stellt fehlende Daten damit als gemessene Null dar (#432).

## What Changes

- `scripts/agent-usage.py` erkennt das Format je Transkript (Claude, Codex, unbekannt) und nimmt mehrere Eingaben an. Der bisherige Aufruf mit einem Claude-Sessionpfad bleibt gleich.
- Codex: bevorzugt `token_usage_record` (je `response_id` einmal, Wert `usage`), sonst `event_msg`/`token_count` mit `last_token_usage`, ohne kumulative Summen aufzuaddieren. `cached_input_tokens` ist Teil von `input_tokens`, Reasoning Teil des Outputs.
- Ausgabe nennt Provider und Abdeckung; Transkripte ohne erkannte Nutzungsdaten erscheinen als fehlend, nicht als 0. Das Gewicht bleibt ausdrücklich eine Näherung, keine Abrechnung.
- Retro-Skill Schritt 1: alle im Thread verwendeten Provider mit ihrem Transkript auswerten; fremde Sessions nicht allein über ähnliches Arbeitsverzeichnis oder Datum zuordnen.

Non-Goals: Abrechnungsgenaue Kosten, weitere Provider, automatisches Finden von Transkripten. Keine neuen Dependencies, keine Produktänderung.

## Capabilities

### Modified Capabilities
- agent-workflows: Retro-Verbrauchsauswertung über alle Provider eines Threads.
