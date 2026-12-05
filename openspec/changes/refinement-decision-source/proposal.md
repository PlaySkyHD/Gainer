# Proposal

## Why

Beim Refinement von #654 wurden reine Gerätespeicherung und der Ausschluss von Backend-Sync/MCP als fester Scope eingetragen und das Issue auf Todo gesetzt, obwohl der Nutzer dazu nicht gefragt worden war; eine unbeantwortete UI-Empfehlung galt als entschieden. Der Nutzer korrigierte die Planung, die Bereitschaft musste zurückgenommen werden. `.agents/skills/refinement/SKILL.md` verlangt in den Schritten 3 bis 6 die Klärung materieller Fragen, und `.agents/skills/refinement-readiness.md` verbietet stillschweigende Agent-Annahmen. Der Abschlusscheck in Schritt 6 prüft aber nicht, woher jede materielle Entscheidung stammt (Issue #656).

## What Changes

- `.agents/skills/refinement/SKILL.md`, Schritt 6: Der bestehende Readiness-Check erhält einen Entscheidungsabgleich. Materielle Entscheidungen zu Scope, Speicherung/Sync, Agent-Zugriff und Nutzerbedienung werden mit ihrer Quelle geprüft (ausdrückliche Nutzerentscheidung oder belegter bestehender Produktvertrag), technische Ausgestaltung wird getrennt ausgewiesen. Agent-Vorschlag, vorhandenes Ist-Verhalten oder unbeantwortete Empfehlung ersetzen keine Nutzerentscheidung über eine neue Produktgrenze; ohne Quelle bleibt die Frage offen, kein ready und kein Todo.
- Neue Anforderung in `agent-workflows` und Strukturtest in `tests/skills/test_refinement_readiness.py`.
- Entscheidung: kein design.md; ein Regelsatz an einer Stelle. Verworfen: eine Kopie im Readiness-Vertrag (Dopplung; der Vertrag bleibt die zentrale fachliche Regel), eine allgemeine Lessons-Datei und eine automatische semantische Prüfung (Scheinsicherheit).
- Non-Goals: keine Änderung an `refine-issue`, am Readiness-Vertrag, an Skill-Schichten oder -Kanten.
- Security: keine Auswirkungen. Breaking Changes: keine. Keine APIs, Datenmodelle oder Backend-Komponenten betroffen; Agent-Umgebung, keine Produktjourney.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung zum Entscheidungsabgleich im Refinement-Abschluss.

## Impact

- Betroffen: `.agents/skills/refinement/SKILL.md`, `tests/skills/test_refinement_readiness.py`. `.agents/skills/layers.json` bleibt unverändert (keine neue Kante).
