# Proposal

## Why

`scripts/pr_wait.py` gibt in zwei Fällen einen falschen Hinweis (#983, Duplikat #986). Endet der jüngste gestartete Lauf von `issue-linkage.yml` mit `success` und ist der Check „Issue linkage“ am Head noch nicht sichtbar, empfiehlt der Helfer `gh run rerun` (PR #980). Ein solcher Rerun ist unnötig und startet den Lauf ein zweites Mal. Gitars Freigabe „Approved; no open findings.“ (PR #982, #985) gilt bisher als Handlungsbedarf und blockiert einen sonst grünen PR mit `action needed`.

## What Changes

- Ist kein Lauf von `issue-linkage.yml` unfertig und endete der jüngste gestartete mit `success`, meldet `pr_wait.py` weiter `pending`, aber mit Warte-Hinweis statt `gh run rerun`. Bei `failure`, `cancelled` und anderen Abschlüssen bleibt der Rerun-Hinweis, bei ausschließlich `startup_failure` der Dispatch.
- Die Gitar-Schlussformel „Approved; no open findings.“ gilt wie „No open findings; approved.“ als Freigabe, mit denselben Grenzen (eigener Satz, großer Anfangsbuchstabe, keine Einschränkung davor).

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: „PR-Wartehelfer meldet fehlende Issue-Verknüpfungsprüfung“ (Warten statt Rerun nach `success`) und „Deutsche und vorangestellte Gitar-Schlussformeln erkennen“ (Szenario um „Approved; no open findings.“ ergänzt).

## Impact

- Code: `scripts/pr_wait.py` (`issue_linkage_line`, `CLEAN_REVIEW`), `tests/skills/test_pr_wait.py`, zwei Fixtures unter `tests/skills/fixtures/gitar/`.
- Keine App-, Backend-, API- oder Datenmodelländerung; kein Einfluss auf Nutzerdaten. Kein Breaking Change.
- Non-Goals: `issue_linkage.py`, `issue-linkage.yml`, create-pull-request (verlangt den Rerun bereits nur ohne `success`), weitere Gitar-Formeln.
- Security: keine Auswirkung; die Fixtures enthalten nur Gitar-Kommentare mit Code-Bezügen.
- Phase: Agent-Werkzeug, nicht Teil der privaten Kernjourney.
