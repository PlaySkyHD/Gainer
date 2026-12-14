# Proposal

## Why

Beim Refinement von #887–#890 (2026-12-10) liefen drei lesende Explore-Unteragenten ohne `model`-Angabe, erbten Opus und trugen laut `scripts/agent-usage.py` 50 % des Session-Gewichts (#900). Die Regel aus #135 („`model` bei jedem Agent-Aufruf setzen, Standard `sonnet`“) stand in `.agents/skills/orchestrate-issues/SKILL.md` und ging mit Commit `4e0b10be` (Umstellung auf Skill-Schichten) verloren. Heute nennt kein Skill und keine Referenzdatei unter `.agents` ein Modell für lesende Unteragenten; `git grep -n -i sonnet -- .agents` trifft nur ein Beispiel in `retro/SKILL.md`.

## What Changes

- `.agents/skills/specialist-routing.md`: neuer Abschnitt „Modell für Unteragenten“ nach „Graph-Navigation“. Lesende Recherche- und Navigations-Unteragenten (Claude-Code-Typ `Explore` oder gleichwertig rein lesend) laufen in Claude Code mit `model: "sonnet"`. Review-, Audit- und Umsetzungs-Unteragenten wählen ihr Modell weiter nach ihrem Skill; Codex bleibt bei seiner eigenen Konfiguration.
- `.agents/skills/refinement/SKILL.md` und `.agents/skills/batch-delivery.md`: Verweis auf diesen Abschnitt, ohne die Regel zu wiederholen.
- Spec `agent-workflows`: neue Anforderung „Modell lesender Unteragenten“.

Non-Goals: keine Modellwahl für Review-, Audit- und Umsetzungs-Unteragenten, `delegate_task` oder Codex; keine Änderung an `code-review`, `improve-animations`, `deliver-issues` und `retro`; keine technische Durchsetzung per Hook. MCP-Skills unter `src/Gainer.Api/Mcp/Skills` bleiben unverändert, kein Produktverhalten ändert sich.

Security: keine Auswirkung. Breaking Changes: keine.

## Capabilities

### New Capabilities

- keine

### Modified Capabilities

- `agent-workflows`: neue Anforderung zum Modell lesender Unteragenten.

## Impact

Nur Agent-Skills, Referenzdateien und Spec. Die neuen Links zielen auf `specialist-routing.md` (Referenzdatei, kein SKILL.md); `layers.json` und die Schichtkanten bleiben unverändert. Keine APIs, Datenmodelle, App- oder Backend-Komponenten; Phase: Agent-Workflow, keine Kernjourney.
