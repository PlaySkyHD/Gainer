## ADDED Requirements

### Requirement: Dauer und Strecke im Sync

Trainings und eigene Übungen SHALL erst ab dem Protokoll `SyncProtocol.TimedSetsVersion` geliefert und angenommen werden; ältere Apps MUST dafür `upgrade_required` erhalten und behalten ihre wartenden Änderungen. Werte, die nicht zum Übungstyp passen, speichert der Server, ohne sie zu rechnen.

#### Scenario: Ältere App
- **GIVEN** eine App mit dem Protokoll davor hat ein geändertes Training in der Warteschlange
- **WHEN** sie synchronisiert
- **THEN** antwortet der Server mit `upgrade_required`, kein Satz verliert Werte, und die Änderung bleibt bis zum Update erhalten

### Requirement: Dauer und Strecke beim Zusammenführen

Beim Zusammenführen fremder Änderungen MUST Dauer und Strecke wie Gewicht und Wiederholungen zu den Sätzen ihrer Übung gehören: Ändert nur eine Seite die Sätze, gilt ihr Stand; ändern beide sie, entsteht ein sichtbarer Konflikt.

#### Scenario: App ändert die Strecke, der Assistent den Titel
- **GIVEN** ein Training mit Farmer's Walk, 32 kg und 30 m
- **WHEN** das Telefon offline die Strecke auf 40 m und der Assistent den Titel ändert
- **THEN** hat das Training nach dem Sync den neuen Titel und der Satz 32 kg und 40 m

#### Scenario: App und Assistent ändern denselben Satz
- **GIVEN** ein Satz Farmer's Walk mit 32 kg und 30 m
- **WHEN** das Telefon offline die Strecke und der Assistent die Dauer ändert
- **THEN** zeigt die App einen Konflikt, und keine der beiden Änderungen geht still verloren
