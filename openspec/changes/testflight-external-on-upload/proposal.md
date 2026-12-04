# Proposal

## Why

„TestFlight refresh“ misst das Alter am jüngsten Build der App. Ein Release oder ein manueller Upload setzt dieses Alter auf null, weist den neuen Build aber nicht der externen Gruppe zu (#652). Externe Tester behalten dann den älteren Build, der nach 90 Tagen ablaufen kann, bevor die Erneuerung wieder fällig ist. Bisher verlangt das RUNBOOK dafür einen Handschritt. Der Betreiber hat Variante B gewählt: Release und manueller Upload erreichen selbst die externe Gruppe.

## What Changes

- `scripts/testflight_refresh.py` bekommt das Unterkommando `assign --version X.Y.Z --build-number N`: wartet auf `VALID`, weist den Build der Gruppe aus `TESTFLIGHT_EXTERNAL_GROUP` zu und reicht ihn zur Beta-Prüfung ein. What to Test bleibt unberührt. Der Gruppenteil wird mit `distribute` geteilt; `distribute` verhält sich unverändert.
- `release.yml` bekommt den Job `testflight-external` nach `testflight-notes` (läuft auch, wenn dieser übersprungen wurde oder fehlschlug). `publish` hängt nicht von ihm ab.
- `mobile.yml` bekommt das Input `distribute_external` (Dispatch-Default `true`, Call-Default `false`), das Output `marketing_version` an `signed-ipa` und den Job `testflight-external`, der nur bei manuellem Upload-Dispatch auf `main` läuft.
- RUNBOOK und Release-Skill beschreiben das neue Verhalten; der Handschritt nach Release oder manuellem Upload entfällt.
- Kein Breaking Change. `testflight-refresh.yml` und die Altersmessung in `decide` bleiben unverändert.

Non-Goals: Altersmessung am Gruppen-Build (Variante A), What-to-Test-Text der Erneuerung, eigene Gruppen pro Release, Tester-Verwaltung, App-Code.

Security: Die neuen Jobs nutzen dieselben App-Store-Connect-Secrets wie `testflight-notes` und `distribute`, nur in `env`, im Environment `ios-beta`, mit `contents: read` und Checkout von `main`. Keine neuen Secrets, Variablen oder Abhängigkeiten. Pull Requests, Pushes und Workflow-Aufrufe ohne das Input erreichen den neuen Job in `mobile.yml` nie.

Phase: Betrieb der privaten Kernjourney (TestFlight-Verteilung an Tester).

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `operations`: Neue Anforderung, dass Release und manueller Upload ihren Build der externen TestFlight-Gruppe zuweisen und zur Beta-Prüfung einreichen.

## Impact

- `scripts/testflight_refresh.py`, `.github/workflows/release.yml`, `.github/workflows/mobile.yml`
- Tests: `tests/skills/test_testflight_refresh.py`, `tests/skills/test_testflight_refresh_workflow.py`, `tests/skills/test_release_workflow.py`
- `deploy/RUNBOOK.md`, `.agents/skills/release/SKILL.md`
- Keine API, kein Datenmodell, kein Backend und keine App betroffen.
