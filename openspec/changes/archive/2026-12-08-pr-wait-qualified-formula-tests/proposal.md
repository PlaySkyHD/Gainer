# Proposal

## Why

In PR #783 (#782) wurde `CLEAN_REVIEW` in `scripts/pr_wait.py` von exakten Satzenden auf eine Regex umgestellt. Danach machten in drei weiteren Review-Runden neue Einschränkungsvarianten aus `action needed` eine Freigabe (Leerzeile, Auslassungs- und Abkürzungspunkt vor kleiner Formel). `tests/skills/test_pr_wait.py` prüft solche Einschränkungen nur als handgewählte Einzelfälle, daher fällt eine Lockerung des Musters erst im Review auf statt im lokalen Testlauf (#784).

## What Changes

- Neuer Test `test_qualified_clean_formulas_stay_action` in `GitarCommentTests`: jede bekannte Formel kleingeschrieben („no issues found.“, „no open issues found.“, „no open findings; approved.“, „no issues were found.“) mit jedem einschränkenden Vortext (`"A column drops, but "`, `"A column drops, but\n"`, `"A column drops, but\n\n"`, `"A column drops, but...\n\n"`, `"A column drops, but e.g. "`) ersetzt `AND_NO_ISSUES_END` im Fixture `AND_NO_ISSUES` und muss `action needed` liefern, je Kombination als `subTest`.
- Die fünf Einzelfälle „but no issues“, „but, line break, no issues“, „but, blank line, no issues“, „but, ellipsis, no issues“ und „but, e.g. no issues“ entfallen zugunsten des neuen Tests; die übrigen Negativfälle bleiben.

Non-Goals: keine Änderung an `scripts/pr_wait.py` oder `CLEAN_REVIEW`; großgeschriebene Formeln nach Absatz, Auslassungs- oder Abkürzungspunkt bleiben bewusst Freigabe (PR #783, Runde 4) und werden hier nicht getestet. Keine neuen Fixtures. Security: nur Testcode, keine Secrets oder Fitnessdaten.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: Szenario „Schlussformel mit Einschränkung“ der Anforderung „Gitar-Freigabe an einer Muster-Schlussformel erkennen“ nennt die systematisch geprüften Trennformen.

## Impact

- `tests/skills/test_pr_wait.py`
- `openspec/specs/agent-workflows/spec.md` (beim Archivieren)
