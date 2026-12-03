## ADDED Requirements

### Requirement: PR-Wartehelfer meldet fehlende Issue-Verknüpfungsprüfung
`scripts/pr_wait.py` SHALL einen PR als `pending` melden, wenn am Head ein abgeschlossener Lauf von `.github/workflows/issue-linkage.yml` existiert, aber kein Check „Issue linkage“. Die Meldung SHALL den Dispatch-Befehl `gh workflow run issue-linkage.yml --repo <repo> --ref main -f pr_number=<n>` nennen und bei `startup_failure` den Zusatz `(pull_request_target run did not start)` tragen.

#### Scenario: Startfehler ohne Check
- **GIVEN** alle Checks am Head sind grün, der Lauf von `issue-linkage.yml` endete mit `startup_failure` und es gibt keinen Check „Issue linkage“
- **WHEN** ein Agent `python3 scripts/pr_wait.py <pr> --once` ausführt
- **THEN** lautet das Ergebnis `pending` statt `ready`, und die Meldung nennt den Dispatch-Befehl mit dem Zusatz zum Startfehler.

#### Scenario: Check nach Dispatch vorhanden
- **GIVEN** derselbe Head trägt zusätzlich einen erfolgreichen Check „Issue linkage“
- **WHEN** der Agent die Prüfung wiederholt
- **THEN** lautet das Ergebnis `ready`.
