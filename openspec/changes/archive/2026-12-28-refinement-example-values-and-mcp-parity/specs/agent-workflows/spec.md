## ADDED Requirements

### Requirement: Erfundene Beispielwerte im Issue
`refinement-readiness.md` SHALL verlangen, dass Beispielwerte im Issue immer erfunden sind. Zeigt ein Entwurf echte Nutzerdaten, SHALL der Agent jeden Wert vor dem Speichern des Issues ersetzen, auch in Akzeptanzkriterien und Rechenbeispielen, weil das Repository öffentlich ist.

#### Scenario: Entwurf mit echten Trainingswerten
- **GIVEN** der bestätigte Entwurf zeigt Gewichte und Wiederholungen aus dem echten Training des Nutzers
- **WHEN** der Agent den Entwurf als Text im Issue beschreibt
- **THEN** ersetzt er vor dem Speichern jeden dieser Werte durch einen erfundenen, auch in Akzeptanzkriterien und Rechenbeispielen

### Requirement: MCP-Parität vor Produktfragen
Plant ein Issue eine neue Ansicht, Eingabe, Kennzahl oder Datenart in der App, SHALL der Agent vor der ersten Produktfrage die Parität in `backend.instructions.md`, Abschnitt „MCP-Connector“, lesen. Eine Option ohne MCP-Tool SHALL nennen, dass sie dort eine Ausnahme braucht; deren Eintrag SHALL dann in den Scope gehören. `refinement-readiness.md` SHALL auf den Abschnitt verlinken, statt die Ausnahmeliste zu kopieren.

#### Scenario: Option „kein Zugriff über Assistenten“
- **GIVEN** ein Issue plant eine neue Ansicht in der App, und eine Option lautet „kein Zugriff über Assistenten“
- **WHEN** der Agent dem Nutzer die Optionen vorlegt
- **THEN** nennt diese Option, dass sie eine Ausnahme von der Parität in `backend.instructions.md` braucht
- **AND** wählt der Nutzer sie, steht der Eintrag der Ausnahme im Scope des Issues
