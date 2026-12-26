## RENAMED Requirements

- FROM: `### Requirement: Rhythmus in Protokoll 11`
- TO: `### Requirement: Rhythmus mit Reihenfolge im Sync`

## MODIFIED Requirements

### Requirement: Neue Ressourcen nur für Apps, die sie kennen

Jeder Ressourcentyp SHALL ein Mindestprotokoll haben; ein Pull ohne `protocolVersion` MUST als Protokoll 3 gelten. Der Server DARF einem Client keine Änderung eines Typs liefern, den dessen Protokoll nicht kennt, und MUST davor anhalten; ist davor nichts zu liefern oder registriert sich ein solcher Client bei einem Konto mit solchen Änderungen, antwortet er mit `upgrade_required`. Für `TrainingSchedule` gilt `SyncProtocol.TrainingBreaksVersion`.

#### Scenario: Alte App nach dem ersten Wasser

- **GIVEN** ein Gerät des Kontos hat Wasser erfasst und ein zweites Gerät hat eine App mit Protokoll 3
- **WHEN** das zweite Gerät synchronisiert
- **THEN** antwortet die Registrierung mit `upgrade_required`, die App zeigt „Aktualisiere die App, um die Synchronisierung fortzusetzen.“ und behält ihre offenen Änderungen

#### Scenario: Pull ohne Protokollangabe

- **GIVEN** der Feed enthält eine Check-in-Änderung und danach eine Wasser-Änderung
- **WHEN** ein Client ohne `protocolVersion` abruft
- **THEN** erhält er die Check-in-Änderung mit Protokoll 3 in der Antwort, und der nächste Abruf ab diesem Cursor endet mit `upgrade_required`

#### Scenario: Neue App

- **GIVEN** derselbe Feed
- **WHEN** eine App mit Protokoll 4 abruft
- **THEN** erhält sie beide Änderungen und die Antwort meldet Protokoll 4

#### Scenario: App mit Protokoll 7 nach dem ersten Profil

- **GIVEN** ein Gerät des Kontos mit Protokoll 8 hat das Profil gespeichert
- **WHEN** eine App mit Protokoll 7 desselben Kontos abruft oder sich registriert
- **THEN** antworten Pull und Registrierung mit `upgrade_required`, und eine App mit Protokoll 8 erhält das Profil

#### Scenario: App mit Protokoll 8 nach einer Cardio-Einheit

- **GIVEN** ein Gerät des Kontos mit Protokoll 9 hat eine Laufeinheit gespeichert
- **WHEN** eine App mit Protokoll 8 desselben Kontos abruft, sich registriert oder eine Cardio-Einheit sendet
- **THEN** antworten Pull, Registrierung und Push mit `upgrade_required`, und eine App mit Protokoll 9 erhält die Einheit

#### Scenario: App mit Protokoll 9 nach Tagesaktivität

- **GIVEN** ein Gerät des Kontos mit Protokoll 10 hat Tagesaktivität aus Apple Health gespeichert
- **WHEN** eine App mit Protokoll 9 desselben Kontos abruft oder sich registriert
- **THEN** antworten Pull und Registrierung mit `upgrade_required`, und eine App mit Protokoll 10 erhält die Tage

#### Scenario: App mit Protokoll 10 nach einer Rhythmusänderung

- **GIVEN** ein Gerät des Kontos mit Protokoll `SyncProtocol.TrainingBreaksVersion` hat den Rhythmus gespeichert
- **WHEN** eine App mit Protokoll 10 desselben Kontos abruft, sich registriert oder einen Rhythmus sendet
- **THEN** antworten Pull, Registrierung und Push mit `upgrade_required`, und eine App mit Protokoll `SyncProtocol.TrainingBreaksVersion` erhält den Rhythmus

### Requirement: Rhythmus mit Reihenfolge im Sync

Der Rhythmus SHALL den Modus Reihenfolge mit Plan „als Nächstes“, dessen Festlegungszeitpunkt und Wochenziel tragen; sein Mindestprotokoll nennt „Pausen und frühere Wochenziele im Sync“. Beim Zusammenführen fremder Änderungen MUST Plan „als Nächstes“ samt Festlegungszeitpunkt wie die Slots als ein Wert gelten, ebenso das Wochenziel.

#### Scenario: Offline übersprungen
- **GIVEN** das Gerät ist offline und in der Reihenfolge A, B, C ist B als Nächstes dran
- **WHEN** der Nutzer überspringt und sich danach wieder verbindet
- **THEN** hat der Server C als Plan „als Nächstes“ mit dem Zeitpunkt des Überspringens

#### Scenario: Beide Seiten legen fest
- **GIVEN** das Telefon hat offline C als Nächstes festgelegt, und der Assistent hat danach A festgelegt
- **WHEN** das Telefon synchronisiert
- **THEN** erscheint der Rhythmus in der Konfliktliste
