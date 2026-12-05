## ADDED Requirements

### Requirement: Betreiber löscht deaktivierte Konten

`DELETE /api/v1/account-operator/accounts/{id}` SHALL ein deaktiviertes fremdes Konto mit allen seinen Daten in einer Transaktion löschen und `204` liefern. Ein aktives oder ausstehendes Konto MUST mit `409 account_not_deactivated`, das eigene Konto mit `409 operator_self_deletion`, eine unbekannte ID mit `404` abgelehnt werden. Die Antwort MUST NOT Fitnessdaten oder Fehlertexte enthalten; ein Log-Eintrag nennt nur Konto-GUID und Zeitpunkt.

#### Scenario: Deaktiviertes Konto gelöscht
- **GIVEN** ein Admin und zwei Konten mit Daten in jeder nutzerbezogenen Tabelle, eines davon deaktiviert
- **WHEN** der Admin das deaktivierte Konto löscht
- **THEN** antwortet die API mit 204, keine Tabelle enthält mehr eine Zeile mit dessen ID außer den Sitzungsmarkern, und die Daten des zweiten Kontos sind unverändert

#### Scenario: Aktives Konto
- **GIVEN** ein aktives oder ein ausstehendes Konto
- **WHEN** ein Admin es löschen will
- **THEN** antwortet die API mit 409 und Code `account_not_deactivated`, und das Konto bleibt bestehen

#### Scenario: Eigenes Konto
- **WHEN** ein Admin sein eigenes Konto löschen will
- **THEN** antwortet die API mit 409 und Code `operator_self_deletion`

#### Scenario: Kein Admin
- **GIVEN** ein angemeldetes Konto ohne Admin-Rolle
- **WHEN** es ein deaktiviertes Konto löschen will
- **THEN** antwortet die API mit 403, und das Konto bleibt bestehen

### Requirement: Löschung deckt jede nutzerbezogene Tabelle ab

Jeder EF-Entitätstyp mit Nutzerbezug (Spalte `UserId`, `AccountId` oder `OwnerUserId` oder Fremdschlüssel auf den Nutzer) MUST einen Schritt im Löschdienst haben. Ein Wächtertest SHALL fehlschlagen, sobald ein solcher Typ keinen Schritt hat. Einzige erlaubte Reste sind die Sitzungsmarker gelöschter Konten.

#### Scenario: Neue Tabelle ohne Löschschritt
- **GIVEN** ein neuer Entitätstyp mit Spalte `UserId`
- **WHEN** der Löschdienst keinen Schritt für ihn hat
- **THEN** schlägt der Wächtertest fehl und nennt den Typ

### Requirement: Strava beim Löschen abmelden

Vor dem Löschen SHALL der Dienst eine bestehende Strava-Verbindung des Kontos mit dem bestehenden Timeout und der bestehenden Wiederholung abmelden. Scheitert das, MUST die Löschung trotzdem erfolgen, und das Log MUST einen Hinweis ohne Token enthalten.

#### Scenario: Strava nicht erreichbar
- **GIVEN** ein deaktiviertes Konto mit Strava-Verbindung und ein Strava-Client, der mit einem Fehler antwortet
- **WHEN** ein Admin das Konto löscht
- **THEN** antwortet die API mit 204, und die Strava-Verbindung ist gelöscht

#### Scenario: Strava erreichbar
- **GIVEN** ein deaktiviertes Konto mit Strava-Verbindung
- **WHEN** ein Admin das Konto löscht
- **THEN** ruft der Dienst die Strava-Abmeldung genau einmal auf

### Requirement: Refresh nennt gesperrte und gelöschte Konten

`POST /api/v1/auth/refresh` SHALL für den Token einer App-Sitzung eines gelöschten Kontos `401 account_deleted` und für eine widerrufene App-Sitzung eines deaktivierten Kontos `401 account_deactivated` liefern, jeweils bis 90 Tage nach dem Widerruf. Der Grund MUST aus dem Kontostand der Sitzung stammen. Löschen und Deaktivieren MUST App-Sitzungen als widerrufen markieren; für gelöschte Konten bleiben nur Sitzungs-ID, Token-Hashes, Konto-GUID und Zeitpunkt.

