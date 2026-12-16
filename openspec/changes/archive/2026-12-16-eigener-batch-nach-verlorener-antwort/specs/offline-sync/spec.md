## MODIFIED Requirements

### Requirement: Unterbrechung und Retry ohne Datenverlust

Die Anwendung MUST ausstehende Mutationen bei Verbindungsfehler, Timeout, App-Abbruch oder Serverfehler erhalten und später mit derselben Mutation-ID erneut versuchen. Ein permanenter fachlicher Fehler SHALL den betroffenen Eintrag sichtbar blockieren, ohne andere unabhängige Einträge zu verlieren.

#### Scenario: Netzwerk bricht während Sync ab

- **GIVEN** mehrere lokale Mutationen warten auf Synchronisation
- **WHEN** die Verbindung während der Übertragung abbricht
- **THEN** bleiben alle nicht eindeutig bestätigten Mutationen ausstehend und können idempotent erneut gesendet werden

#### Scenario: Einzelne Mutation ist ungültig

- **GIVEN** ein ausstehender Eintrag verletzt eine aktuelle fachliche Validierung
- **WHEN** der Server ihn dauerhaft ablehnt
- **THEN** kennzeichnet die Anwendung genau diesen Eintrag mit verständlichem Fehler und lässt unabhängige gültige Einträge weiter synchronisieren

#### Scenario: Antwort auf eigene Änderung geht verloren

- **GIVEN** der Server hat eine Änderung oder Löschung dieses Geräts angewendet, die Antwort ging verloren
- **WHEN** die App den zugehörigen Batch zieht
- **THEN** entsteht kein Konflikt, die App zeigt den Serverstand, und der Eintrag verlässt die Outbox
