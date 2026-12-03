## MODIFIED Requirements

### Requirement: Geschlossene Kontobereitstellung

Das System SHALL neue Konten ausschließlich durch eine Einladung eines Admins oder die Einrichtung des Betreibers per Server-Befehl bereitstellen. Eine öffentliche Selbstregistrierung MUST deaktiviert sein. Eine Einladung MUST ein Konto ohne Admin-Rolle anlegen; Admin wird ein Konto erst nach Annahme über die eigene Aktion „Admin vergeben“.

#### Scenario: Eingeladenes Konto aktivieren

- **GIVEN** ein Admin hat für eine Person ein inaktives Konto mit einer gültigen Einladung angelegt
- **WHEN** die Person die Einladung verwendet und gültige Zugangsdaten festlegt
- **THEN** wird ausschließlich dieses Konto aktiviert und die Einladung kann nicht erneut verwendet werden

#### Scenario: Öffentliche Registrierung verhindern

- **GIVEN** eine nicht authentifizierte Person besitzt keine gültige Einladung
- **WHEN** sie über UI oder API versucht, ein Konto anzulegen
- **THEN** wird kein Konto erstellt und die Antwort gibt keine Informationen über bestehende Konten preis

#### Scenario: Eingeladenes Konto ohne Admin-Rolle

- **GIVEN** ein Admin lädt eine neue E-Mail-Adresse ein
- **WHEN** die Person die Einladung annimmt
- **THEN** ist das Konto aktiv, aber kein Admin, und `GET /api/v1/auth/session` liefert `isAccountOperator: false`

### Requirement: Begrenzte Betreiberfunktionen

Das System MUST Admin-Funktionen auf Konten, Einladungen, Kontostatus und die Admin-Rolle begrenzen und SHALL keine Anwendungsansicht, API, Export- oder Impersonation-Funktion zum Lesen fremder Fitnessdaten anbieten. Admin-Endpunkte MUST ein App-Token verlangen; verbundene Assistenten (Connector-Tokens) erhalten keinen Zugriff, und der MCP-Server bietet kein Werkzeug für die Kontoverwaltung an.

#### Scenario: Betreiber verwaltet ein Konto

- **GIVEN** ein Admin ist für die Kontoverwaltung authentifiziert
- **WHEN** er ein Konto einlädt, deaktiviert, reaktiviert, zum Admin macht oder ihm die Admin-Rolle entzieht
- **THEN** kann er die notwendigen Identitätsdaten verwalten, ohne Fitnessdaten des Kontos zu erhalten

#### Scenario: Betreiber fordert fremde Fitnessdaten an

- **GIVEN** ein Admin oder der Betreiber besitzt ein eigenes Nutzerkonto und der Betreiber technische Administrationsrechte außerhalb der Anwendung
- **WHEN** er über die Anwendung Fitnessdaten eines anderen Nutzers anfordert
- **THEN** gelten dieselben Isolationsregeln wie für jeden Nutzer und es werden keine fremden Fitnessdaten ausgegeben

#### Scenario: Assistent ruft die Kontoverwaltung auf

- **GIVEN** ein verbundener Assistent besitzt ein Connector-Token eines Admins
- **WHEN** er `GET /api/v1/account-operator/accounts` aufruft
- **THEN** antwortet die API mit 401 und gibt keine Kontodaten aus

### Requirement: Domain-Bindung

Der Edge-Container SHALL unter `/.well-known/apple-app-site-association` JSON mit `webcredentials.apps = ["Q7GTYQ282F.xyz.markfort.gainer"]` und `applinks.details` mit `appIDs = ["Q7GTYQ282F.xyz.markfort.gainer"]` und der Komponente `{"/": "/accept-invitation"}` ausliefern. Die App MUST die Entitlements `webcredentials:gainer.markfort.xyz` und `applinks:gainer.markfort.xyz` tragen, und der signierte Build MUST abbrechen, wenn das Provisioning-Profil Associated Domains nicht enthält.

