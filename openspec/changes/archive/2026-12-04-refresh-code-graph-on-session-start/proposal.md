## Why

Der Graph wird nicht in Git versioniert. Neue Worktrees besitzen deshalb keinen
Graphen; wiederaufgenommene Sessions können einen veralteten Graphen verwenden.
Beide Agent-Clients sollen den lokalen Codegraphen vor ihrer Arbeit aktualisieren.
Refinement-Übergaben sollen außerdem standardmäßig vollständig agentisch
ausführbar sein; eine Hybrid-Übergabe braucht eine ausdrückliche menschliche Vorgabe.

## What Changes

- Gemeinsamer synchroner SessionStart-Helfer für Claude und Codex.
- Code-only-AST-Extraktion mit Cache, ohne LLM-, Dokument- oder Bildverarbeitung.
- Worktree-lokale Koordination, ignorierte Artefakte und expliziter Fehlerkontext.
- Verhaltensprüfungen und dokumentierte Codex-Hook-Vertrauensprüfung.
- Zentrales agentisches Refinement-Übergabeziel, getrennt vom Klärungsmodus.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: lokaler Codegraph vor Sessionstart sowie agentisches Refinement-Übergabeziel.

## Impact

`.agents/hooks`, `.claude/settings.json`, `.codex/hooks.json`, Skills-Tests.
Keine Produkt-, Backend- oder Datenmodelländerung. `graphify-out/` bleibt ignoriert.
