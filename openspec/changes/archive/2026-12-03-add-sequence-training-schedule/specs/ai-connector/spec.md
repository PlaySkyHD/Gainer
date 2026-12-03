## MODIFIED Requirements

### Requirement: Schreiben nur mit aktueller App

Ist für das Konto ein Schreibgerät mit einem Sync-Protokoll unter 6 registriert, MUST jedes Schreib-Tool für synchronisierte Daten mit dem Hinweis ablehnen, die Gainer-App auf dem Schreibgerät zu aktualisieren. Für Trainingspläne, Trainings und eigene Übungen MUST dasselbe unter Protokoll 7 gelten, für den Rhythmus unter Protokoll 11, für persönliche Daten und berechnete Ziele unter Protokoll 8. Ohne Schreibgerät SHALL Schreiben möglich sein, ohne Sync-Zustand MUST es abgelehnt werden.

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

### Requirement: Skill Trainingsplan

Der Skill `training-plan-builder` SHALL vor Fragen Gedächtnis und Daten lesen, nur fehlende Angaben in einem kurzen Interview erfragen, den Plan zuerst zur Abstimmung zeigen und Pläne und Trainingsrhythmus erst nach Zustimmung mit `save_training_plan` und `save_training_schedule` anlegen. Hat der Nutzer keine festen Trainingstage, SHALL der Skill den Rhythmus-Modus Reihenfolge, optional mit Wochenziel, vorschlagen.

#### Scenario: Plan nach Zustimmung
- **GIVEN** der Nutzer bittet um einen Trainingsplan und das Gedächtnis kennt Ausrüstung und Trainingstage
- **WHEN** der Assistent dem Skill `training-plan-builder` folgt
- **THEN** fragt er nicht nach Ausrüstung und Tagen, zeigt den Plan und ruft `save_training_plan` erst nach der Zustimmung auf

#### Scenario: Ohne feste Tage
- **GIVEN** der Nutzer möchte drei Ganzkörperpläne und trainiert, wann er Zeit hat
- **WHEN** der Assistent dem Skill `training-plan-builder` folgt
- **THEN** schlägt er die Reihenfolge der drei Pläne statt fester Tage vor und speichert sie nach Zustimmung mit `save_training_schedule` im Modus `sequence`

## ADDED Requirements

### Requirement: Rhythmus-Tools in der Reihenfolge

`save_training_schedule` SHALL den Modus `sequence` mit geordneten Plänen, optionalem Plan „als Nächstes“ (gilt ab dem Aufruf) und optionalem Wochenziel annehmen. `get_training_schedule` und `get_training_today` MUST dafür den Plan „als Nächstes“ und den Wochenfortschritt wie die App liefern, ohne geplante oder verpasste Trainings. `shift_training_schedule` und `reschedule_workout` MUST in der Reihenfolge ablehnen, ohne zu schreiben.

#### Scenario: Reihenfolge lesen
- **GIVEN** Nutzer A hat die Reihenfolge A, B, C mit Wochenziel 3, hat gestern A beendet; Nutzer B hat einen eigenen Rhythmus
- **WHEN** die verbundene App von Nutzer A `get_training_today` aufruft
- **THEN** nennt das Ergebnis B als Nächstes und den Wochenfortschritt, aber nichts von Nutzer B

#### Scenario: Verschieben in der Reihenfolge
- **GIVEN** Nutzer A hat eine Reihenfolge
- **WHEN** die verbundene App `shift_training_schedule` aufruft
- **THEN** meldet das Tool, dass die Reihenfolge keine Termine hat, und der Rhythmus bleibt unverändert