#### Scenario: Apple fragt die Domain ab
- **GIVEN** der Edge-Container läuft und die App ist für `gainer.markfort.xyz` eingerichtet
- **WHEN** `GET https://gainer.markfort.xyz/.well-known/apple-app-site-association` eintrifft
- **THEN** antwortet der Edge mit 200, `Content-Type: application/json` und der App-ID

#### Scenario: Einladungspfad als Universal Link
- **GIVEN** der Edge-Container läuft
- **WHEN** `GET /.well-known/apple-app-site-association` eintrifft
- **THEN** nennt `applinks` die App-ID mit genau dem Pfad `/accept-invitation`, und `webcredentials` bleibt unverändert

## ADDED Requirements

### Requirement: Betreiberrolle nur per Server-Einrichtung

Das System SHALL die Rolle des Betreibers (`AccountOwner`) von der Admin-Rolle (`AccountOperator`) trennen. Nur der Server-Befehl `--provision-account-operator` MUST die Betreiberrolle vergeben; er vergibt beide Rollen. Keine API und keine App-Funktion DARF die Betreiberrolle vergeben, entziehen oder anzeigen. Ein Konto, das vor dieser Trennung `AccountOperator` war, MUST durch die Datenbankmigration zusätzlich `AccountOwner` erhalten.

#### Scenario: Bestehender Betreiber nach dem Update
- **GIVEN** eine Datenbank, in der genau ein Konto die Rolle `AccountOperator` hat und es noch keine Rolle `AccountOwner` gibt
- **WHEN** die Migration `AddAccountOwnerRole` läuft
- **THEN** hat dieses Konto beide Rollen und kein anderes Konto erhält `AccountOwner`

#### Scenario: Erste Einrichtung
- **GIVEN** eine leere Identity-Datenbank und ein gültiges Einrichtungs-Secret
- **WHEN** `--provision-account-operator` läuft
- **THEN** entsteht ein aktives Konto mit den Rollen `AccountOwner` und `AccountOperator`, und ein zweiter Lauf ändert nichts

#### Scenario: Beförderter Admin ist kein Betreiber
- **GIVEN** ein Admin hat ein anderes Konto zum Admin gemacht
- **WHEN** die Rollen dieses Kontos geprüft werden
- **THEN** hat es `AccountOperator`, aber nicht `AccountOwner`

### Requirement: Mehrere Admins

Ein Admin SHALL über `PUT /api/v1/account-operator/accounts/{accountId}/role` einem aktiven Konto (Einladung angenommen, nicht deaktiviert) die Admin-Rolle geben oder entziehen. Für ausstehende oder deaktivierte Konten MUST die API mit 409 `account_not_active` antworten. Entziehen in der App MUST erst nach einer roten Rückfrage erfolgen.

#### Scenario: Aktives Konto zum Admin machen
- **GIVEN** Admin A und ein aktives Konto B ohne Admin-Rolle
- **WHEN** A für B `{"isAccountOperator": true}` sendet
- **THEN** antwortet die API mit 204, und B kann sofort die Kontoliste abrufen

#### Scenario: Ausstehendes Konto
- **GIVEN** ein eingeladenes Konto, das die Einladung noch nicht angenommen hat
- **WHEN** ein Admin es zum Admin machen will
- **THEN** antwortet die API mit 409 `account_not_active` und das Konto bleibt ohne Rolle

#### Scenario: Adminrechte entziehen
- **GIVEN** die aktiven Admins A und B
- **WHEN** A in der Kontoverwaltung bei B „Adminrechte entziehen“ wählt und die rote Rückfrage bestätigt
- **THEN** antwortet die API mit 204, B ist kein Admin mehr und die Liste zeigt B als „Aktiv“ ohne „Admin“

### Requirement: Mindestens ein aktiver Admin

