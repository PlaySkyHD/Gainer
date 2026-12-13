## ADDED Requirements

### Requirement: Fix aller Stellen derselben Ursache
Vor jedem Fix eines Review-Befunds SHALL der aufrufende Workflow dieselbe Ursache an allen Stellen des Diffs suchen (jeder Aufrufer der scheiternden Operation, jeder Weg in denselben Zustand, jeder Schreiber derselben Daten, beide Grenzen eines Wertebereichs), die Fundstellen gemeinsam beheben und die geprüften Stellen in der `--prior`-Datei nennen. Der Review-Bericht SHALL je Befund die übrigen Stellen derselben Ursache im Review-Scope nennen; sie zählen als ein Befund.

#### Scenario: Fehler in einem von mehreren Aufrufern
- **GIVEN** ein Review meldet einen Fehler in einem Aufrufer einer Operation, die im Diff weitere Aufrufer hat
- **WHEN** der aufrufende Workflow den Fix vorbereitet
- **THEN** prüft er alle Aufrufer, behebt die betroffenen gemeinsam und nennt die geprüften Stellen in der `--prior`-Datei

#### Scenario: Muster in Spec oder Change-Artefakten
- **GIVEN** ein Review meldet sich überschneidende Szenarien eines Requirements, und der Fix ändert ein Spec-Delta
- **WHEN** der aufrufende Workflow den Fix vorbereitet
- **THEN** prüft er alle Szenarien desselben Requirements und durchsucht alle Artefakte des Changes einschließlich „Modified Capabilities“ im Proposal nach betroffenen Aussagen

#### Scenario: Berichtsformat des Briefs
- **GIVEN** eine beliebige Basis und ein Head
- **WHEN** der Agent den Brief mit `review_brief.py` erzeugt
- **THEN** verlangt der Abschnitt „Berichtsformat“ je Befund die übrigen Stellen derselben Ursache im Review-Scope und zählt sie als einen Befund
