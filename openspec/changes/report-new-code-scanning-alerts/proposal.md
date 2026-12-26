# Proposal

## Why

Solange eine CodeQL-Analyse fehlt, lautet der Titel des gescheiterten Checks nur „1 configuration not found“. `scripts/pr_wait.py` gibt nur den Titel aus. Der Agent hält den roten Check für einen Zwischenstand und übersieht den neuen Alert (PR #1244, Issue #1253). Außerdem sagt keine Regel, dass schon das Umbenennen eines Schritts einen geschlossenen Alert neu auslöst.

## What Changes

- Bei einem gescheiterten Check der App `github-advanced-security` hängt `scripts/pr_wait.py` die neuen Alerts je Schweregrad aus `output.summary` an die Meldung `failed check` an. Das Verdikt bleibt gleich.
- `.agents/instructions/repository.instructions.md` nennt Umbenennen und Verschieben eines betroffenen Schritts als Auslöser für `actions/cache-poisoning`.

Non-Goals: CodeQL-Konfiguration, das Schließen von Alerts, Sonar-Zeilen (#1233) und Gitar-Kommentare. Security: `output.summary` bleibt Daten; ausgegeben werden nur Anzahl und Schweregrad. Keine Breaking Changes; keine APIs, Datenmodelle oder Backend-Komponenten betroffen. Zuordnung: Agenten-Workflow, nicht Teil der Produkt-Kernjourney.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung „Neue Code-Scanning-Alerts im PR-Bericht“.

## Impact

`scripts/pr_wait.py`, `tests/skills/test_pr_wait.py`, `.agents/instructions/repository.instructions.md`; Hauptspec `openspec/specs/agent-workflows/spec.md`.
