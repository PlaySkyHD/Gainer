# Tasks

## 1. Skript

- [x] 1.1 `scripts/testflight_refresh.py decide`: Alter, Fälligkeit, Ziel-Version, nächste Build-Nummer und Gruppe nur lesend ermitteln und ausgeben (Tests: Alter 59/60/61, kein Build, Build-Nummern `[]`, `["3.1","812.1"]`, `["9999"]`, Gruppe fehlt/intern, Trockenlauf ohne schreibende Calls)
- [x] 1.2 `scripts/testflight_refresh.py distribute`: auf `VALID` warten, What to Test setzen, Gruppe zuweisen, einreichen, 409 mit bestehender Einreichung als Erfolg (Tests: Zuweisung und Einreichung, Gruppe leer, Gruppe intern, 409 mit und ohne bestehende Einreichung)

## 2. Workflows

- [x] 2.1 `.github/workflows/testflight-refresh.yml` mit Cron, `dry_run`, Jobs `decide`, `upload` (`uses: ./.github/workflows/mobile.yml`, `secrets: inherit`) und `distribute` (Strukturtest `tests/skills/test_testflight_refresh_workflow.py`)
- [x] 2.2 `mobile.yml`: `dispatch-guard` und `signed-ipa` zusätzlich bei `schedule` (Strukturtest; `tests/skills/test_workflow_checkout_refs.py` und `tests/skills/test_release_workflow.py` bleiben grün; actionlint)

## 3. Dokumentation

- [x] 3.1 `deploy/RUNBOOK.md`: Abschnitt „Automatic TestFlight refresh“ nach „Release“ mit Rhythmus, Schwelle, Variable, Trockenlauf, Abschaltung, Inaktivitätswarnung und Build-Nummern-Hinweis (Strukturtest prüft den Abschnitt)
