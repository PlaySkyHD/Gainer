## ADDED Requirements

### Requirement: Puls im Krafttraining in Protokoll 13

Trainings MUST Protokoll 13 verlangen, weil Training und Satz die Pulsreihe, ihre Quelle und die Satzzeit tragen. Pull, Registrierung und Push einer App mit älterem Protokoll für ein Konto mit Trainings MUST mit `upgrade_required` enden, ohne dass die App die Ressource erhält oder offene Änderungen verliert. Trainings ohne die neuen Felder MUST gültig bleiben. Speichert eine App ein Training ohne Pulsangaben, MUST der Server die gespeicherte Reihe behalten.

#### Scenario: App mit Protokoll 12 nach dem Update des Servers
- **GIVEN** ein Konto mit Trainings und eine App mit Protokoll 12
- **WHEN** sie abruft, sich registriert oder eine Trainingsänderung sendet
- **THEN** antwortet der Server mit `upgrade_required`, und die Änderung bleibt in der Outbox der App

#### Scenario: Altes Training ohne Puls
- **GIVEN** ein vor dem Update gespeichertes Training ohne Pulsreihe und ohne Satzzeiten
- **WHEN** eine App mit Protokoll 13 es abruft und unverändert speichert
- **THEN** nimmt der Server es an, und es bleibt ohne Pulsreihe und Satzzeiten

#### Scenario: Pulsreihe und Satzzeit im Sync
- **GIVEN** ein auf dem iPhone beendetes Training mit Pulsreihe, Quelle und Satzzeiten
- **WHEN** die App synchronisiert und ein zweites Gerät abruft
- **THEN** hat das zweite Gerät dieselbe Reihe, dieselbe Quelle und dieselben Satzzeiten

#### Scenario: Ungültige Pulsreihe
- **GIVEN** eine App sendet ein Training mit Intervall 0, einem Pulswert von 300 oder mehr Pulswerten, als 24 Stunden im Intervall ergeben
- **WHEN** der Server die Änderung prüft
- **THEN** lehnt er sie mit einem Validierungsfehler ab und speichert nichts
