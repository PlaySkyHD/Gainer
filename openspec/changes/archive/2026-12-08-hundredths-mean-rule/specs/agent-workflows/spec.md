## ADDED Requirements

### Requirement: Mittel und Quotienten in ganzen Einheiten der letzten Stelle
`.agents/instructions/backend.instructions.md` SHALL im Abschnitt „MCP-Connector“ verlangen, dass die App Mittel oder Quotienten von Werten mit festen Nachkommastellen in ganzen Einheiten der letzten Stelle (z. B. Hundertstel als `int`) rechnet und erst danach rundet, bei Mitteln erst auf diese Stelle, dann auf die Anzeigestelle, und dass die gemeinsame Fixture einen Fall enthält, dessen Mittel genau auf dieser Grenze liegt.

#### Scenario: Mittel genau auf x,xx5
- **GIVEN** die Fixture der Koffein-„Ø Tagessumme“ aus #753 mit den Tagessummen 167,89 mg und 35,10 mg
- **WHEN** App und Server das Mittel 101,495 mg berechnen, erst auf Hundertstel (101,50 mg) und dann auf ganze mg runden
- **THEN** liefern beide 102 mg, und die Backend-Instruction nennt dieses Beispiel neben #709
