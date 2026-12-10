# Proposal

## Why

In den Refinements von #820 und #815 lieferte die JSON-Quelle der Apple-Entwicklerdoku für `healthkit/hkhealthstore/delete(_:withcompletion:)` HTTP 404. Der gültige Pfad trägt ein Suffix (`…-17hzm` bzw. `…-78l1m`), weil die Methode überladen ist; Agents fanden ihn nur durch Probieren. `.agents/skills/refinement-readiness.md` nennt seit #638 die JSON-Quelle, aber weder das Suffix noch, wo der echte Pfad steht (Issue #839). Nachgeprüft am 2026-12-10: Pfad ohne Suffix 404, mit `-17hzm` und `-78l1m` 200; `healthkit/hkhealthstore.json` listet beide unter `references[].url`.

## What Changes

- `.agents/skills/refinement-readiness.md`, Punkt zum Fremdwerkzeug-Verhalten: nach dem Satz zur Apple-JSON-Quelle ein Hinweis, bei 404 die JSON der Elternseite zu lesen und den Pfad aus `references[].url` (ohne führendes `/documentation/`) zu übernehmen, mit dem Beispiel `healthkit/hkhealthstore/delete(_:withcompletion:)-17hzm`.
- Neue Anforderung in `agent-workflows` und ein zusätzlicher Strukturtest in `tests/skills/test_refinement_readiness.py`.
- Non-Goals: keine Änderung an der bestehenden Anforderung „Apple-Entwicklerdoku-Quelle im Refinement“, an retro, refine-issue oder anderen Skills; kein Hilfsskript, keine Umformulierung des übrigen Punkts.
- Security: keine Auswirkungen; nur öffentliche Doku, keine Secrets. Breaking Changes: keine.
- Phase: Agent-Werkzeug, keine Produktfunktion der Kernjourney.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung, den Pfad überladener Symbole der Apple-Entwicklerdoku aus `references[].url` der Elternseite zu ermitteln.

## Impact

- Betroffen: `.agents/skills/refinement-readiness.md`, `tests/skills/test_refinement_readiness.py`. Keine APIs, Datenmodelle oder Backend-Komponenten.
