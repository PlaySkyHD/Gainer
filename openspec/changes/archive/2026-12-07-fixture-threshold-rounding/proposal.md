# Proposal

## Why

Im Review zu #709 (PR #718) verglich der Server die ungerundete Koffein-Tagessumme mit 400 mg, die App die auf ganze mg gerundete Summe: 400,2 mg ergaben in der App 400 mg ohne Hinweis, im Connector `overDailyLimit: true`. Die ganzzahligen gemeinsamen Fixtures blieben grün; der Fix kostete einen weiteren Commit und eine Review-Runde. Die Backend-Instruction verlangt im Abschnitt „MCP-Connector“ zwar eine gemeinsame Fixture, sagt aber nicht, welche Grenz- und Rundungsfälle sie abdecken muss.

## What Changes

- `.agents/instructions/backend.instructions.md`: Der Fixture-Punkt im Abschnitt „MCP-Connector“ verlangt bei fachlichen Schwellen zulässige Werte knapp darunter, genau darauf und knapp darüber, bei Rundung zusätzlich Werte beiderseits und genau auf der relevanten Rundungsgrenze, und dass die Fixture Präzision, Rundungsmodus und Reihenfolge von Rundung und Vergleich dokumentiert. Beispiel #709: 400,2 mg → 400 mg ohne Hinweis, 400,5 mg → 401 mg mit Hinweis.

Non-Goals: keine Überarbeitung vorhandener Fixtures, keine Änderung an Koffein, App-/MCP-Verhalten, Schwellen, Berechnungen oder Testinfrastruktur, kein universeller Rundungsmodus für andere Kennzahlen, keine zweite Regelkopie in der Mobile-Instruction (sie verweist bereits auf den Backend-Abschnitt).

Security-Auswirkungen: keine. Breaking Changes: keine. Keine APIs, Datenmodelle oder Backend-Komponenten betroffen; reine Agent-Anleitung, Querschnitt ohne Zuordnung zur Kernjourney.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: neue Anforderung zur Auswahl gemeinsamer Grenz- und Rundungsfixtures in der Backend-Instruction.

## Impact

Betroffen ist nur `.agents/instructions/backend.instructions.md`. Laufzeit, Datenverarbeitung, Privacy-Artefakte, Oberfläche und Motion bleiben unverändert.
