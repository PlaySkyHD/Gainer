## ADDED Requirements

### Requirement: Entscheidungsabgleich im Refinement-Abschluss
Schritt 6 von `refinement` SHALL jede materielle Entscheidung zu Scope, Speicherung/Sync, Agent-Zugriff und Nutzerbedienung auf ihre Quelle prüfen: ausdrückliche Nutzerentscheidung oder belegter bestehender Produktvertrag. Technische Ausgestaltung SHALL getrennt stehen. Agent-Vorschlag, Ist-Verhalten oder unbeantwortete Empfehlung SHALL keine Nutzerentscheidung über eine neue Produktgrenze ersetzen; ohne Quelle bleibt die Frage offen, ohne ready und Todo.

#### Scenario: Bestehender lokaler Speicher bei Idee für synchronisierte Daten
- **GIVEN** eine Idee für Daten, die geräteübergreifend nutzbar sein könnten, und eine bestehende rein lokale Speicherung im Ist-Code
- **WHEN** das Refinement den Scope abschließt und der Nutzer Speicherung, Sync und MCP-Zugriff nicht entschieden hat
- **THEN** schließt es Backend-Sync oder MCP nicht als Scope aus, sondern gibt die Speicherfrage als offene Frage zurück und meldet weder ready noch Todo

#### Scenario: Unbeantworteter Bedienvorschlag
- **GIVEN** der Agent hat eine für das Nutzerverhalten materielle Bedienung vorgeschlagen, und der Nutzer hat darauf nicht geantwortet
- **WHEN** der Readiness-Check läuft
- **THEN** bleibt der Vorschlag eine offene Frage und verhindert ready

#### Scenario: Technische Ausgestaltung
- **GIVEN** eine bestätigte Produktentscheidung und eine vom Agenten gewählte technische Umsetzung
- **WHEN** das Refinement die Entscheidungen festhält
- **THEN** weist es die bestätigte Produktentscheidung mit Quelle und die technische Ausgestaltung getrennt aus
