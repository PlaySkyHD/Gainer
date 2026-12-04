# Proposal

## Why

TestFlight-Builds sind höchstens 90 Tage testbar. Ohne neues Release laufen die Installationen der externen Tester ab (Issue #635, Teil von #628). Ein zeitgesteuerter Workflow soll rechtzeitig einen neuen Build vom aktuellen `main` hochladen, ihn der externen Gruppe zuweisen und zur Beta-Prüfung einreichen, ohne unnötig oft hochzuladen.

## What Changes

- Neuer Workflow `.github/workflows/testflight-refresh.yml`: wöchentlicher Cron (`23 5 * * 1`) und `workflow_dispatch` mit `dry_run` (Standard `true`). Job `decide` liest App Store Connect nur lesend, Job `upload` ruft `mobile.yml` per `workflow_call` auf, Job `distribute` setzt What to Test, weist der externen Gruppe zu und reicht zur Beta-Prüfung ein.
- Neues Skript `scripts/testflight_refresh.py` mit den Unterbefehlen `decide` und `distribute`; es nutzt den App-Store-Connect-Client aus `scripts/testflight_whats_new.py`.
- `mobile.yml`: `dispatch-guard` und `signed-ipa` laufen zusätzlich bei `github.event_name == 'schedule'`; sonst keine Änderung.
- `deploy/RUNBOOK.md`: neuer Abschnitt „Automatic TestFlight refresh“ nach „Release“.

Non-Goals: kein Upload aus Pull Requests oder anderen Branches, keine neue Marketing-Version, keine Änderung an `release.yml` oder am manuellen Upload, keine Konfiguration von Gruppen oder Variablen in App Store Connect oder GitHub.

Security: Der Workflow nutzt die vorhandenen Secrets im Environment `ios-beta` und gibt weder Schlüssel noch Token aus. Signierte Builds entstehen weiterhin nur aus Commits auf `main` (bestehende Main- und Ancestor-Prüfungen). Der Trockenlauf schreibt nichts nach App Store Connect.

Breaking Changes: keine. Jeder Refresh-Build hebt die Build-Nummer der aktuellen Marketing-Version an; ein späterer manueller Upload derselben Version braucht eine größere Nummer.

Einordnung: Betriebsfunktion für die externe Beta (Phase TestFlight extern, #628); keine Änderung an Backend, API oder Datenmodell.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `operations`: neue Anforderung zur automatischen TestFlight-Erneuerung (Rhythmus, Schwelle, Build-Nummer, Gruppe, Trockenlauf).
- `ios-app`: „Prüfung und Auslieferung“ erlaubt den Upload manuell oder durch die zeitgesteuerte TestFlight-Erneuerung, jeweils nur von `main`.

## Impact

- `.github/workflows/testflight-refresh.yml` (neu), `.github/workflows/mobile.yml` (zwei Job-Bedingungen)
- `scripts/testflight_refresh.py` (neu), Tests `tests/skills/test_testflight_refresh.py` und `tests/skills/test_testflight_refresh_workflow.py`
- `deploy/RUNBOOK.md`
- Externe Voraussetzung für die Wirkung: externe Gruppe in App Store Connect und Variable `TESTFLIGHT_EXTERNAL_GROUP` im Environment `ios-beta`.
