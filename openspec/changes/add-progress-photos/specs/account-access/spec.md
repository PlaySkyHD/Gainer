## ADDED Requirements

### Requirement: Fortschrittsfotos je Konto

Fortschrittsfotos SHALL nur im geöffneten Konto erscheinen, das sie angelegt hat. Abmelden, Kontowechsel und Sperre MUST offene Fotoansichten schließen, den Bildspeicher leeren und ein noch laufendes Hinzufügen verwerfen oder abschließen, bevor das Konto geschlossen ist. Die Dateien bleiben wie die lokale Datenbank auf dem Gerät und sind nach erneuter Anmeldung mit demselben Konto wieder da.

#### Scenario: Kontowechsel
- **GIVEN** Konto A hat Fortschrittsfotos und meldet sich ab
- **WHEN** sich Konto B auf demselben iPhone anmeldet
- **THEN** sieht B keine Fotos, und nach erneuter Anmeldung sieht A die eigenen wieder

#### Scenario: Konto endet während der Aufnahme
- **GIVEN** die Kamera ist geöffnet
- **WHEN** der Server das Konto als gelöscht meldet und der Nutzer danach auslöst
- **THEN** wird kein Foto gespeichert

## MODIFIED Requirements

### Requirement: Datenexport in der App

Die App SHALL den Export unter „Mehr“ anbieten und als Datei über das iOS-Teilen-Sheet weitergeben. Sie SHALL ihn nur mit Verbindung anbieten und auf noch nicht gesendete Änderungen hinweisen und sagen, dass Fortschrittsfotos nicht enthalten sind.

#### Scenario: Ohne Verbindung

- **GIVEN** die App ist offline
- **WHEN** der Nutzer den Export-Screen öffnet
- **THEN** ist „Export erstellen“ deaktiviert und der Screen nennt den Grund

#### Scenario: Noch nicht gesendete Änderungen

- **GIVEN** das Gerät hat Änderungen, die noch nicht beim Server sind
- **WHEN** der Nutzer den Export-Screen öffnet
- **THEN** weist der Screen darauf hin, dass diese Änderungen im Export fehlen

#### Scenario: Zu viele Exporte

- **GIVEN** ein Nutzer hat das Export-Limit im aktuellen Zeitfenster ausgeschöpft
- **WHEN** er erneut exportiert
- **THEN** antwortet der Server mit `429` und die App zeigt einen Hinweis zum späteren Versuch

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
- **THEN** bleibt der Checkpoint, der nächste Start versucht es erneut, und die Fotos des anderen Kontos bleiben
