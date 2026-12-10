## MODIFIED Requirements

### Requirement: Schreiben nur mit aktueller App

Ist für das Konto ein Schreibgerät mit einem Sync-Protokoll unter 6 registriert, MUST jedes Schreib-Tool für synchronisierte Daten mit dem Hinweis ablehnen, die Gainer-App auf dem Schreibgerät zu aktualisieren. Dasselbe MUST unter Protokoll 7 für Pläne und eigene Übungen gelten, unter 8 für persönliche Daten und berechnete Ziele, unter 11 für den Rhythmus und unter 13 für beendete Trainings. Ohne Schreibgerät SHALL Schreiben möglich sein, ohne Sync-Zustand MUST es abgelehnt werden.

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

#### Scenario: App mit Protokoll 12 und Training
- **GIVEN** das Schreibgerät von Nutzer A ist mit Protokoll 12 registriert
- **WHEN** die verbundene App `log_workout` aufruft
- **THEN** meldet das Tool, dass die App aktualisiert werden muss, und legt kein Training an; `save_training_plan` speichert weiterhin

## ADDED Requirements

### Requirement: Puls im Krafttraining über MCP

`get_workout` MUST `averageHeartRateBpm`, `maxHeartRateBpm`, `heartRateRecovery60AverageBpm`, `heartRateSensorName`, `sampleIntervalSeconds` und die Reihe `heartRateBpm` liefern, je Satz `completedAtUtc`, `startHeartRateBpm`, `peakHeartRateBpm`, `heartRateRiseBpm`, `heartRateRecovery60Bpm` und `heartRateNote` (`shortRest`, `noData` oder null), berechnet wie in der App. `get_workout_summary` MUST Ø/Max und je Übung die vier Mittelwerte liefern. Die Beschreibungen MUST die Fenster nennen.

#### Scenario: Training mit Puls
- **GIVEN** Nutzer A hat ein beendetes Training mit Pulsreihe vom Gurt „Polar H10“ und Satzzeiten, Nutzer B ein Training mit anderen Pulswerten
- **WHEN** die verbundene App von Nutzer A `get_workout` und `get_workout_summary` für das Training aufruft
- **THEN** liefern beide die Werte aus Nutzer As Reihe, `heartRateSensorName` „Polar H10“ und je Satz Start, Spitze, Anstieg und Erholung wie in der App
- **AND** ein Satz, nach dem der nächste vor 60 s abgehakt wurde, hat `heartRateRecovery60Bpm` null und `heartRateNote` `shortRest`

#### Scenario: Training ohne Puls
- **GIVEN** ein Training ohne Pulsreihe, dessen Sätze teils Satzzeiten tragen
- **WHEN** die verbundene App `get_workout` aufruft
- **THEN** sind die Pulsfelder null und `heartRateBpm` leer, `heartRateNote` ist null, und Sätze mit Satzzeit liefern `completedAtUtc`

#### Scenario: Satz ohne Messwerte
- **GIVEN** ein Training mit Pulsreihe, deren Werte um eine Satzzeit herum fehlen
- **WHEN** die verbundene App `get_workout` aufruft
- **THEN** hat dieser Satz `heartRateNote` `noData` und keine Pulswerte

#### Scenario: Training ändern behält den Puls
- **GIVEN** ein beendetes Training mit Pulsreihe und Satzzeiten
- **WHEN** die verbundene App `update_workout` mit einem korrigierten Gewicht aufruft und der Nutzer bestätigt
- **THEN** behält das Training Reihe, Quelle und die Satzzeiten der behaltenen Sätze

### Requirement: Puls in den Trainings-Skills

Der Skill `fitness-data-principles` MUST bei der Auswertung eines einzelnen Trainings Ø/Max-Puls und je Satz Start, Spitze, Anstieg und Erholung nennen. Der Skill `training-progression-recovery` MUST Pulserholung und Anstieg zwischen Sätzen als Hinweis auf Ermüdung innerhalb einer Einheit nennen, mit dem Vorbehalt, dass beides von Pausenlänge und Quelle abhängt und nur innerhalb derselben Quelle verglichen wird.

#### Scenario: Skills lesen
- **GIVEN** eine verbundene App
- **WHEN** sie die `SKILL.md` von `fitness-data-principles` und `training-progression-recovery` liest
- **THEN** nennen beide die Pulswerte wie beschrieben, und der Test auf existierende Tool-Namen bleibt grün
