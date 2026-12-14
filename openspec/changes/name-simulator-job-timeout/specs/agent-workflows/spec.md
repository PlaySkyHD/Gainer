## ADDED Requirements

### Requirement: Job-Timeout nach grünen Simulator-Schritten in pr-delivery
pr-delivery SHALL `The job has exceeded the maximum execution time` im Job „iOS Simulator XCTest“ als Simulator-Infrastrukturfehler behandeln, wenn jeder Schritt bis einschließlich „Run complete native XCTest suite“ erfolgreich war, mit derselben Diff-Bedingung und Rerun-Grenze wie in „Simulator-Infrastrukturfehler in pr-delivery“. Die Schrittergebnisse SHALL aus der Job-API gelesen werden.

#### Scenario: Job-Timeout nach grünen XCTests ohne Infrastruktur-Diff
- **GIVEN** ein PR ändert weder `scripts/Verify-Mobile.ps1` noch `.github/workflows/mobile.yml`
- **WHEN** der Job „iOS Simulator XCTest“ mit `The job has exceeded the maximum execution time` endet und die Job-API für jeden Schritt bis einschließlich „Run complete native XCTest suite“ `success` meldet
- **THEN** führt pr-delivery genau einen `gh run rerun <id> --failed` aus und erstellt keinen Code-Commit für diesen Fehler.

#### Scenario: Testschritt nicht erfolgreich
- **GIVEN** die Job-API meldet für „Run complete native XCTest suite“ `failure` oder `cancelled`
- **WHEN** der Job mit `The job has exceeded the maximum execution time` endet
- **THEN** behandelt pr-delivery die Meldung nicht als Infrastruktur und diagnostiziert den Testschritt.
