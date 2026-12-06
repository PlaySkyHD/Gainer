# Tasks

## 1. 422 bei der Beta-Einreichung

- [x] 1.1 `tests/skills/test_testflight_refresh.py`: `FakeAsc` liefert bei `submit_status=422` einen Fehler-Body mit konfigurierbarem Code; rote Tests für 422 `INVALID_QC_STATE` mit Einreichung (grün mit „already submitted“), ohne Einreichung (Fehler nennt 422 und Code) und 422 mit anderem Code (Fehler ohne GET der Einreichung). Prüfung: roter Lauf vor 1.2 festgehalten.
- [x] 1.2 `scripts/testflight_refresh.py` `submit_for_review`: 422 akzeptieren, Code prüfen, danach gemeinsamer Pfad mit 409; Meldung ohne Einreichung nennt den tatsächlichen Status. Prüfung: `python3 -m unittest tests/skills/test_testflight_refresh.py tests/skills/test_release_workflow.py tests/skills/test_testflight_refresh_workflow.py` grün.
