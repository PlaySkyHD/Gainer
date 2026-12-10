## ADDED Requirements

### Requirement: Nachgetragene Cardio-Einheiten in Protokoll 17

Cardio-Einheiten MUST Protokoll 17 verlangen, weil sie die Herkunft `manual` und den Ø-Puls `averageHeartRateBpm` tragen können; eine ältere App hielte `manual` für eine eigene Aufzeichnung, exportierte sie nach Apple Health und verlöre beim Speichern den Ø-Puls. Pull, Registrierung und Push einer App mit älterem Protokoll für ein Konto mit Cardio-Einheiten MUST mit `upgrade_required` enden, ohne dass Änderungen verloren gehen. Die App MUST beide Felder beim Speichern erhalten.

#### Scenario: App mit Protokoll 16
- **GIVEN** ein Konto mit Cardio-Einheiten und eine App mit Protokoll 16
- **WHEN** sie abruft oder eine Cardio-Änderung sendet
- **THEN** antwortet der Server mit `upgrade_required`, und die Änderung bleibt in der Outbox

#### Scenario: Notiz einer nachgetragenen Einheit ändern
- **GIVEN** eine nachgetragene Einheit mit Ø-Puls 140 ist auf dem iPhone
- **WHEN** der Nutzer in der App die Notiz ändert und synchronisiert
- **THEN** behält die Einheit auf dem Server `source` `manual`, den App-Namen und Ø-Puls 140
