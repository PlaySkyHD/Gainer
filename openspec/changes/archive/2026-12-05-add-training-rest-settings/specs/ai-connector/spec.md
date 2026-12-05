## ADDED Requirements

### Requirement: Pausenvorgaben lesen

Der MCP-Server SHALL `get_training_rest_settings` anbieten: lesend, nur für das eigene Konto, mit `warmupRestSeconds`, `normalRestSeconds`, `saved` und `version`. Ohne gespeicherte Vorgaben MUST es 120 und 180 mit `saved = false` liefern, ohne etwas zu speichern. Die Beschreibung MUST die Werte als Vorgaben ausweisen, nicht als gemessene Pausen.

#### Scenario: Unkonfiguriertes Konto
- **GIVEN** Nutzer A hat keine Pausenvorgaben gespeichert, Nutzer B hat 60 und 150
- **WHEN** die verbundene App von Nutzer A `get_training_rest_settings` aufruft
- **THEN** liefert es 120, 180, `saved = false` und Version 0, und der Änderungsfeed bleibt unverändert

### Requirement: Pausenvorgaben ändern

Mit Schreibrecht SHALL `set_training_rest_settings` die genannten Vorgaben ändern; mindestens eine ist anzugeben, ungenannte bleiben. Grenzen 5–1800 MUST vor jeder Rückfrage geprüft werden. Gleiche Werte enden ohne Schreiben als unverändert. Jede Änderung MUST die Bestätigung nach „Bestätigung vor Ändern und Löschen“ verlangen, im Schreibvorgang die Version erneut prüfen und über denselben Änderungsfeed wie die App schreiben. Unter Protokoll 12 des Schreibgeräts MUST es ablehnen.

#### Scenario: Normal ändern
- **GIVEN** Nutzer A hat 90 und 180 gespeichert und der Client unterstützt kein MRTR
- **WHEN** die verbundene App `set_training_rest_settings` mit `normalRestSeconds = 240` und danach mit dem gelieferten Token aufruft
- **THEN** speichert der Server 90 und 240, und das Telefon übernimmt sie beim nächsten Pull

#### Scenario: Ohne Schreibrecht
- **GIVEN** die verbundene App hat kein Schreibrecht
- **WHEN** sie die Tools auflistet
- **THEN** fehlt `set_training_rest_settings`, und `get_training_rest_settings` ist vorhanden

#### Scenario: Stand geändert
- **GIVEN** die verbundene App hat ein Token für Normal 240 erhalten, und danach hat das Telefon Aufwärmen geändert
- **WHEN** sie mit dem Token erneut aufruft
- **THEN** ändert das Tool nichts und meldet, dass sich der Stand geändert hat

#### Scenario: App mit Protokoll 11
- **GIVEN** das Schreibgerät von Nutzer A ist mit Protokoll 11 registriert
- **WHEN** die verbundene App `set_training_rest_settings` bestätigt aufruft
- **THEN** meldet das Tool, dass die App aktualisiert werden muss, und der Änderungsfeed bleibt unverändert
