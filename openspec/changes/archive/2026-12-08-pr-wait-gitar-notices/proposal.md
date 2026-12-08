# Proposal

## Why

Bei PR #769 schrieb `gitar-bot[bot]` ein Top-Level-Review „✅ Approved“ mit „No issues found.“. `scripts/pr_wait.py --once` meldete trotzdem `action needed`, weil der Kommentar zwei neue Hinweisblöcke außerhalb der `<details>`-Abschnitte enthielt: einen Hochvolumen-Hinweis (`> [!NOTE]`) und einen Trial-Hinweis (`---`, `> [!IMPORTANT]`). Der Agent musste den Kommentar von Hand lesen und `--since` weiterschieben (#770).

## What Changes

- `GITAR_BOILERPLATE` in `scripts/pr_wait.py` kennt zusätzlich `> [!NOTE]`, `> [!IMPORTANT]` und `---`.
- Neue Konstante `GITAR_NOTICES` mit zwei ganzzeiligen Mustern für den Hochvolumen- und den Trial-Hinweis (variables Datum, variable Tageszahl, Upgrade-Link nur auf `app.gitar.ai/upgrade`). `gitar_reason` lässt eine lose Zeile zu, wenn sie in `GITAR_BOILERPLATE` steht oder ein Muster sie per `fullmatch` trifft. Jeder Abschnitt muss weiterhin bekannt und harmlos sein.
- Docstrings des Moduls und von `gitar_reason` nennen „usage and trial notices“.
- Neue Fixture `tests/skills/fixtures/gitar/approved_notices_pr769.md` und Tests in `GitarCommentTests`.

Non-Goals: andere Bots, eine allgemeine Erkennung von `> [!…]`-Blöcken (bewusst eng, damit neue Gitar-Inhalte sichtbar bleiben), die Cursor-Logik von `--since`. Keine Breaking Changes. Security: unverändert nur lesende GitHub-Aufrufe; die Fixture enthält nur Gitar-Text und einen UTM-Link, keine Secrets oder Fitnessdaten. Zuordnung: Agent-Tooling, keine Produktjourney; keine APIs, Datenmodelle oder Backend-Komponenten betroffen.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung „Gitar-Nutzungshinweise sind kein Handlungsbedarf“. Die bestehende Anforderung zu vollständig erkannten Gitar-Kommentaren bleibt unverändert; die Ergänzung erweitert nur, was als erkannt gilt.

## Impact

- `scripts/pr_wait.py`
- `tests/skills/test_pr_wait.py`, `tests/skills/fixtures/gitar/approved_notices_pr769.md`
- `openspec/specs/agent-workflows/spec.md` (beim Archivieren)
