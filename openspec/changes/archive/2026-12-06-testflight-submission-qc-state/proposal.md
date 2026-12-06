# Proposal

## Why

Der Release-Lauf für v0.4.0 (Run 47588392234) endete rot, obwohl der Build schon auf die Beta App Review wartete. App Store Connect beantwortet eine zweite Einreichung nicht nur mit 409, sondern auch mit HTTP 422 `ENTITY_UNPROCESSABLE.INVALID_QC_STATE`. `submit_for_review` in `scripts/testflight_refresh.py` prüft eine bestehende Einreichung nur bei 409 und bricht bei 422 sofort ab (Issue #705).

## What Changes

- `submit_for_review` akzeptiert zusätzlich 422, aber nur, wenn ein Fehler-Code auf `INVALID_QC_STATE` endet. Dann prüft es wie bei 409 per `GET /v1/builds/{id}/betaAppReviewSubmission`, ob eine Einreichung besteht: ja → „already submitted“, nein → Fehler mit tatsächlichem Status und Code.
- 422 mit anderem Code und alle übrigen 4xx bleiben Fehler wie bisher.
- Betroffen sind beide Aufrufer von `assign_external_group`: Release (`testflight-external`) und TestFlight-Erneuerung.

Non-Goals: Rechte des App-Store-Connect-API-Keys, Vorab-Prüfung vor dem POST, andere Workflow-Schritte.

Security: keine neuen Daten, Empfänger oder Endpunkte; Fehlermeldungen enthalten weiter nur Status und App-Store-Connect-Codes. Kein Breaking Change.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `operations`: neue Anforderung zur Auswertung von 422 `INVALID_QC_STATE` bei der Beta-Einreichung.

## Impact

`scripts/testflight_refresh.py`, `tests/skills/test_testflight_refresh.py`. Keine Backend-APIs oder Datenmodelle; Betriebsthema außerhalb der Kernjourney.
