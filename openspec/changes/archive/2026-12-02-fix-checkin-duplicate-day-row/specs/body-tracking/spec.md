## ADDED Requirements

### Requirement: Ein Check-in je Datum in der App
Liegen für ein Datum lokal mehrere Check-in-Zeilen vor, etwa weil ein Pull einen nie bestätigten lokalen Check-in nicht übernehmen konnte, MUST die App im Verlauf genau einen Check-in dieses Datums zeigen und Änderungen an genau diese Zeile schreiben. Eine vom Server bestätigte Zeile MUST dabei vor einer unbestätigten gelten.

#### Scenario: Bestätigte Zeile gewinnt
- **GIVEN** für den 12.10. liegen ein unbestätigter lokaler Check-in und ein vom Server bestätigter Check-in vor
- **WHEN** der Nutzer den Verlauf öffnet oder den Check-in des Tages ändert, Schritte, Ruhewerte oder Körperzusammensetzung übernommen werden
- **THEN** zeigt der Verlauf den 12.10. einmal mit den Werten der bestätigten Zeile, und die Änderung geht als Update mit deren Serverversion an die bestätigte Zeile
