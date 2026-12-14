## ADDED Requirements

### Requirement: Weitere Simulator-Infrastrukturmuster in pr-delivery
pr-delivery SHALL zusätzlich `The action 'Boot iOS 17+ Simulator' has timed out` im Schritt „Boot iOS 17+ Simulator“ und `Could not obtain simulator inventory` im Schritt „Verify the iOS Simulator is ready“ als Simulator-Infrastrukturfehler behandeln, mit derselben Diff-Bedingung und Rerun-Grenze wie in „Simulator-Infrastrukturfehler in pr-delivery“. Die Muster SHALL keine Minutenzahl enthalten.

#### Scenario: Aktions-Timeout beim Simulator-Boot ohne Infrastruktur-Diff
- **GIVEN** ein PR ändert weder `scripts/Verify-Mobile.ps1` noch `.github/workflows/mobile.yml`
- **WHEN** der Schritt „Boot iOS 17+ Simulator“ mit `The action 'Boot iOS 17+ Simulator' has timed out` scheitert
- **THEN** führt pr-delivery genau einen `gh run rerun <id> --failed` aus und erstellt keinen Code-Commit für diesen Fehler.

#### Scenario: Simulator-Inventar nicht lesbar ohne Infrastruktur-Diff
- **GIVEN** ein PR ändert weder `scripts/Verify-Mobile.ps1` noch `.github/workflows/mobile.yml`
- **WHEN** der Schritt „Verify the iOS Simulator is ready“ mit `Could not obtain simulator inventory` scheitert
- **THEN** führt pr-delivery genau einen `gh run rerun <id> --failed` aus und erstellt keinen Code-Commit für diesen Fehler.

### Requirement: Puffer der Schrittgrenze beim Simulator-Boot
Die Schrittgrenze `timeout-minutes` des Schritts „Boot iOS 17+ Simulator“ in `.github/workflows/mobile.yml` SHALL mindestens 60 s über dem internen Boot-Budget von `scripts/Verify-Mobile.ps1` liegen, damit echter Budgetmangel mit `Insufficient … boot phase budget` endet und nicht mit dem Abbruch der Aktion. Der Job „iOS Simulator XCTest“ SHALL für Pull Requests weiter höchstens 12 Minuten haben.

#### Scenario: Boot-Phase fertig, Prozessende verzögert
- **GIVEN** das interne Boot-Budget beträgt 270 s und die Schrittgrenze 6 Minuten
- **WHEN** die Phase `SimulatorBoot` nach 250 s endet und das Prozessende auf dem ausgelasteten Runner 50 s später eintrifft
- **THEN** endet der Schritt von selbst, ohne Abbruch der Aktion.
