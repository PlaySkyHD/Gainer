## ADDED Requirements

### Requirement: Energie je Einheit in Protokoll 15

Trainings und Cardio-Einheiten MUST Protokoll 15 verlangen, weil sie `energyKcal`, `energyMethod` und `energyAlgorithm` tragen. Pull, Registrierung und Push einer App mit älterem Protokoll für ein Konto mit diesen Ressourcen MUST mit `upgrade_required` enden, ohne dass Änderungen verloren gehen. Einheiten ohne die neuen Felder MUST gültig bleiben.

#### Scenario: App mit Protokoll 14
- **GIVEN** ein Konto mit Cardio-Einheiten und eine App mit Protokoll 14
- **WHEN** sie abruft oder eine Cardio-Änderung sendet
- **THEN** antwortet der Server mit `upgrade_required`, und die Änderung bleibt in der Outbox

#### Scenario: Energie im Sync
- **GIVEN** ein auf dem iPhone beendetes Krafttraining mit 200 kcal Methode `met`
- **WHEN** die App synchronisiert und ein zweites Gerät abruft
- **THEN** hat das zweite Gerät dieselbe Energie, Methode und denselben Algorithmus

### Requirement: Energie im Sync prüfen

Der Server MUST Bereich (0–20 000), Methode und das gemeinsame Setzen von Energie und Methode prüfen und gültige Client-Werte unverändert übernehmen. Energie ohne Methode MUST die Migrationsregel erhalten. Die Migration MUST vorhandener Cardio-Energie `imported` bei Quelle `healthKit`, sonst `manual` geben; Einheiten ohne Energie bleiben leer.

#### Scenario: Ungültige Energie
- **GIVEN** eine App sendet eine Methode `guess`, 25 000 kcal oder eine Methode ohne Energie
- **WHEN** der Server die Änderung prüft
- **THEN** lehnt er sie mit einem Validierungsfehler ab

#### Scenario: Vorhandene Cardio-Energie
- **GIVEN** vor der Migration eine importierte Einheit mit 412 kcal und eine Gainer-Einheit mit 300 kcal von Hand
- **WHEN** die Migration läuft
- **THEN** hat die erste Methode `imported` und die zweite `manual`
