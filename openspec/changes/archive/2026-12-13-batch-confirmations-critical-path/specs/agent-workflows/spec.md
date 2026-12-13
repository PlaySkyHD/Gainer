## ADDED Requirements

### Requirement: Bestätigungen vor dem Batch-Start und kritischer Pfad
Vor dem ersten Issue-Start SHALL der Orchestrator offene Nutzerbestätigungen der Auswahl in einer Nachricht vorlegen. Wartende Issues SHALL samt hart abhängigen Issues mit Wartegrund im Feld `waiting` der eigenen Batch-Datei stehen, auch bei abwesendem Nutzer, und nach der Bestätigung erneut über refine-issue geprüft werden. Die längste Kette seriell zu liefernder Issues SHALL zuerst starten, sobald ihr erstes Issue bereit ist.

#### Scenario: Zwei Issues warten auf Entwurfsbestätigung
- **GIVEN** zwei Issues der Auswahl warten auf die Bestätigung ihrer visuellen Entwürfe, weitere Issues sind bereit und unabhängig
- **WHEN** der Orchestrator den Batch startet
- **THEN** legt er beide Bestätigungen vor dem ersten Issue-Start in einer gesammelten Nachricht vor, und die unabhängigen bereiten Issues starten

#### Scenario: Wartendes Issue mit abhängigen Issues
- **GIVEN** ein Issue wartet auf eine Nutzerbestätigung, und weitere Issues der Auswahl hängen hart davon ab
- **WHEN** der Orchestrator die Batch-Datei schreibt und der Nutzer später bestätigt
- **THEN** enthält `waiting` das Issue mit Wartegrund und seinen Abhängigen, und vor dem Start läuft erneut der Preflight über refine-issue

#### Scenario: Kette und kurze unabhängige Issues
- **GIVEN** eine bereite Kette A → B → C hart abhängiger Issues und zwei kurze unabhängige bereite Issues bei serieller Lieferung
- **WHEN** der Orchestrator die Startreihenfolge festlegt
- **THEN** startet A zuerst, und die kurzen Issues füllen freie Plätze

#### Scenario: Nutzer abwesend oder Preflight nicht bereit
- **GIVEN** ein Issue wartet auf eine Nutzerbestätigung, und der Nutzer ist nicht anwesend oder der Preflight nach der Bestätigung ergibt nicht `ready`
- **WHEN** der Orchestrator den Batch fortsetzt
- **THEN** bleibt das Issue samt Abhängigen mit Grund in `waiting`, unabhängige bereite Issues laufen weiter, und die offenen Bestätigungen beziehungsweise `blocked-needs-refinement` stehen im Batch-Abschluss
