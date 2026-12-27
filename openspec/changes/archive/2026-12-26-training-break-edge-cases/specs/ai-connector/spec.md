## ADDED Requirements

### Requirement: Pausen über MCP kürzen und erklären

`save_training_break` MUST eine vorhandene Pause mit gleichem ersten Tag immer kürzen, auch wenn sie vor mehr als 366 Tagen begann oder danach noch länger als 366 Tage ist. `reschedule_workout` MUST Verschieben und Überspringen eines Trainings, das an einem Pausentag entfällt (Status `OnBreak`), ablehnen und die Pause als Grund nennen; `Restore` holt ein dorthin verschobenes Training weiter zurück.

#### Scenario: Alte lange Pause kürzen
- **GIVEN** Nutzer A hat eine zusammengefasste Pause, die vor 400 Tagen begann und in 10 Tagen endet, Nutzer B eine eigene Pause
- **WHEN** die verbundene App von Nutzer A sie mit `replacesFrom` und gleichem ersten Tag auf gestern enden lässt und bestätigt
- **THEN** endet sie gestern, obwohl sie noch 400 Tage lang ist, und die Pause von Nutzer B bleibt unverändert

#### Scenario: Neue oder verlängerte Pause über 366 Tage
- **GIVEN** Nutzer A hat eine Pause von 5 Tagen ab morgen
- **WHEN** die verbundene App eine neue Pause von 367 Tagen einträgt oder diese mit `replacesFrom` auf 367 Tage verlängert
- **THEN** lehnt das Tool beides ab und ändert nichts

#### Scenario: Training in der Pause verschieben oder überspringen
- **GIVEN** morgen ist Pause, und der Rhythmus sieht dort Push vor
- **WHEN** die verbundene App `reschedule_workout` für morgen mit `Move` oder `Skip` aufruft
- **THEN** lehnt das Tool ab, nennt die Pause als Grund und ändert nichts

#### Scenario: Verschobenes Training aus der Pause zurückholen
- **GIVEN** Push von heute liegt verschoben auf morgen, und danach wurde für morgen eine Pause eingetragen
- **WHEN** die verbundene App `reschedule_workout` für morgen mit `Restore` aufruft
- **THEN** steht Push wieder an seinem Tag

## MODIFIED Requirements

### Requirement: Schreiben nur mit aktueller App

Ist ein Schreibgerät mit einem Sync-Protokoll unter 6 registriert, MUST jedes Schreib-Tool für synchronisierte Daten mit dem Hinweis ablehnen, die Gainer-App auf dem Schreibgerät zu aktualisieren. Dasselbe MUST gelten: unter 7 für Pläne und eigene Übungen, unter 8 für persönliche Daten und berechnete Ziele, unter 14 für beendete Trainings, unter `SyncProtocol.TrainingBreaksVersion` für den Rhythmus. Ohne Schreibgerät SHALL Schreiben möglich sein, ohne Sync-Zustand MUST es abgelehnt werden.

#### Scenario: Alte App ist Schreibgerät
- **GIVEN** das Schreibgerät von Nutzer A ist mit Protokoll 5 registriert
- **WHEN** die verbundene App `log_water` aufruft
- **THEN** meldet das Tool, dass die App aktualisiert werden muss, und der Änderungsfeed bleibt unverändert

#### Scenario: App mit Protokoll 6 und Trainingsplan
- **GIVEN** das Schreibgerät von Nutzer A ist mit Protokoll 6 registriert
- **WHEN** die verbundene App `log_water` und danach `save_training_plan` aufruft
- **THEN** speichert sie das Wasser, und für den Plan meldet das Tool, dass die App aktualisiert werden muss
- **AND** nach der Registrierung mit Protokoll 7 speichert `save_training_plan` den Plan

#### Scenario: App mit Protokoll 7 und persönliche Daten
- **GIVEN** das Schreibgerät von Nutzer A ist mit Protokoll 7 registriert
- **WHEN** die verbundene App `set_profile` aufruft
- **THEN** meldet das Tool, dass die App aktualisiert werden muss, und nach der Registrierung mit Protokoll 8 speichert es die Werte

#### Scenario: App mit Protokoll 7 und berechnetes Ziel
- **GIVEN** das Schreibgerät von Nutzer A ist mit Protokoll 7 registriert
- **WHEN** die verbundene App `apply_calculated_nutrition_targets` mit Bestätigungstoken aufruft
- **THEN** meldet das Tool, dass die App aktualisiert werden muss, und speichert kein Ziel

#### Scenario: App mit Protokoll 10 und Rhythmus
- **GIVEN** das Schreibgerät von Nutzer A ist mit Protokoll 10 registriert
- **WHEN** die verbundene App `save_training_schedule` aufruft
- **THEN** meldet das Tool, dass die App aktualisiert werden muss, und `save_training_plan` speichert weiterhin

#### Scenario: App mit Protokoll 13 und Training
- **GIVEN** das Schreibgerät von Nutzer A ist mit Protokoll 13 registriert
- **WHEN** die verbundene App `log_workout` aufruft
- **THEN** meldet das Tool, dass die App aktualisiert werden muss, und legt kein Training an; `save_training_plan` speichert weiterhin