#### Scenario: Gesperrtes Konto
- **GIVEN** ein Konto mit einer App-Sitzung wird deaktiviert
- **WHEN** die App den Refresh-Token einlöst
- **THEN** antwortet die API mit 401 und Code `account_deactivated`

#### Scenario: Gelöschtes Konto
- **GIVEN** das deaktivierte Konto wird danach gelöscht
- **WHEN** die App denselben Refresh-Token einlöst
- **THEN** antwortet die API mit 401 und Code `account_deleted`

#### Scenario: Nach 90 Tagen
- **GIVEN** ein Konto wurde vor 90 Tagen und 1 Sekunde gelöscht
- **WHEN** ein Gerät seinen alten Refresh-Token einlöst
- **THEN** antwortet die API mit 401 und Code `invalid_refresh_token`

#### Scenario: Reaktiviertes Konto
- **GIVEN** ein deaktiviertes Konto wird wieder aktiviert
- **WHEN** die App ihren alten Refresh-Token einlöst
- **THEN** antwortet die API mit 401 und Code `invalid_refresh_token`

### Requirement: Kontosignale werden täglich bereinigt

Die API SHALL einmal täglich Marker gelöschter Konten und widerrufene Sitzungen entfernen, deren Löschung oder Widerruf länger als 90 Tage zurückliegt, unabhängig davon, ob ein Admin Konten ändert. Ein fehlgeschlagener Lauf MUST protokolliert und beim nächsten Lauf wiederholt werden.

#### Scenario: Reste verschwinden
- **GIVEN** ein Marker eines vor 91 Tagen gelöschten Kontos und kein Admin ändert seitdem ein Konto
- **WHEN** die tägliche Bereinigung läuft
- **THEN** ist der Marker entfernt, jüngere Marker bleiben

### Requirement: App reagiert auf gesperrte und gelöschte Konten

Bei `401 account_deleted` SHALL die App das Konto schließen, dessen lokale Datenbank und Checkpoint löschen und die Anmeldung mit „Dieses Konto wurde gelöscht. Die Daten auf diesem Gerät wurden entfernt.“ zeigen. Bei `401 account_deactivated` SHALL sie das Konto schließen, den Checkpoint behalten, „Dieses Konto ist gesperrt.“ zeigen und den Refresh bei jedem Start erneut versuchen. Andere Konten MUST unberührt bleiben.

#### Scenario: Gelöschtes Konto auf dem Gerät
- **GIVEN** auf dem Gerät liegen lokale Daten von zwei Konten, eines davon ist angemeldet und wurde gelöscht
- **WHEN** die App den Refresh-Token einlöst und `account_deleted` erhält
- **THEN** ist die lokale Datenbank dieses Kontos entfernt, die des anderen Kontos bleibt, und die Anmeldung zeigt den Hinweis zur Löschung

#### Scenario: Gesperrtes Konto beim Start
- **GIVEN** das angemeldete Konto wurde deaktiviert
- **WHEN** die App startet und `account_deactivated` erhält
- **THEN** zeigt die Anmeldung „Dieses Konto ist gesperrt.“, der Checkpoint bleibt, und der nächste Start löst den Refresh erneut aus

### Requirement: Löschen in der Kontoverwaltung

Die Kontoverwaltung SHALL nur für deaktivierte fremde Konten die rote Aktion „Endgültig löschen …“ anbieten. Sie MUST erst nach der Rückfrage „Konto endgültig löschen?“ mit E-Mail, Hinweis auf 12 Monate Sicherungen sowie „Löschen“ (rot) und „Abbrechen“ löschen. Während des Löschens SHALL die Zeile Fortschritt zeigen und gesperrt sein; Erfolg entfernt sie mit „Konto gelöscht“, ein Fehler zeigt „Erneut versuchen“, offline „Online erforderlich“.

#### Scenario: Nur deaktivierte fremde Konten
- **GIVEN** ein Admin sieht ein aktives, ein ausstehendes, ein deaktiviertes und sein eigenes Konto
- **WHEN** die Kontoverwaltung lädt
- **THEN** hat nur das deaktivierte fremde Konto die Aktion „Endgültig löschen …“

