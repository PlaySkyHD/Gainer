# Tasks

## 1. Skript

- [x] 1.1 Gruppenteil von `distribute` in eine gemeinsame Funktion ziehen; bestehende `DistributeTests` bleiben grün (`python3 -m unittest tests.skills.test_testflight_refresh`)
- [x] 1.2 Unterkommando `assign --version --build-number` ergänzen (Argumentprüfung mit CFBundleVersion wie `mobile.yml`, z. B. `57.1`, Warten auf `VALID`, Gruppenteil, Summary `## TestFlight: external group`); Tests mit Fake-Transport: Zuweisung und Einreichung ohne Lokalisierungs-Schreibzugriff, 409 mit bestehender Einreichung, leere Variable mit Notice ohne POST, interne Gruppe Exit 1, ungültige Argumente Exit 1, Build-Nummer `57.1` aus einem Release erfolgreich

## 2. Workflows

- [x] 2.1 `release.yml`: Job `testflight-external` (needs `[validate, ios, testflight-notes]`, `always() && needs.ios.result == 'success'`, `ios-beta`, `contents: read`, Checkout `main`, Secrets nur in `env`); `publish` unverändert; Workflow-Test in `tests/skills/test_release_workflow.py`
- [x] 2.2 `mobile.yml`: Input `distribute_external` (Dispatch `true`, Call `false`), Output `marketing_version` an `signed-ipa`, Job `testflight-external` mit Bedingung aus dem Design; Workflow-Tests prüfen Bedingung, Defaults und dass Push, Pull Request und `workflow_call` ohne Input den Job nie erreichen
- [x] 2.3 `testflight-refresh.yml` unverändert (Diff leer gegen Basis); actionlint über Docker für `release.yml` und `mobile.yml` grün

## 3. Dokumentation

- [x] 3.1 RUNBOOK: Abschnitte „Release“, „Automatic TestFlight refresh“, manueller Upload und externes TestFlight angepasst; `RunbookTests` prüfen `testflight-external` im Abschnitt „Release“ und dass `add it there by hand` fehlt
- [x] 3.2 Release-Skill um einen Satz zur externen Gruppe ergänzen; `python3 scripts/check_skill_layers.py` grün

## 4. Abschluss

- [x] 4.1 `python3 -m unittest discover -s tests/skills -p 'test_*.py'` und `openspec validate testflight-external-on-upload --strict` grün

## Workflow follow-up

- Change vor dem Merge archivieren und `openspec validate --specs --strict` ausführen.
