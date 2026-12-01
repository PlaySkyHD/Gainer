## ADDED Requirements

### Requirement: Designphase und belegte Refinement-Bereitschaft
Refinement SHALL ein angemessenes fachliches und technisches Design mit Lösung, Entscheidungen, Verträgen und Umsetzungs-/Prüfplan veröffentlichen. Delivery und direkte Issue-Implementierung SHALL diese aktuelle Evidenz in beiden Modi vor Umsetzung prüfen. Status oder Label allein SHALL nicht genügen. Fehlende materielle Planung SHALL zurück ins Refinement führen, ohne Exploration innerhalb von Delivery.

#### Scenario: Nur Todo ohne Design
- **GIVEN** ein Issue steht auf Todo, aber enthält keine begründete Lösung oder umsetzbare Übergabe
- **WHEN** Delivery im Modus hybrid oder agentic startet
- **THEN** liefert es blocked-needs-refinement mit fehlenden Belegen, ohne Claim, Worktree oder Codeänderung.

#### Scenario: UI-Design im Refinement
- **GIVEN** ein Issue verändert einen Eingabeablauf mit Lade- und Fehlerzuständen
- **WHEN** Refinement die Bereitschaft veröffentlicht
- **THEN** sind Ablauf, betroffene Zustände, Barrierefreiheitskriterien, technische Einbindung und passende Prüfungen dokumentiert; die neue Delivery-Session benötigt den alten Chat nicht.

#### Scenario: Neue Information nach Refinement
- **GIVEN** ein veröffentlichtes Design war bereit, aber ein neuer Kommentar ändert den fachlichen Scope materiell
- **WHEN** Delivery den aktuellen Issue-Stand validiert
- **THEN** wird der frühere ready-Nachweis neu bewertet und bei ungeklärtem Design zurück ins Refinement verwiesen.

#### Scenario: Kleine technische Korrektur
- **GIVEN** eine kleine Korrektur hat ein kurzes, vollständiges Design mit Ursache, Lösung und passendem Prüfplan
- **WHEN** der Readiness-Preflight läuft
- **THEN** genügt dieser belegte Umfang ohne pauschale UI-Mockups oder Festlegung jeder lokalen Codeentscheidung.
