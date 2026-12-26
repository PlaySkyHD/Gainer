# Spec Delta

## ADDED Requirements

### Requirement: Neuer HealthKit-Typ in den iOS-Instructions
`.agents/instructions/ios.instructions.md` SHALL im Abschnitt „HealthKit und Live Activities“ verlangen: Kommt in einem Aufruf zu bisher gelesenen HealthKit-Typen ein neuer hinzu, gelten `errorAuthorizationNotDetermined` und `errorNoData` je Typ als „keine Proben“, und andere Fehler werden weiter gemeldet. Die Regel SHALL ein Vorbild nennen, das auf `main` existiert.

#### Scenario: Import liest zusätzlich einen neuen Typ
- **GIVEN** ein Agent erweitert einen Aufruf, der schon HealthKit-Typen liest, um einen weiteren Typ
- **WHEN** er die iOS-Instructions befolgt
- **THEN** führt `errorAuthorizationNotDetermined` für den neuen Typ zu einer leeren Liste für diesen Typ, und die übrigen Typen bleiben lesbar
