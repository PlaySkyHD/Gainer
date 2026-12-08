# Proposal

## Why

Bei PR #779 schrieb `gitar-bot[bot]` ein Top-Level-Review „✅ Approved“ mit „🟡 Medium risk“ ohne offene Befunde. Der Text endete aber mit „No open findings; approved.“ statt „No issues found.“. `scripts/pr_wait.py --once` meldete deshalb `action needed`, weil `review_reason` eine Freigabe ohne Befundzähler nur an den Satzenden in `CLEAN_REVIEW` erkennt (#780). Gitar formuliert die Freigabe auf dem schnelleren Hochvolumen-Modell anders.

## What Changes

- `CLEAN_REVIEW` in `scripts/pr_wait.py` kennt zusätzlich das exakte Satzende „No open findings; approved.“. Bewusst eng, ohne Regex oder allgemeines Muster: Neue Gitar-Formulierungen bleiben Handlungsbedarf (wie bei #770).
- Neue Fixture `tests/skills/fixtures/gitar/approved_open_findings_pr779.md` und Tests in `GitarCommentTests`: Positivfall pr779 und Negativfall mit Zusatz mitten im Satz.

Non-Goals: allgemeine Muster für Freigabesätze, Änderungen an `GITAR_NOTICES` oder an der Bewertung von Risiko-Badges, `watch-pull-request`-Skilltexte. Keine Breaking Changes. Security: unverändert nur lesende GitHub-Aufrufe; die Fixture enthält nur öffentlichen Gitar-Text und UTM-Links, keine Secrets oder Fitnessdaten. Zuordnung: Agent-Tooling, keine Produktjourney; keine APIs, Datenmodelle oder Backend-Komponenten betroffen.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung „Gitar-Freigabe ‚No open findings; approved.‘ ist kein Handlungsbedarf“. Bestehende Gitar-Anforderungen bleiben unverändert; die Ergänzung erweitert nur, was als erkannte Freigabe gilt.

## Impact

- `scripts/pr_wait.py`
- `tests/skills/test_pr_wait.py`, `tests/skills/fixtures/gitar/approved_open_findings_pr779.md`
- `openspec/specs/agent-workflows/spec.md` (beim Archivieren)
