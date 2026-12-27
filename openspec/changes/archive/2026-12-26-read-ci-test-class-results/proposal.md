# Proposal

## Why

Ein Issue oder eine Task nennt manchmal einzelne Backend-Tests als CI-Beleg (#1278, #1280). Das Job-Log zeigt nur Summen je Projekt, und ein grüner Job kann übersprungene Tests enthalten. Die TRX-Dateien im Artefakt `test-reports` nennen Ergebnis und Klasse in verschiedenen Elementen; in #1280 schrieb der Agent dafür einen eigenen, ungeprüften Parser (Issue #1283).

## What Changes

- Neues Lese-Skript `scripts/ci_test_results.py <pr> <Klasse>`: zeigt jedes Ergebnis einer Backend-Testklasse im CI-Lauf des PR-Heads und endet nur mit Exit 0, wenn alle bestanden sind.
- `pr-delivery` Schritt 4 verlangt dieses Skript, wenn Issue oder Task bestimmte Backend-Tests als CI-Beleg nennen.

Non-Goals: `ci.yml` und Aufbewahrungsdauer, Flutter- und XCTest-Ergebnisse, Läufe auf main, Auswahl einzelner Methoden. Security: TRX-Inhalte sind Daten; ausgegeben werden nur Klasse, Testname und Ausgang als JSON-Zeichenketten, alle Abrufe sind GET auf das eigene Repository. Keine Breaking Changes; keine APIs, Datenmodelle oder Backend-Komponenten betroffen. Zuordnung: Agenten-Workflow, nicht Teil der Produkt-Kernjourney.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung „CI-Beleg für einzelne Backend-Testklassen“.

## Impact

`scripts/ci_test_results.py`, `tests/skills/test_ci_test_results.py`, `.agents/skills/pr-delivery/SKILL.md`; generiert `.agents/skills/layers.json` und `docs/skill-graph.html`; Hauptspec `openspec/specs/agent-workflows/spec.md`.
