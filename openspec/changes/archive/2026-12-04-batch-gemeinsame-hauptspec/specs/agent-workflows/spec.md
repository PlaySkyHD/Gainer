## ADDED Requirements

### Requirement: Hauptspec der Ziel-Capability ist bei paralleler Batch-Delivery ein gemeinsamer Dateibereich
Der Batch-Vertrag SHALL die Hauptspec der Ziel-Capability (`openspec/specs/<capability>/spec.md`) als gemeinsamen Dateibereich nennen, weil `openspec archive` neue Anforderungen dort am Ende anhängt. Parallele Issues derselben Ziel-Capability SHALL seriell gemergt werden, oder der Auftrag plant ein, dass jeder spätere PR main integriert, beide Anforderungen erhält und CI, Sonar und Review am neuen Head neu belegt.

#### Scenario: Parallele Issues derselben Capability
- **GIVEN** ein Batch soll zwei Issues mit derselben Ziel-Capability parallel liefern
- **WHEN** der Agent die Dateibereiche für die Parallelisierung prüft
- **THEN** gelten beide als überlappend in `openspec/specs/<capability>/spec.md`, und der Agent mergt sie seriell oder plant das Nachintegrieren von main samt neuer Belege am neuen Head ein

#### Scenario: Verschiedene Capabilities
- **GIVEN** zwei Issues mit verschiedenen Ziel-Capabilities und sonst getrennten Dateien
- **WHEN** der Agent die Dateibereiche prüft
- **THEN** begründet die Hauptspec allein keine Überlappung