Entziehen der Admin-Rolle und Deaktivieren MUST mit 409 `last_account_operator` scheitern, wenn danach kein aktiver Admin bliebe. Die Prüfung MUST in derselben Transaktion wie die Änderung unter einer Sperre laufen. Ein Admin DARF seine eigene Rolle abgeben, solange ein anderer aktiver Admin bleibt; sein eigenes Konto deaktivieren DARF er nicht (`operator_self_deactivation`).

#### Scenario: Letzter Admin gibt seine Rechte ab
- **GIVEN** A ist der einzige aktive Admin
- **WHEN** A sich selbst die Admin-Rolle entziehen will
- **THEN** antwortet die API mit 409 `last_account_operator` und A bleibt Admin

#### Scenario: Eigene Rechte abgeben
- **GIVEN** die aktiven Admins A und B
- **WHEN** A sich selbst die Admin-Rolle entzieht
- **THEN** antwortet die API mit 204, A ist kein Admin mehr und B bleibt Admin

#### Scenario: Gleichzeitige gegenseitige Herabstufung
- **GIVEN** A und B sind die einzigen aktiven Admins
- **WHEN** A die Rolle von B und B gleichzeitig die Rolle von A entzieht
- **THEN** gelingt genau eine der beiden Änderungen, die andere endet mit 409 `last_account_operator`, und genau ein aktiver Admin bleibt

#### Scenario: Deaktivierter Admin zählt nicht
- **GIVEN** Admin A ist aktiv, Admin B ist deaktiviert
- **WHEN** A sich selbst die Admin-Rolle entziehen will
- **THEN** antwortet die API mit 409 `last_account_operator`

### Requirement: Rollenänderung wirkt sofort

Admin-Endpunkte MUST bei jedem Request in der Datenbank prüfen, ob das Konto der Session aktiv ist und die Admin-Rolle hat; ein Rollen-Claim im Access-Token DARF dafür nicht maßgeblich sein. Die App SHALL die Session beim Zurückkehren in den Vordergrund, nach einer eigenen Rollenänderung und nach einer 403-Antwort eines Admin-Endpunkts neu laden und die Kontoverwaltung danach zeigen oder verbergen, ohne das Konto neu zu öffnen.

#### Scenario: Entzogene Rolle mit gültigem Token
- **GIVEN** B war Admin und besitzt noch ein gültiges Access-Token aus dieser Zeit
- **WHEN** A B die Admin-Rolle entzieht und B danach die Kontoliste abruft
- **THEN** antwortet die API mit 403

#### Scenario: Neuer Admin sieht die Kontoverwaltung
- **GIVEN** B ist in der App angemeldet und kein Admin
- **WHEN** A B zum Admin macht und B die App wieder in den Vordergrund holt
- **THEN** zeigt „Mehr“ die Zeile „Kontoverwaltung“, ohne dass B sich neu anmeldet

### Requirement: Kontoliste mit Rolle und Status

Die Kontoliste SHALL je Konto ID, E-Mail, Aktivstatus, `isAccountOperator` und `status` (`active`, `pending`, `deactivated`) liefern und keine Fitnessdaten. Die App MUST Rolle und Status je Zeile anzeigen und für ausstehende Konten keinen Aktiv-Schalter anbieten.

#### Scenario: Liste mit allen Zuständen
- **GIVEN** ein Admin, ein aktives Konto, ein ausstehendes und ein deaktiviertes Konto
- **WHEN** der Admin die Kontoliste abruft
- **THEN** enthält jede Zeile die passende Rolle und den passenden Status, und keine Zeile enthält Fitnessdaten

### Requirement: Einladungslink öffnet die App

