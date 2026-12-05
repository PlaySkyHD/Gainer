## ADDED Requirements

### Requirement: Datenschutzartefakte bei geänderter Datenverarbeitung
Ändert ein Issue Datenkategorien, Zwecke, externe Empfänger oder Weitergaben einschließlich MCP, Speicherung oder Speicherdauer oder ändert es Required-Reason-APIs oder Tracking eines iOS-Targets, SHALL das Refinement-Design die Datenschutzerklärung in `deploy/Caddyfile` und je betroffenem iOS-Target dessen Privacy Manifest prüfen und jedes Artefakt anpassen oder seine Nichtbetroffenheit begründen. Das Review SHALL fehlende Prüfung oder falsche Angaben als Befund melden.

#### Scenario: Neuer MCP-Empfänger für bestehende Daten
- **GIVEN** ein Issue gibt bereits gespeicherte Daten über ein neues MCP-Tool an einen KI-Assistenten weiter
- **WHEN** das Refinement das Design festlegt
- **THEN** prüft es die Datenschutzerklärung und darf Runner- und Widget-Manifest mit der Begründung unverändert lassen, dass Erhebung, Zwecke, Tracking und Required-Reason-APIs der Targets gleich bleiben

#### Scenario: Neue Datenerhebung in der App
- **GIVEN** ein Issue lässt die App einen neuen Apple-Health-Datentyp lesen
- **WHEN** das Refinement das Design festlegt
- **THEN** prüft es das Runner-Manifest und das Widget-Manifest nur nach eigener Betroffenheit des Widget-Targets

#### Scenario: Neue Required-Reason-API bei gleichen Datentypen
- **GIVEN** ein Issue nutzt in einem Target eine neue Required-Reason-API, ohne neue Daten zu erheben
- **WHEN** das Refinement das Design festlegt
- **THEN** prüft es das Privacy Manifest dieses Targets

#### Scenario: Änderung ohne Datenverarbeitung
- **GIVEN** ein Issue ändert nur Text oder Layout ohne neue Daten, Zwecke, Empfänger oder Speicherung
- **WHEN** das Refinement das Design festlegt
- **THEN** entsteht kein zusätzlicher Datenschutz-Scope

#### Scenario: Review findet fehlende Prüfung
- **GIVEN** ein PR fügt einen externen Empfänger hinzu und weder Issue noch Diff belegen die Prüfung der Datenschutzerklärung
- **WHEN** das Review den Diff prüft
- **THEN** meldet es einen Befund mit Verweis auf die Regel im Readiness-Vertrag und verlangt keine kosmetischen Manifest-Diffs
