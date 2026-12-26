## ADDED Requirements

### Requirement: Reihenfolgeabhängigen Formularzustand systematisch testen
`testing.instructions.md` SHALL für neue oder geänderte Formulare, die offene Eingaben beim Wechsel von Tag oder Auswahl auf einen anderen gespeicherten Stand mitnehmen, eine reine Zustandsklasse und einen Test aller kurzen Schrittfolgen gegen ein unabhängiges Soll verlangen. `code-review` SHALL diesen Test als Teil des Fixes verlangen, wenn ein bestätigter Befund eine Zustandslogik betrifft, in der schon eine frühere Runde einen Fehler fand.

#### Scenario: Zweiter Fehler in derselben Zustandslogik
- **GIVEN** Runde 1 fand einen Fehler im Formularzustand, und Runde 2 bestätigt einen weiteren Fehler in derselben Klasse
- **WHEN** der aufrufende Workflow den Fix vorbereitet
- **THEN** enthält der Fix vor der nächsten Runde den systematischen Test nach `testing.instructions.md` statt nur eines weiteren Einzelfalls

#### Scenario: Erster Fehler
- **GIVEN** ein bestätigter Befund betrifft eine Zustandslogik, in der keine frühere Runde einen Fehler fand
- **WHEN** der aufrufende Workflow den Fix vorbereitet
- **THEN** genügt nach dieser Regel ein Bugfix-Test, der ohne den Fix fehlschlägt
