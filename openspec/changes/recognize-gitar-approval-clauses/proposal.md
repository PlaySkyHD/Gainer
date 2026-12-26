# Proposal

## Why

Gitar beendet Freigaben mit Schlussformeln wie „Keine offenen Findings; freigegeben.“ (PR #1235) oder „Die Änderung wurde genehmigt; es wurden keine offenen Probleme gefunden.“ (PR #1239). `scripts/pr_wait.py` kennt diese Formeln nicht, meldet `action needed` und beendet das Warten, während die CI noch läuft (Issue #1240).

## What Changes

- `CLEAN_REVIEW` in `scripts/pr_wait.py` nutzt vor und nach dem deutschen Kern denselben Baustein `GERMAN_APPROVAL`: „genehmigt“ oder „freigegeben“, allein oder mit „die Änderung/der PR/der Change/der Review ist/wurde“.
- Englisch kommen „No open findings.“ und „Approved with no open findings.“ dazu.
- Verneinung, Einschränkung, weiterer Text und ein fremder Teilsatz vor dem Semikolon bleiben Handlung.

Non-Goals: `review_reason`, Hinweise ohne Review (#1247), Tags in Inline-Code (#1243), andere Bots. Eine künftig neue Formel bleibt `action needed`. Keine Security-Auswirkungen, keine Breaking Changes; keine APIs, Datenmodelle oder Backend-Komponenten betroffen. Zuordnung: Agenten-Workflow, nicht Teil der Produkt-Kernjourney.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: Anforderung „Deutsche und vorangestellte Gitar-Schlussformeln erkennen“ erhält zwei Szenarien; ihr Text bleibt unverändert.

## Impact

`scripts/pr_wait.py`, `tests/skills/test_pr_wait.py`, zwei Fixtures unter `tests/skills/fixtures/gitar/`; Hauptspec `openspec/specs/agent-workflows/spec.md`.
