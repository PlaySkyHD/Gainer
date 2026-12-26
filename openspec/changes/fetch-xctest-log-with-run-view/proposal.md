# Proposal

## Why

`pr-delivery` Schritt 5 prüft bei einem am Job-Limit abgebrochenen Job „iOS Simulator XCTest“ das Job-Log auf Testfehler, bevor es genau einen Rerun zulässt. Der vorgeschriebene Abruf über `gh api …/logs` scheitert, weil Actions-Logs Farbcodes enthalten und `gh api` Antworten mit Terminal-Steuerzeichen ablehnt (Exit 1, 0 Bytes). Das Log gilt dann als nicht lesbar, und der Agent diagnostiziert einen Testschritt ohne Testfehler, statt neu zu starten (Issue #1224).

## What Changes

- `pr-delivery` Schritt 5: Logabruf mit `gh run view --repo <repo> --job <job-id> --log > <log>` nach Ende des ganzen Laufs statt mit `gh api repos/<repo>/actions/jobs/<job-id>/logs`.

Unverändert bleiben die Prüfung auf Exit 0 und nicht leere Datei, die `grep`-Muster, die Rerun-Grenze und die Merge-Freigabe.

Non-Goals: Laufzeit und Limit des Jobs (#1207), Rerun-Grenze, Merge-Freigabe, `scripts/pr_wait.py`. Keine Security-Auswirkungen, keine Breaking Changes; keine APIs, Datenmodelle oder Backend-Komponenten betroffen. Zuordnung: Agenten-Workflow, nicht Teil der Produkt-Kernjourney.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung „Job-Log für die XCTest-Fehlerprüfung“; bestehende Anforderungen bleiben unverändert.

## Impact

`.agents/skills/pr-delivery/SKILL.md` (Schritt 5); Hauptspec `openspec/specs/agent-workflows/spec.md`.
