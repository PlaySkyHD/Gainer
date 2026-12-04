# Proposal

## Why

Seit dem ersten Release (`v0.2.0`) ist der Workflow `Release` der Standardweg, Backend und App vom selben Commit auszuliefern. Die README nennt ihn nicht und zeigt nur den manuellen Deploy und den manuellen TestFlight-Upload. Ein manueller `Deploy production`-Lauf zeigt außerdem nicht, ob Production danach vom letzten Release abweicht (Issue #627).

## What Changes

- `README.md`, Abschnitt „CI und Auslieferung“: `release.yml` als Standardweg über den Agent-Skill `release`; manueller Deploy als Rollback- und Notfallweg, manueller TestFlight-Upload als interner Testbuild.
- Neues Skript `scripts/deploy_release_hint.py`: vergleicht die deployte SHA mit dem Commit des letzten veröffentlichten Release und gibt einen Markdown-Hinweis aus, bei Abweichung oder API-Fehler zusätzlich eine Warnung. Exit immer 0.
- `deploy.yml`, Job `resolve-ref`: neuer Schritt schreibt den Hinweis in die Job-Zusammenfassung, nur bei direktem Dispatch von `deploy.yml`, nicht beim Aufruf aus `Release`. Der Schritt blockiert den Deploy nie.
- `deploy/RUNBOOK.md`, Abschnitt „Release“: ein Satz zum Hinweis.

## Capabilities

### New Capabilities

### Modified Capabilities
- `operations`: neue Anforderung zum Release-Abgleich bei manuellem Deploy.

## Impact

`README.md`, `deploy/RUNBOOK.md`, `.github/workflows/deploy.yml`, neues `scripts/deploy_release_hint.py` mit `tests/skills/test_deploy_release_hint.py`, Strukturtest in `tests/skills/test_release_workflow.py`. Keine Änderung an App, Backend, `release.yml` oder `mobile.yml`.
