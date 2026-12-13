## ADDED Requirements

### Requirement: Nutzer der Vorwerte in Mobile-Regeln prüfen
`.agents/instructions/mobile.instructions.md`, Abschnitt „Aufbau“, SHALL für Features, die ändern, was als Vorwert gilt oder angezeigt wird, die Prüfung jedes Nutzers beider Quellen `previousValues` und `placeholderValues` per grep verlangen und die bekannten Nutzer nennen. Je Nutzer wird die geltende Quelle in der Spec festgehalten. Bei geänderter Ermittlung werden `PreviousValues.cs` und die Fixture `contracts/fixtures/previous-values.json` nachgezogen.

#### Scenario: Feature ändert den angezeigten Vorwert
- **GIVEN** ein Feature ändert, welcher Wert in der Trainingsansicht als Vorwert angezeigt wird
- **WHEN** der Agent den Regelpunkt befolgt
- **THEN** listet er mit `grep -rlnE 'previousValues|placeholderValues' apps/mobile/lib` alle Nutzer beider Quellen, auch `_canReopen` und `_nextSetLabel`, und hält die gewählte Quelle je Nutzer in der Spec fest.

#### Scenario: Ermittlung der Vorwerte ändert sich
- **GIVEN** ein Feature ändert, wie `previousValuesFor` Vorwerte ermittelt
- **WHEN** der Agent den Regelpunkt befolgt
- **THEN** zieht er `src/Gainer.Core/Training/PreviousValues.cs` und `contracts/fixtures/previous-values.json` im selben Change nach.