Der Einladungslink MUST das Token im Fragment tragen (`https://<Domain>/accept-invitation#token=<Token>`). Tippt die Person ihn auf einem iPhone mit App an, SHALL die App beim Kalt- wie beim Warmstart „Einladung annehmen“ mit eingefülltem Token öffnen, ohne ohne Passwort anzunehmen. Die App MUST nur `https`-Links mit dem API-Host oder die reine Pfadform annehmen; die Query-Form `?token=` und eingefügte Codes MUST weiter funktionieren.

#### Scenario: Link bei geschlossener App
- **GIVEN** niemand ist in der App angemeldet und die App ist beendet
- **WHEN** die Person den Einladungslink in Nachrichten antippt
- **THEN** startet die App mit „Einladung annehmen“, das Token ist eingefüllt und der Cursor wartet auf das neue Passwort

#### Scenario: Link bei laufender App
- **GIVEN** die App zeigt die Anmeldung
- **WHEN** ein Einladungslink eintrifft
- **THEN** wechselt sie zu „Einladung annehmen“ mit eingefülltem Token, ohne das Token zu protokollieren

#### Scenario: Link ohne App
- **GIVEN** auf dem Gerät ist Gainer nicht installiert
- **WHEN** die Person den Einladungslink öffnet
- **THEN** zeigt der Browser den Hinweis, den Link auf dem iPhone mit installierter Gainer-App (TestFlight) zu öffnen, und der Server hat kein Token erhalten

#### Scenario: Fremder Host
- **GIVEN** ein Link `https://attacker.example/accept-invitation#token=abc`
- **WHEN** er die App erreicht
- **THEN** öffnet die App keine Einladung

### Requirement: Einladungslink bei angemeldetem Konto

Ist beim Eintreffen eines Einladungslinks ein Konto angemeldet, MUST die App fragen, ob sie dieses Konto auf dem Gerät abmelden soll, und DARF nie still das Konto wechseln. Erst „Abmelden“ meldet ab und öffnet die Einladung; die lokalen Einträge des abgemeldeten Kontos bleiben getrennt gespeichert. „Abbrechen“ verwirft den Link.

#### Scenario: Abmelden für die Einladung
- **GIVEN** Nutzer A ist angemeldet
- **WHEN** ein Einladungslink eintrifft und A „Abmelden“ bestätigt
- **THEN** meldet die App A ab, öffnet „Einladung annehmen“ mit eingefülltem Token und zeigt keine Daten von A

#### Scenario: Einladung abbrechen
- **GIVEN** Nutzer A ist angemeldet
- **WHEN** ein Einladungslink eintrifft und A „Abbrechen“ wählt
- **THEN** bleibt A angemeldet und die Einladung wird nicht geöffnet

### Requirement: Annahme meldet direkt an

`POST /api/v1/auth/invitations/accept` SHALL mit `startSession: true` nach erfolgreicher Annahme eine Geräte-Session starten und mit 200 und demselben Token-Paar wie die Anmeldung antworten. Ohne `startSession` MUST die API wie bisher mit 204 antworten. Ungültige, abgelaufene oder benutzte Einladungen MUST weiterhin mit 400 `invalid_invitation` enden, ohne eine Session zu starten. Die App SHALL nach der Annahme direkt das neue Konto öffnen.

#### Scenario: Passwort setzen und angemeldet sein
- **GIVEN** eine gültige Einladung ist in der App eingefüllt
- **WHEN** die Person ein gültiges Passwort festlegt
- **THEN** antwortet die API mit 200 und Token-Paar, und die App öffnet das neue Konto ohne erneute Eingabe von E-Mail und Passwort

#### Scenario: Älterer Client
- **GIVEN** ein Client sendet nur Token und Passwort
- **WHEN** die Einladung gültig ist
- **THEN** antwortet die API mit 204 und startet keine Session

#### Scenario: Benutzte Einladung mit Session-Wunsch
- **GIVEN** eine bereits angenommene Einladung
- **WHEN** jemand sie mit `startSession: true` erneut sendet
- **THEN** antwortet die API mit 400 `invalid_invitation` und es entsteht keine Geräte-Session
