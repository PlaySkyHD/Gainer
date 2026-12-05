## MODIFIED Requirements

### Requirement: Designphase und belegte Refinement-Bereitschaft
Refinement SHALL ein angemessenes fachliches und technisches Design mit Lösung, Entscheidungen, Verträgen und Umsetzungs-/Prüfplan veröffentlichen und geänderte Aussagen gegen die Hauptspecs aller Capabilities prüfen. Delivery und direkte Issue-Implementierung SHALL diese aktuelle Evidenz in beiden Modi vor Umsetzung prüfen. Status oder Label allein SHALL nicht genügen. Fehlende materielle Planung SHALL zurück ins Refinement führen, ohne Exploration innerhalb von Delivery.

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

#### Scenario: Widerspruch außerhalb der genannten Capabilities
- **GIVEN** ein Refinement beschließt, dass Backups gelöschte Daten bis zu 12 Monate enthalten, und nennt nur `account-access` und `operations`, während `ios-app` eine Backup-Höchstfrist ausschließt
- **WHEN** Refinement die geänderte Aussage mit `git grep -n '<Begriff>' origin/main -- openspec/specs` sucht und Anforderungen samt Szenarien liest
- **THEN** nennt der veröffentlichte Auftrag `ios-app` mit beiden betroffenen Anforderungen, ihren Szenarien und der nötigen Änderung und nimmt `ios-app` als Ziel-Capability auf.

#### Scenario: Widerspruch auf main bereits behoben
- **GIVEN** die Hauptspec beschreibt die beschlossene Aussage bereits
- **WHEN** Refinement den Abgleich ausführt
- **THEN** meldet es keinen offenen Widerspruch und hält den Abgleich als geprüft fest.

#### Scenario: Formulierung ohne Vertragsänderung
- **GIVEN** ein Issue formuliert einen Text um, ohne eine fachliche Aussage oder einen Verhaltensvertrag zu ändern
- **WHEN** Refinement die Hauptspecs prüft
- **THEN** verlangt der Auftrag keine Spec-Änderung; ein fehlender Treffer gilt als geprüft, aber nicht allein als Beleg für Widerspruchsfreiheit.

#### Scenario: Widerspruch ohne bestätigte Entscheidung
- **GIVEN** eine Hauptspec-Anforderung widerspricht der geplanten Änderung und keine Nutzerentscheidung klärt den Zielkonflikt
- **WHEN** Refinement oder der Delivery-Preflight die Bereitschaft prüft
- **THEN** ist das Issue nicht ready; Delivery liefert `blocked-needs-refinement`, ohne Specs umzuschreiben oder zu explorieren.
