## ADDED Requirements

### Requirement: Ausgelieferte MCP-Skills bei geänderten Daten oder Tools
Ändert ein Issue, was Gainer erfasst, berechnet oder über MCP-Tools liefert, SHALL das Refinement-Design die Skills unter `src/Gainer.Api/Mcp/Skills/` einschließlich `references/` und `GainerMcpGuidance.Instructions` auf betroffene Aussagen prüfen und jede betroffene Datei mit konkreter Anpassung in den Scope nehmen oder die Nichtbetroffenheit begründen. Delivery-Readiness SHALL einen fehlenden Nachweis als Lücke melden; Umsetzung und Review SHALL dieselbe Prüfung am Diff vornehmen.

#### Scenario: Neue erfasste Datenart
- **GIVEN** ein Issue erfasst künftig Koffein je Eintrag und liefert es über ein neues Tool
- **WHEN** das Refinement das Design festlegt
- **THEN** sucht es mit `git grep -n -i 'caffeine' origin/main -- src/Gainer.Api/Mcp` nach Aussagen, nimmt eine Skill-Datei mit „does not log caffeine“ samt Korrektur in den Scope und begründet für unveränderte Treffer die Nichtbetroffenheit

#### Scenario: Fehlender Nachweis im Delivery-Preflight
- **GIVEN** ein Issue ändert ein Ergebnisfeld eines MCP-Tools und nennt weder angepasste Skills noch eine begründete Nichtbetroffenheit
- **WHEN** refine-issue die Bereitschaft im Delivery-Readiness-Modus prüft
- **THEN** liefert es `blocked-needs-refinement` mit der fehlenden MCP-Skill-Prüfung als Lücke

#### Scenario: Issue ohne Datenänderung
- **GIVEN** ein Issue ändert nur Layout oder Farben der App
- **WHEN** Refinement und Delivery-Readiness prüfen
- **THEN** verlangen sie keinen MCP-Skill-Nachweis

#### Scenario: Review eines Tool-Diffs
- **GIVEN** ein PR fügt einem MCP-Tool ein Feld hinzu und ein Skill sagt weiterhin, Gainer liefere diesen Wert nicht
- **WHEN** das Code-Review den Diff prüft
- **THEN** meldet es die veraltete Skill-Aussage als Befund
