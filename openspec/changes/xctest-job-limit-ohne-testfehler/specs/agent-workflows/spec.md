## MODIFIED Requirements

### Requirement: Job-Timeout nach grünen Simulator-Schritten in pr-delivery
pr-delivery SHALL `The job has exceeded the maximum execution time` im Job „iOS Simulator XCTest“ als Simulator-Infrastrukturfehler behandeln, wenn jeder Schritt vor „Run complete native XCTest suite“ erfolgreich war und dieser Schritt `success` ist oder `cancelled` ohne Testfehler im Job-Log, mit derselben Diff-Bedingung und Rerun-Grenze wie in „Simulator-Infrastrukturfehler in pr-delivery“. Die Schrittergebnisse SHALL aus der Job-API gelesen werden.

#### Scenario: Job-Timeout nach grünen XCTests ohne Infrastruktur-Diff
- **GIVEN** ein PR ändert weder `scripts/Verify-Mobile.ps1` noch `.github/workflows/mobile.yml`
- **WHEN** der Job „iOS Simulator XCTest“ mit `The job has exceeded the maximum execution time` endet und die Job-API für jeden Schritt bis einschließlich „Run complete native XCTest suite“ `success` meldet
- **THEN** führt pr-delivery genau einen `gh run rerun <id> --failed` aus und erstellt keinen Code-Commit für diesen Fehler.

#### Scenario: Testschritt nicht erfolgreich
- **GIVEN** die Job-API meldet für „Run complete native XCTest suite“ `failure`, oder `cancelled` und das Job-Log enthält `Test Case '…' failed` oder `with N failure` beziehungsweise `with N failures` mit N > 0
- **WHEN** der Job mit `The job has exceeded the maximum execution time` endet
- **THEN** behandelt pr-delivery die Meldung nicht als Infrastruktur und diagnostiziert den Testschritt.

#### Scenario: Testschritt durch Job-Limit abgebrochen, ohne Testfehler
- **GIVEN** ein PR ändert weder `scripts/Verify-Mobile.ps1` noch `.github/workflows/mobile.yml`, und die Job-API meldet jeden Schritt vor „Run complete native XCTest suite“ als `success` und diesen Schritt als `cancelled`
- **WHEN** der Job mit `The job has exceeded the maximum execution time` endet und der Prüfbefehl auf Testfehler im Job-Log `0` liefert
- **THEN** führt pr-delivery genau einen `gh run rerun <id> --failed` aus und erstellt keinen Code-Commit für diesen Fehler.

## ADDED Requirements

### Requirement: Merge-Freigabe nach wiederholtem XCTest-Job-Limit
Scheitert „iOS Simulator XCTest“ auch im Rerun aus „Job-Timeout nach grünen Simulator-Schritten in pr-delivery“ nur am Job-Limit ohne Testfehler und ändert der Diff weder `NATIVE` in `scripts/ci_changes.py` noch `scripts/Verify-Mobile.ps1` oder `.github/workflows/mobile.yml`, SHALL pr-delivery nur mit Beleg eines Versuchs am aktuellen Head mit `Test Suite 'All tests' passed` und 0 Fehlern um Merge-Freigabe bitten: in hybrid den Nutzer, in agentic als Blocker. Sonst SHALL ein Blocker bleiben.

#### Scenario: Hybrid mit vollständig grüner Suite am Head
- **GIVEN** Modus hybrid, der Diff ändert keinen der genannten Pfade, und ein Versuch am aktuellen Head zeigt `Test Suite 'All tests' passed` und `with 0 failures`
- **WHEN** auch der Rerun nur am Job-Limit ohne Testfehler scheitert
- **THEN** bittet pr-delivery den Nutzer mit Run-URL und Beleg um Merge-Freigabe für diesen Head und merged erst nach dessen Freigabe.

#### Scenario: Agentic mit vollständig grüner Suite am Head
- **GIVEN** Modus agentic und dieselben Belege wie im Hybrid-Fall
- **WHEN** auch der Rerun nur am Job-Limit ohne Testfehler scheitert
- **THEN** merged pr-delivery nicht, sondern meldet einen Blocker mit der Frage nach Merge-Freigabe, Run-URL und Beleg.

#### Scenario: Keine vollständige Suite am Head
- **GIVEN** kein Versuch am aktuellen Head zeigt `Test Suite 'All tests' passed`
- **WHEN** auch der Rerun nur am Job-Limit ohne Testfehler scheitert
- **THEN** meldet pr-delivery einen Blocker mit Run-URL und Meldung, ohne um Merge-Freigabe zu bitten.
