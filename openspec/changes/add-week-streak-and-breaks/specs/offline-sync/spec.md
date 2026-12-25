## ADDED Requirements

### Requirement: Pausen und frühere Wochenziele im Sync

Der Rhythmus SHALL Pausen und frühere Wochenziele tragen und erst ab dem Protokoll `SyncProtocol.TrainingBreaksVersion` geliefert und angenommen werden; ältere Apps MUST dafür `upgrade_required` erhalten und behalten ihre wartenden Änderungen. Beim Zusammenführen MUST die Liste der Pausen und die der früheren Wochenziele je als ein Wert gelten. Der Server MUST überlappende, ungeordnete oder mehr als 200 Pausen ablehnen.

#### Scenario: Ältere App
- **GIVEN** eine App mit dem Protokoll davor hat ein übersprungenes Training in der Warteschlange
- **WHEN** sie synchronisiert
- **THEN** antwortet der Server mit `upgrade_required`, keine Pause geht verloren, und die Änderung bleibt bis zum Update erhalten

#### Scenario: Pause und übersprungenes Training
- **GIVEN** das Telefon hat offline ein Training übersprungen, und der Assistent hat danach eine Pause eingetragen
- **WHEN** das Telefon synchronisiert
- **THEN** hat der Rhythmus auf dem Server und in der App beides, und es bleibt kein Konflikt

#### Scenario: Pausen von beiden Seiten
- **GIVEN** das Telefon hat offline eine Pause im Juni eingetragen, und der Assistent hat danach eine im Juli eingetragen
- **WHEN** das Telefon synchronisiert
- **THEN** erscheint der Rhythmus in der Konfliktliste
