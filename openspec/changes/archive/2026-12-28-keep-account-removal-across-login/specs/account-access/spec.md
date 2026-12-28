## MODIFIED Requirements

### Requirement: App reagiert auf gesperrte und gelöschte Konten

Bei `401 account_deleted` SHALL die App das Konto schließen, dessen lokale Datenbank, Fortschrittsfotos und Checkpoint löschen und die Anmeldung mit „Dieses Konto wurde gelöscht. Die Daten auf diesem Gerät wurden entfernt.“ zeigen. Bei `401 account_deactivated` SHALL sie das Konto schließen, den Checkpoint behalten, „Dieses Konto ist gesperrt.“ zeigen und den Refresh bei jedem Start erneut versuchen. Andere Konten MUST unberührt bleiben.

#### Scenario: Gelöschtes Konto auf dem Gerät
- **GIVEN** auf dem Gerät liegen lokale Daten von zwei Konten, eines davon ist angemeldet und wurde gelöscht
- **WHEN** die App den Refresh-Token einlöst und `account_deleted` erhält
- **THEN** ist die lokale Datenbank dieses Kontos entfernt, die des anderen Kontos bleibt, und die Anmeldung zeigt den Hinweis zur Löschung

#### Scenario: Gesperrtes Konto beim Start
- **GIVEN** das angemeldete Konto wurde deaktiviert
- **WHEN** die App startet und `account_deactivated` erhält
- **THEN** zeigt die Anmeldung „Dieses Konto ist gesperrt.“, der Checkpoint bleibt, und der nächste Start löst den Refresh erneut aus

#### Scenario: Fotos eines gelöschten Kontos
- **GIVEN** zwei Konten haben Fortschrittsfotos auf dem Gerät, und das angemeldete wurde gelöscht
- **WHEN** die App `account_deleted` erhält und sich der Fotoordner nicht entfernen lässt
- **THEN** bleibt der Checkpoint, die Fotos des anderen Kontos bleiben, und der nächste Start mit Verbindung versucht es erneut

## ADDED Requirements

### Requirement: Löschauftrag übersteht eine Anmeldung

Scheitert das Entfernen der Daten eines gelöschten Kontos, SHALL der Auftrag dafür jede Anmeldung, Passkey-Anmeldung und Einladungsannahme überstehen, auch wenn die Installationsdatenbank ihn nicht speichert. Eine Anmeldung MUST dabei möglich bleiben. Gehört der Checkpoint dem vorgemerkten Konto, MUST der Start zuerst den Server fragen; bestätigt er das Konto, bleiben dessen Daten. Daten anderer Konten MUST bleiben.

#### Scenario: Gescheiterte Anmeldung
- **GIVEN** das Entfernen der Daten von Konto A und das Speichern des Auftrags in der Installationsdatenbank sind gescheitert
- **WHEN** eine Anmeldung am falschen Passwort scheitert und die App danach fehlerfrei startet
- **THEN** sind die Daten von A entfernt

#### Scenario: Kontowechsel
- **GIVEN** das Entfernen der Daten von Konto A und das Speichern des Auftrags in der Installationsdatenbank sind gescheitert
- **WHEN** sich Konto B per Passwort, Passkey oder angenommener Einladung anmeldet und die App danach fehlerfrei startet
- **THEN** sind die Daten von A entfernt, und die von B bleiben

#### Scenario: Wieder bestätigtes Konto
- **GIVEN** Konto A ist vorgemerkt, der Checkpoint gehört A, und der Auftrag ließ sich bei der Anmeldung nicht entfernen
- **WHEN** die App startet und der Server A bestätigt
- **THEN** öffnet A mit seinen Daten

#### Scenario: Start ohne Verbindung
- **GIVEN** Konto A ist vorgemerkt, und der Checkpoint gehört A
- **WHEN** die App ohne Verbindung startet
- **THEN** bleibt A geschlossen, und die Anmeldung zeigt „Dieses Konto wurde gelöscht.“
