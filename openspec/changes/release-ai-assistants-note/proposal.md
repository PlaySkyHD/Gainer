## Why

Ändert ein Release die MCP-Tools (neue, entfernte oder umbenannte Tools, Parameter, Antwortfelder), die ausgelieferten MCP-Skills oder die festen Assistenten-Regeln (`GainerMcpGuidance.Instructions`), sehen KI-Assistenten das erst, wenn Nutzer den Gainer-Connector beim Anbieter aktualisieren oder neu verbinden. Die Release Notes sagen das bisher nicht (#722).

## What Changes

- Neuer nutzersichtbarer Abschnitt `## KI-Assistenten` in den Release Notes, nach „Fehlerbehebungen“ und vor „Intern“. Er erscheint im App-Sheet „Neu in Gainer X.Y.Z“ und in TestFlight „What to Test“.
- `scripts/release_app_notes.py`: `SECTIONS` um „KI-Assistenten“ erweitert; ein Draft nur mit diesem Abschnitt ergibt `has_app_notes` true. Tests in `tests/skills/test_release_app_notes.py`.
- Skill `release`, Schritt 3: Auslöser, Erkennung (Capability `ai-connector`, `git diff --stat <lastTag>..<targetSha> -- src/Gainer.Api/Mcp`) und Formulierung des Abschnitts.
- `deploy/RUNBOOK.md` (Release) nennt die drei nutzersichtbaren Abschnitte.

## Capabilities

### Modified Capabilities

- `operations`: „Release bündelt App-Notes in den Build“ übernimmt drei Abschnitte; neues Szenario „Release nur mit KI-Assistenten“.
- `agent-workflows`: neue Anforderung „Release-Hinweis für KI-Assistenten“.

`ios-app` bleibt unverändert: Die App rendert Abschnitte generisch.

## Impact

Release-Skript, Tests, Skill-Text und RUNBOOK. Kein App-Code, keine Änderung am MCP-Server, keine Migration. Datenschutz nicht betroffen (keine neuen Daten oder Empfänger).
