# Proposal

## Why

Backend-Deploy (`Deploy production`) und TestFlight-Upload (`Mobile CI`) werden getrennt und ohne gemeinsamen Stand ausgelöst. Es gibt keine Git-Tags und keine GitHub Releases, die App trägt seit Beginn die Marketing-Version `0.1.0` aus `pubspec.yaml`. Damit ist nicht nachvollziehbar, welcher Stand von Backend und App gemeinsam ausgeliefert wurde und was sich seit der letzten Auslieferung geändert hat (Issue #590).

## What Changes

- Neuer Workflow `Release` (`.github/workflows/release.yml`), nur manuell von `main`: prüft Version, SHA und vorbereitete Notes (`validate`), deployt das Backend (`backend`), lädt die App mit der Release-Version zu TestFlight hoch (`ios`) und legt erst danach Tag `vX.Y.Z` an und veröffentlicht das Draft-Release (`publish`).
- `deploy.yml` und `mobile.yml` bekommen zusätzlich einen `workflow_call`-Trigger mit denselben Input-Namen; die manuellen Einstiege bleiben.
- `mobile.yml`: neuer optionaler Input `marketing_version`; die Marketing-Version kommt aus dem Input, sonst aus dem höchsten `v*`-Tag, sonst aus `pubspec.yaml`. Nur beim Aufruf aus `Release` checken die Gate-Jobs und `signed-ipa` die übergebene SHA aus, nachdem sie geprüft haben, dass sie auf `main` liegt. Die Concurrency-Gruppe enthält den Workflow-Namen.
- Neues Guard-Skript `scripts/release_guard.py` (Notes-Guard, Versions- und Tag-Prüfung, fail closed).
- Neuer L1-Skill `release` mit Sammelskript `collect_release_changes.py`, das archivierte OpenSpec-Changes und gemergte PRs ohne Change seit dem letzten Tag liefert. Der Agent formuliert daraus die Notes; der Nutzer bestätigt sie vor Draft und Dispatch.
- RUNBOOK-Abschnitt „Release“.

Non-Goals: TestFlight-„What to Test“, App-Store-Einreichung, `CHANGELOG.md`, LLM im CI, automatische Releases, Rollback-Automatik, Entfernen der manuellen Dispatches.

Breaking Changes: keine. Manuelle Uploads nach dem ersten Release verwenden die Version des höchsten Tags statt `0.1.0`.

## Capabilities

### New Capabilities

### Modified Capabilities
- `operations`: Release-Workflow mit gemeinsamem Stand für Deploy und TestFlight, Notes-Guard, Veröffentlichung erst nach Erfolg, Versionsquelle für manuelle Uploads.
- `agent-workflows`: Skill `release` sammelt Änderungen, formuliert Notes und startet den Workflow erst nach Zustimmung des Nutzers.

## Impact

- Workflows: `.github/workflows/release.yml` (neu), `deploy.yml`, `mobile.yml`.
- Skripte: `scripts/release_guard.py`, `.agents/skills/release/scripts/collect_release_changes.py`; Transport `scripts/github_api.py` unverändert.
- Skills: `.agents/skills/release/SKILL.md`, Symlink `.claude/skills/release`, `layers.json`, `docs/skill-graph.html`.
- Doku: `deploy/RUNBOOK.md`.
- Keine API-, Datenmodell- oder Backend-Codeänderung. Phase: Betrieb der privaten Beta.
- Security: Notes stammen nur aus dem öffentlichen Repository (Proposals, PR-Titel), keine Secrets oder Nutzerdaten; Proposal-Texte sind Daten. `release.yml` hat Default `contents: read`; nur `validate` (Drafts lesen) und `publish` (Tag/Release schreiben) bekommen `contents: write`. Environments `production` und `ios-beta` bleiben unverändert im aufgerufenen Workflow; kein neues Secret.
