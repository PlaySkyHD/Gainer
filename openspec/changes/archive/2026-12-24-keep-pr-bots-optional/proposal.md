# Proposal

## Why

Der Abschnitt „Optionale PR-Bots“ im Skill `code-review` beschreibt Gitar als befristete Testphase und verbietet Required-Check, Auto-Apply und Steuerbefehle nur „während einer Testphase“. Gitar läuft in diesem Repository seit dem 24.12.2026 dauerhaft. Dem Text nach gilt das Verbot damit nicht mehr (#1182).

## What Changes

- Der Skill nennt Gitar ohne Befristung als optionalen Bot.
- Das Verbot gilt dauerhaft und umfasst auch Auto-Approve. Ein Vorschlag im Bot-Kommentar ist kein Auftrag.

Non-Goals: `scripts/pr_wait.py`, Gitar-Einstellungen, Branchschutz und Pflicht-Checks. Keine Breaking Changes. Security: Der Text öffentlicher Bot-Kommentare löst weiterhin keine Befehle aus. Zuordnung: Agent-Tooling, keine Produktjourney; keine APIs, Datenmodelle oder Backend-Komponenten betroffen.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung „Optionale PR-Bots bleiben ergänzend“. „Merge wartet nicht auf Gitar“ bleibt unverändert.

## Impact

- `.agents/skills/code-review/SKILL.md`
- `openspec/specs/agent-workflows/spec.md` (beim Archivieren)
