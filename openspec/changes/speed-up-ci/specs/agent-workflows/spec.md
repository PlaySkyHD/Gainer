## MODIFIED Requirements

### Requirement: Simulator-Infrastrukturfehler in pr-delivery
pr-delivery SHALL die Simulator-Meldungen `Insufficient … boot phase budget` (Schritt „Wait for the iOS Simulator boot“) und `Exact simulator is not Booted` (Schritt „Verify the iOS Simulator is ready“) als Infrastruktur behandeln und ohne Codeänderung erneut ausführen, außer der Diff ändert `scripts/Verify-Mobile.ps1` oder `.github/workflows/mobile.yml`. Die Merge-Kriterien SHALL höchstens einen Rerun je Fehler festlegen; pr-delivery SHALL darauf verweisen.

#### Scenario: Simulator nicht gebootet ohne Infrastruktur-Diff
- **GIVEN** ein PR ändert weder `scripts/Verify-Mobile.ps1` noch `.github/workflows/mobile.yml`
- **WHEN** der Schritt „Verify the iOS Simulator is ready“ mit `Exact simulator is not Booted` scheitert
- **THEN** führt pr-delivery genau einen `gh run rerun <id> --failed` aus und erstellt keinen Code-Commit für diesen Fehler.

#### Scenario: Derselbe Schritt scheitert auch im Rerun
- **GIVEN** ein Simulator-Infrastrukturfehler wurde bereits einmal per Rerun wiederholt
- **WHEN** derselbe Schritt im Rerun erneut scheitert
- **THEN** startet pr-delivery keinen weiteren Lauf, sondern meldet die Ursache mit Run-URL und Meldung.
