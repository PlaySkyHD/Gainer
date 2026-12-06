## ADDED Requirements

### Requirement: Release-Hinweis für KI-Assistenten
Der Skill `release` SHALL den Abschnitt `## KI-Assistenten` nach „Fehlerbehebungen“ aufnehmen, wenn sich seit `lastTag` MCP-Tools (neu, entfernt, umbenannt, Parameter oder Antwortfelder), Skills unter `src/Gainer.Api/Mcp/Skills/` oder `GainerMcpGuidance.cs` ändern; im Zweifel SHALL er ihn aufnehmen und bei der Zustimmung zeigen. Er SHALL zum Aktualisieren des Connectors auffordern und je Bereich einen Punkt aus Nutzersicht nennen. Sonst SHALL der Abschnitt fehlen.

#### Scenario: Nur ein MCP-Skill geändert
- **GIVEN** seit `lastTag` ändert sich nur `src/Gainer.Api/Mcp/Skills/supplement-evidence/SKILL.md`, an den Tools nichts
- **WHEN** der Skill die Notes schreibt
- **THEN** enthalten sie `## KI-Assistenten` mit der Aufforderung, den Gainer-Connector zu aktualisieren oder neu zu verbinden, und einem Punkt zum geänderten Bereich ohne Tool-Namen, Links oder Issue-Nummern

#### Scenario: Keine MCP-Änderung
- **GIVEN** `git diff --stat <lastTag>..<targetSha> -- src/Gainer.Api/Mcp` ist leer, kein Change hat die Capability `ai-connector` und kein Change ändert einen Typ, den ein MCP-Tool liefert
- **WHEN** der Skill die Notes schreibt
- **THEN** enthalten sie keinen Abschnitt „KI-Assistenten“

#### Scenario: Nur Bugfix im Tool ohne Schemaänderung
- **GIVEN** seit `lastTag` ändert sich nur die Implementierung eines Tools, ohne neue, entfernte oder umbenannte Tools, Parameter oder Antwortfelder, und keine Skill- oder Guidance-Datei
- **WHEN** der Skill die Notes schreibt
- **THEN** enthalten sie keinen Abschnitt „KI-Assistenten“
