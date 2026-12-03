## ADDED Requirements

### Requirement: PR-Wartehelfer meldet fehlende Issue-Verknüpfungsprüfung
Läuft am Head `.github/workflows/issue-linkage.yml`, fehlt aber der Check „Issue linkage“, SHALL `scripts/pr_wait.py` den PR als `pending` melden und die Reparatur nennen: bei einem unfertigen Lauf Warten ohne Dispatch, bei einem gestarteten Lauf `gh run rerun <id>` des jüngsten, nur wenn alle Läufe `startup_failure` haben den Dispatch `gh workflow run issue-linkage.yml --ref main -f pr_number=<n>`. Ein unfertiger Dispatch-Lauf des Workflows gilt als unfertiger Lauf.

#### Scenario: Startfehler ohne Check
- **GIVEN** alle Checks am Head sind grün, jeder Lauf von `issue-linkage.yml` endete mit `startup_failure` und es gibt keinen Check „Issue linkage“
- **WHEN** ein Agent `python3 scripts/pr_wait.py <pr> --once` ausführt
- **THEN** lautet das Ergebnis `pending` statt `ready`, und die Meldung nennt den Dispatch-Befehl mit dem Zusatz `(pull_request_target run did not start)`.

#### Scenario: Gestarteter oder laufender PR-Lauf
- **GIVEN** am Head endete ein Lauf von `issue-linkage.yml` mit `failure` oder `cancelled`, oder ein Lauf am Head oder ein Dispatch-Lauf des Workflows ist noch nicht abgeschlossen, und es gibt keinen Check „Issue linkage“
- **WHEN** der Agent die Prüfung ausführt
- **THEN** lautet das Ergebnis `pending`, und die Meldung nennt `gh run rerun <id>` des jüngsten gestarteten Laufs beziehungsweise Warten auf den laufenden, aber keinen Dispatch.

#### Scenario: Check nach Reparatur vorhanden
- **GIVEN** derselbe Head trägt zusätzlich einen erfolgreichen Check „Issue linkage“
- **WHEN** der Agent die Prüfung wiederholt
- **THEN** lautet das Ergebnis `ready`.
