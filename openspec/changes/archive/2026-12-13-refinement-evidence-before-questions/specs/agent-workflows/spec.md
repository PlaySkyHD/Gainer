## ADDED Requirements

### Requirement: Bestand vor der ersten Produktfrage im Refinement
Vor der ersten Produktfrage im Refinement SHALL der Agent den Bestand zum Thema belegen: vorhandene Funktionen in Code, Specs und MCP-Tools sowie tatsächlich erfasste Daten. Optionen SHALL er nur aus diesem Bestand ableiten und vorhandenes Verhalten in der Frage nennen. Die Regel gilt für Fragen in hybrid und für offene Fragen eines `blocked-needs-refinement` in agentic; sie steht einmal in `refinement-readiness.md`.

#### Scenario: Ideen-Issue nimmt eine fehlende Funktion an (hybrid)
- **GIVEN** ein Ideen-Issue nimmt an, eine Funktion fehle, und der Code enthält sie bereits
- **WHEN** der Agent das Issue in hybrid refinet
- **THEN** belegt er den Bestand vor der ersten Frage
- **AND** bietet keine Option an, die das Vorhandene neu baut, und nennt das vorhandene Verhalten in der Frage

#### Scenario: Offene Frage im agentic-Blocker
- **GIVEN** ein agentic-Refinement endet mit `blocked-needs-refinement`
- **WHEN** der Agent die offenen Fragen formuliert
- **THEN** nennt jede Frage das belegte vorhandene Verhalten und stützt sich nicht auf eine ungeprüfte Annahme aus dem Issue
