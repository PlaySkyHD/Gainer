## ADDED Requirements

### Requirement: Gemeinsame Fixtures decken Schwellen und Rundung ab
`.agents/instructions/backend.instructions.md` SHALL im Abschnitt „MCP-Connector“ verlangen, dass gemeinsame Fixtures unter `contracts/fixtures/` bei fachlichen Schwellen zulässige Werte knapp darunter, genau darauf und knapp darüber enthalten, bei Rundung zusätzlich Werte beiderseits und genau auf der relevanten Rundungsgrenze, und dass die Fixture Präzision, Rundungsmodus und Reihenfolge von Rundung und Vergleich dokumentiert. Einen universellen Rundungsmodus SHALL sie nicht vorschreiben.

#### Scenario: Fachliche Schwelle
- **GIVEN** ein Agent legt für eine von App und Server gerechnete Kennzahl mit fachlicher Schwelle eine gemeinsame Fixture an
- **WHEN** er die Backend-Instruction liest
- **THEN** verlangt sie zulässige Werte knapp unter, genau auf und knapp über der Schwelle

#### Scenario: Rundungsgrenze
- **GIVEN** die Kennzahl wird vor dem Vergleich gerundet, wie die Koffein-Tagessumme aus #709
- **WHEN** der Agent die Backend-Instruction liest
- **THEN** verlangt sie zusätzlich Werte beiderseits und genau auf der Rundungsgrenze, die Dokumentation von Präzision, Rundungsmodus und Reihenfolge und nennt als Beispiel 400,2 mg → 400 mg ohne Hinweis sowie 400,5 mg → 401 mg mit Hinweis
