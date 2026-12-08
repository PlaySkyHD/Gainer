## ADDED Requirements

### Requirement: Visueller Entwurf im hybrid-Refinement
Führt ein Issue neue sichtbare Elemente ein (Kacheln, Diagramme, neue Layouts), SHALL das Refinement im Klärungsmodus hybrid dem Nutzer vor der Veröffentlichung einen visuellen Entwurf als eigenständige HTML-Seite oder Bild zeigen, keine ASCII-Vorschau, und seine Bestätigung mit Datum unter den Entscheidungen festhalten. Agentic SHALL keinen Entwurf als Ersatz für eine fehlende Nutzerentscheidung erzeugen.

#### Scenario: Issue mit neuen Kacheln im hybrid-Modus
- **GIVEN** ein Issue führt neue Kacheln auf einem Bildschirm ein und wird im Klärungsmodus hybrid refined
- **WHEN** der Agent die Gestaltung klärt und das Refinement veröffentlichen will
- **THEN** hat er dem Nutzer vorher einen HTML- oder Bildentwurf gezeigt, und die Bestätigung des Nutzers steht mit Datum unter den Entscheidungen des Issues

#### Scenario: Reine Textänderung ohne neue sichtbare Elemente
- **GIVEN** ein Issue ändert im hybrid-Modus nur Beschriftungen ohne neue sichtbare Elemente
- **WHEN** der Agent das Refinement veröffentlicht
- **THEN** ist kein visueller Entwurf nötig

#### Scenario: Fehlende Gestaltungsentscheidung in agentic
- **GIVEN** ein Issue mit neuen sichtbaren Elementen wird agentic geprüft und eine Nutzerentscheidung zur Gestaltung fehlt
- **WHEN** der Agent die Bereitschaft bewertet
- **THEN** erzeugt er keinen Entwurf als Ersatz und behandelt die fehlende Entscheidung als offene Frage (`blocked-needs-refinement`)
