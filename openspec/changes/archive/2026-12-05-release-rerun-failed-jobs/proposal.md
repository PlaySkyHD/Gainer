# Proposal

## Why

Im Release `v0.2.0` (Run 47316678772) brach der Job „iOS Simulator build and XCTest“ wegen eines Simulator-Boot-Timeouts des Runners ab, nachdem das Backend bereits ausgerollt war. Skill `release` Schritt 7 und `deploy/RUNBOOK.md` („Release“) nennen für Fehler vor `publish` nur einen erneuten Dispatch, der das Backend ein zweites Mal baut und ausrollt. Der passende Weg, `gh run rerun <run-id> --failed`, stand nirgends und wurde außerhalb der Anleitung gewählt (Issue #626).

## What Changes

- `.agents/skills/release/SKILL.md` Schritt 7 unterscheidet einen vorübergehenden Runner- oder Infrastrukturfehler (Rerun der fehlgeschlagenen Jobs im selben Run, Diagnose wie in `pr-delivery`) von einer auf `main` behobenen Ursache in Workflow, Skripten oder Konfiguration (erneuter Dispatch mit denselben Werten) und von einem Fehler im Code des Release-Commits (Skill mit neuem Ziel-Commit und neuer Zustimmung erneut ausführen, weil `backend` und `ios` die eingegebene SHA bauen).
- `deploy/RUNBOOK.md` Abschnitt „Release“ beschreibt beide Wege widerspruchsfrei zum Skill.
- Neue Anforderung in `operations` und ein Strukturtest in `tests/skills/test_release_workflow.py`, der beide Texte prüft.
- Non-Goals: keine Änderung an `release.yml`, `deploy.yml` oder `mobile.yml`; kein automatischer Rerun.
- Security: keine Auswirkungen; keine Secrets, keine neuen Rechte. Breaking Changes: keine.

## Capabilities

### New Capabilities

### Modified Capabilities
- `operations`: neue Anforderung zum Fortsetzen eines Release-Laufs nach vorübergehendem Runner-Fehler.

## Impact

- Betroffen: Skill `release`, `deploy/RUNBOOK.md`, `tests/skills/test_release_workflow.py`. Keine APIs, Datenmodelle oder Backend-Komponenten. Betriebsthema außerhalb der Kernjourney.