#### Scenario: Löschen bestätigt
- **GIVEN** ein deaktiviertes fremdes Konto
- **WHEN** der Admin „Endgültig löschen …“ und dann „Löschen“ tippt
- **THEN** verschwindet die Zeile und die App bestätigt „Konto gelöscht“; „Abbrechen“ lässt das Konto bestehen

#### Scenario: Fehler beim Löschen
- **GIVEN** der Server antwortet mit einem Fehler
- **WHEN** der Admin das Löschen bestätigt
- **THEN** bleibt die Zeile mit einer Meldung und „Erneut versuchen“, und bei Textgröße 2 läuft nichts über

## MODIFIED Requirements

### Requirement: Begrenzte Betreiberfunktionen

Das System MUST Admin-Funktionen auf Konten, Einladungen, Kontostatus, das Löschen deaktivierter Konten und die Admin-Rolle begrenzen und SHALL keine Anwendungsansicht, API, Export- oder Impersonation-Funktion zum Lesen fremder Fitnessdaten anbieten. Admin-Endpunkte MUST ein App-Token verlangen; verbundene Assistenten (Connector-Tokens) erhalten keinen Zugriff, und der MCP-Server bietet kein Werkzeug für die Kontoverwaltung an.

#### Scenario: Betreiber verwaltet ein Konto

- **GIVEN** ein Admin ist für die Kontoverwaltung authentifiziert
- **WHEN** er ein Konto einlädt, deaktiviert, reaktiviert, löscht, zum Admin macht oder ihm die Admin-Rolle entzieht
- **THEN** kann er die notwendigen Identitätsdaten verwalten, ohne Fitnessdaten des Kontos zu erhalten

#### Scenario: Betreiber fordert fremde Fitnessdaten an

- **GIVEN** ein Admin oder der Betreiber besitzt ein eigenes Nutzerkonto und der Betreiber technische Administrationsrechte außerhalb der Anwendung
- **WHEN** er über die Anwendung Fitnessdaten eines anderen Nutzers anfordert
- **THEN** gelten dieselben Isolationsregeln wie für jeden Nutzer und es werden keine fremden Fitnessdaten ausgegeben

#### Scenario: Assistent ruft die Kontoverwaltung auf

- **GIVEN** ein verbundener Assistent besitzt ein Connector-Token eines Admins
- **WHEN** er `GET /api/v1/account-operator/accounts` aufruft
- **THEN** antwortet die API mit 401 und gibt keine Kontodaten aus

### Requirement: App hält die Session selbstständig

Die App SHALL den Access-Token vor Ablauf und nach einem 401 genau einmal erneuern, parallele Requests mit einem Refresh bedienen und nach jeder Rotation den Keychain-Checkpoint mit dem neuen Token überschreiben. Der Checkpoint MUST NOT Passwort oder Access-Token enthalten. Checkpoints der Version 1 MUST verworfen werden. Lehnt der Server den Refresh ohne Kontosignal ab, SHALL die App das Konto schließen, den Checkpoint löschen und die Anmeldung mit Hinweis auf erhaltene lokale Daten zeigen.

#### Scenario: Neustart
- **GIVEN** die App wurde beendet und hat nur den Refresh-Token im Keychain
- **WHEN** sie neu startet
- **THEN** erneuert sie die Tokens, öffnet das Konto online und speichert den neuen Refresh-Token

#### Scenario: Paralleler Ablauf
- **GIVEN** der Access-Token läuft in weniger als 30 Sekunden ab
- **WHEN** zwei Requests gleichzeitig starten
- **THEN** sendet die App genau einen Refresh und beide Requests mit dem neuen Access-Token

#### Scenario: Session widerrufen
- **GIVEN** die Session wurde serverseitig widerrufen
- **WHEN** die App den Refresh-Token einlöst
- **THEN** zeigt sie die Anmeldung mit „Deine Anmeldung ist abgelaufen …“ und der Checkpoint ist gelöscht

#### Scenario: Update von einem Cookie-Build
- **GIVEN** im Keychain liegt ein Checkpoint der Version 1
- **WHEN** die neue App startet
- **THEN** verwirft sie ihn und zeigt die Anmeldung
