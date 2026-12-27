## ADDED Requirements

### Requirement: Stand der Datenschutzseite mitziehen
Ändert ein Issue den Text der Datenschutzseite `/datenschutz` inhaltlich, SHALL das Refinement „Stand: …“ in `deploy/Caddyfile` mit dem Datum dieser Textänderung in den Scope nehmen. Reine Tippfehler und Umformulierungen ohne geänderte Aussage SHALL das Datum nicht ändern.

#### Scenario: Geänderter Satz
- **GIVEN** ein Issue ändert die Aussage eines Satzes auf `/datenschutz`
- **WHEN** das Refinement den Scope festlegt
- **THEN** gehört „Stand: …“ mit dem Datum dieser Textänderung dazu

#### Scenario: Tippfehler
- **GIVEN** ein Issue korrigiert auf `/datenschutz` nur einen Tippfehler
- **WHEN** das Refinement den Scope festlegt
- **THEN** bleibt „Stand: …“ unverändert
