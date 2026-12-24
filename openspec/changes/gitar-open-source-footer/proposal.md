# Proposal

## Why

Seit dem Open-Source-Plan endet Gitars Kommentar mit „Powered by Gitar — free for open source“. `scripts/pr_wait.py` kennt diese Fußzeile nicht und meldete PR #1183 trotz „✅ Approved“ ohne offene Befunde als `action needed` (#1184). Jeder PR mit Gitar-Review braucht dadurch einen zusätzlichen Lauf mit `--since`.

## What Changes

- `scripts/pr_wait.py` wertet genau diese Fußzeile als harmlos.

Non-Goals: andere Hinweise und Schlussformeln, Muster für Fußzeilen. Keine Breaking Changes. Security: Die Vertrauensgrenze bleibt, nur Top-Level-Kommentare von `gitar-bot[bot]` mit exaktem Wortlaut. Zuordnung: Agent-Tooling, keine Produktjourney; keine APIs, Datenmodelle oder Backend-Komponenten betroffen.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung „Gitar-Fußzeile des Open-Source-Plans ist kein Handlungsbedarf“.

## Impact

- `scripts/pr_wait.py`
- `tests/skills/test_pr_wait.py`, `tests/skills/fixtures/gitar/approved_open_source_pr1183.md`
- `openspec/specs/agent-workflows/spec.md` (beim Archivieren)
