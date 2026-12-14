# Proposal

## Why

App und Server prüfen Namen von Intervall-Vorlagen mit derselben Fixture („Pflicht nach Trim“, „höchstens 100 Zeichen nach Trim“). Dart `String.trim` entfernt U+FEFF, .NET `string.Trim()` nicht. Ein Name nur aus BOM galt so in der App als leer und auf dem Server als gültig (#837, PR #924, wichtiger Review-Befund). Die Backend-Instruction regelt gemeinsame Fixtures bisher nur für Schwellen und Rundung von Kennzahlen; für Texteingaben fehlt der Hinweis (#926).

## What Changes

- `.agents/instructions/backend.instructions.md`: neuer Punkt direkt nach der Fixture-Regel für Kennzahlen (Abschnitt „MCP-Connector“). Prüfen App und Server dieselbe Texteingabe (Pflicht oder Länge nach Trim), trimmen beide dieselben Zeichen; der Server trimmt wie `CardioTemplateRules.Trim`. Die Fixture enthält einen Namen nur aus U+FEFF, U+00A0 und U+2028 und einen Längenfall genau an der Grenze nach diesem Trim.
- Spec `agent-workflows`: neue Anforderung „Gemeinsame Fixtures prüfen Trim von Texteingaben“. Die bestehende Anforderung „Gemeinsame Fixtures decken Schwellen und Rundung ab“ bleibt unverändert; eine Erweiterung per MODIFIED würde die Längengrenze für Anforderungstexte überschreiten.

Non-Goals: kein Produktcode, keine Fixture-Änderung. Der mögliche gleiche Unterschied bei gespeicherten Lebensmitteln (`saved_food.dart`, `ReusableMeals.cs`) gehört in ein eigenes Bug-Issue mit Nachstellung. Keine automatische Prüfung auf `string.Trim()` (viele legitime Treffer).

Security: keine Auswirkung. Breaking Changes: keine.

## Capabilities

### New Capabilities

- keine

### Modified Capabilities

- `agent-workflows`: neue Anforderung zu gleichem Trim von App und Server bei gemeinsam geprüften Texteingaben.

## Impact

Nur Agent-Instruction und Spec. Keine APIs, Datenmodelle oder Backend-Komponenten betroffen; Phase: Agent-Workflow, keine Kernjourney.
