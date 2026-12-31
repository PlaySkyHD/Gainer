# account-access Specification

## Purpose
Geschlossener Zugang für eingeladene Konten: Anmeldung mit Passwort oder Passkey, Geräte-Sessions mit Bearer-Tokens, Kontoschutz, Schutz der API vor Missbrauch und strikte Isolation der Fachdaten zwischen Nutzern.

## Requirements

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

### Requirement: Authentifizierte Sitzungen

Das System MUST geschützte UI- und API-Funktionen auf gültige Sitzungen begrenzen und MUST abgelaufene, widerrufene oder abgemeldete Sitzungen ablehnen.

#### Scenario: Erfolgreiche Anmeldung

- **GIVEN** ein aktives Konto und korrekte Zugangsdaten
- **WHEN** sich der Nutzer anmeldet
- **THEN** wird eine Sitzung für genau dieses Konto erstellt und die private Anwendungsansicht geöffnet

#### Scenario: Ungültige Zugangsdaten

- **GIVEN** eine unbekannte E-Mail-Adresse oder ein falsches Passwort
- **WHEN** eine Anmeldung versucht wird
- **THEN** wird keine Sitzung erstellt und die Antwort verrät nicht, ob das Konto existiert

#### Scenario: Abgelaufene Sitzung

- **GIVEN** eine Sitzung ist abgelaufen oder wurde widerrufen
- **WHEN** damit eine geschützte API-Operation angefordert wird
- **THEN** antwortet die API mit `401 Unauthorized` und führt weder Lese- noch Schreiboperationen aus

### Requirement: Serverseitig bestimmter Nutzerkontext

Das System SHALL die maßgebliche Nutzer-ID für jede fachliche Operation ausschließlich aus der authentifizierten Sitzung ableiten. Eine in Request, lokalem Datensatz oder KI-Werkzeugargument gelieferte Nutzer-ID MUST den Nutzerkontext niemals wechseln oder erweitern.

#### Scenario: Manipulierte Nutzer-ID in einer Mutation

- **GIVEN** Nutzer A ist authentifiziert und kennt die Nutzer-ID von Nutzer B
- **WHEN** Nutzer A eine Mutation mit der Nutzer-ID von Nutzer B übermittelt
- **THEN** wird die Anfrage abgelehnt, keine Entität verändert und kein Datensatz Nutzer B zugeordnet

#### Scenario: Nutzergebundenes KI-Werkzeug

- **GIVEN** Nutzer A ist authentifiziert und eine verbundene KI-App ruft ein MCP-Tool auf
- **WHEN** das Werkzeug Daten abfragt
- **THEN** begrenzt das Backend den Zugriff auf Nutzer A, ohne eine frei wählbare Nutzer-ID zu akzeptieren

### Requirement: Isolation fachlicher Daten

Das System MUST alle Listen-, Detail-, Schreib-, Synchronisations-, Analyse- und KI-Zugriffe auf die fachlichen Daten des authentifizierten Nutzers begrenzen. Einzige Ausnahme sind Teilen-Links (Capability `sharing`): Ein anonymer Aufruf von `/s/{token}` zeigt nur die Nur-Lese-Momentaufnahme, die der Eigentümer bewusst veröffentlicht hat, und keine weiteren Daten.

#### Scenario: Nutzergebundene Liste

- **GIVEN** Nutzer A und Nutzer B besitzen jeweils fachliche Datensätze
- **WHEN** Nutzer A eine Liste dieser Datensätze abruft
- **THEN** enthält die Antwort ausschließlich Datensätze von Nutzer A

#### Scenario: Fremde Ressourcen-ID lesen

- **GIVEN** Nutzer A ist authentifiziert und verwendet die Ressourcen-ID eines Datensatzes von Nutzer B
- **WHEN** Nutzer A den Datensatz direkt abruft
- **THEN** antwortet die API mit `404 Not Found` und gibt weder Inhalt noch Eigentümer preis

#### Scenario: Fremde Ressource verändern

- **GIVEN** Nutzer A ist authentifiziert und verwendet die Ressourcen-ID eines Datensatzes von Nutzer B
- **WHEN** Nutzer A eine Änderung oder Löschung anfordert
- **THEN** antwortet die API mit `404 Not Found` und der Datensatz von Nutzer B bleibt unverändert

#### Scenario: Anonymer Aufruf eines Teilen-Links zeigt nur die Momentaufnahme des Eigentümers

- **GIVEN** Nutzer A hat für ein Training einen Teilen-Link erstellt und danach ein weiteres Training erfasst
- **WHEN** ein Besucher ohne Anmeldung `/s/<token>` aufruft
- **THEN** zeigt die Seite nur das geteilte Training aus der Momentaufnahme, nicht das spätere Training und keine Kontodaten

### Requirement: Lokale Trennung auf gemeinsam genutzten Geräten

Die Anwendung MUST lokale Fachdaten, ausstehende Änderungen und nutzerbezogene Caches nach Konto trennen und SHALL nach einer Abmeldung keine Daten des abgemeldeten Kontos in der UI zugänglich machen.

#### Scenario: Kontowechsel auf demselben Gerät

- **GIVEN** Nutzer A hat lokale Daten gespeichert, sich abgemeldet und Nutzer B meldet sich auf demselben Gerät an
- **WHEN** Nutzer B die Anwendung online oder offline verwendet
- **THEN** werden ausschließlich Daten und Caches von Nutzer B geöffnet und keine Daten von Nutzer A angezeigt oder synchronisiert

#### Scenario: Geschützte Ansicht nach Abmeldung

- **GIVEN** ein Nutzer hat sich abgemeldet
- **WHEN** eine zuvor geöffnete geschützte Ansicht erneut aufgerufen wird
- **THEN** fordert die Anwendung eine Anmeldung und zeigt keine zwischengespeicherten fachlichen Inhalte an

### Requirement: Begrenzte Betreiberfunktionen

Das System MUST Admin-Funktionen auf Konten, Einladungen, Kontostatus, das Löschen deaktivierter Konten, die Admin-Rolle und die Sichtung von Feedback samt E-Mail des Absenders begrenzen und SHALL keine Anwendungsansicht, API, Export- oder Impersonation-Funktion zum Lesen fremder Fitnessdaten anbieten; Feedback gilt nicht als Fitnessdaten. Admin-Endpunkte MUST ein App-Token verlangen; Connector-Tokens erhalten keinen Zugriff, und der MCP-Server bietet kein Werkzeug für die Kontoverwaltung an.

#### Scenario: Betreiber verwaltet ein Konto

- **GIVEN** ein Admin ist für die Kontoverwaltung authentifiziert
- **WHEN** er ein Konto einlädt, deaktiviert, reaktiviert, löscht, zum Admin macht oder ihm die Admin-Rolle entzieht
- **THEN** kann er die notwendigen Identitätsdaten verwalten, ohne Fitnessdaten des Kontos zu erhalten

#### Scenario: Betreiber sichtet Feedback

- **GIVEN** ein Admin ist für die Kontoverwaltung authentifiziert und ein anderes Konto hat Feedback gesendet
- **WHEN** er die Feedback-Liste und ein Detail öffnet
- **THEN** sieht er Art, Bereich, Quelle, Client, Text und E-Mail des Absenders, aber keine Fitnessdaten des Kontos

#### Scenario: Betreiber fordert fremde Fitnessdaten an

- **GIVEN** ein Admin oder der Betreiber besitzt ein eigenes Nutzerkonto und der Betreiber technische Administrationsrechte außerhalb der Anwendung
- **WHEN** er über die Anwendung Fitnessdaten eines anderen Nutzers anfordert
- **THEN** gelten dieselben Isolationsregeln wie für jeden Nutzer und es werden keine fremden Fitnessdaten ausgegeben

#### Scenario: Assistent ruft die Kontoverwaltung auf

- **GIVEN** ein verbundener Assistent besitzt ein Connector-Token eines Admins
- **WHEN** er `GET /api/v1/account-operator/accounts` aufruft
- **THEN** antwortet die API mit 401 und gibt keine Kontodaten aus

### Requirement: Anmeldung erzeugt eine Geräte-Session

`POST /api/v1/auth/login` SHALL bei gültigen Zugangsdaten eines aktiven, bestätigten Kontos mit 200 einen Access-Token, dessen Laufzeit in Sekunden, einen Refresh-Token und dessen Ablaufzeit liefern und eine Geräte-Session mit dem übergebenen Gerätenamen anlegen. Die Antwort MUST NOT ein Cookie setzen. Der Refresh-Token MUST nur als SHA-256-Hash gespeichert werden. Unbekanntes Konto und falsches Passwort MUST dieselbe 401-Antwort mit Code `invalid_credentials` liefern.

#### Scenario: Erfolgreiche Anmeldung
- **GIVEN** ein aktives Konto `athlete@example.test`
- **WHEN** die App sich mit richtigem Passwort und Gerätename „Gainer iPhone“ anmeldet
- **THEN** antwortet die API mit 200, `expiresIn` 900 und einem Refresh-Token, ohne `Set-Cookie`, und `identity.device_sessions` enthält eine Session „Gainer iPhone“ mit 32-Byte-Hash

#### Scenario: Falsches Passwort
- **WHEN** die App sich mit falschem Passwort anmeldet
- **THEN** antwortet die API mit 401 und Code `invalid_credentials`, wie bei einem unbekannten Konto

### Requirement: Refresh rotiert und gleitet

`POST /api/v1/auth/refresh` SHALL für den aktuellen Refresh-Token einer aktiven Session ein neues Token-Paar liefern, den alten Token ersetzen und die Session auf 60 Tage ab jetzt verlängern. Eine Session ohne Refresh MUST nach 60 Tagen ablaufen.

#### Scenario: Regelmäßige Nutzung
- **GIVEN** eine Session, die alle 50 Tage erneuert wird
- **WHEN** 200 Tage vergangen sind
- **THEN** ist die Session weiterhin gültig und läuft 60 Tage nach dem letzten Refresh ab

#### Scenario: Lange nicht genutzt
- **GIVEN** eine Session, deren letzter Refresh 60 Tage und 1 Sekunde zurückliegt
- **WHEN** die App den Refresh-Token einlöst
- **THEN** antwortet die API mit 401 und Code `invalid_refresh_token`

### Requirement: Wiederverwendung widerruft die Session

Wird ein ersetzter Refresh-Token nach der Kulanzfrist (`Security:DeviceSessions:ReuseGracePeriod`, Standard 6 h) eingelöst, SHALL die API 401 liefern und die Session widerrufen. In der Frist SHALL sie den Vorgänger bis zu zehnmal akzeptieren und je Retry den letzten Token verwerfen. Nach Nutzung des Nachfolgers und bei älteren Tokens MUST sie 401 liefern. Ein elfter Retry, ein Retry über 50 verworfene Tokens und jeder verworfene Token jünger als die Leerlauffrist MUST die Session widerrufen.

#### Scenario: Gestohlener Token
- **GIVEN** Token A wurde gegen Token B getauscht
- **WHEN** sieben Stunden später Token A eingelöst wird
- **THEN** antwortet die API mit 401, und weder Token B noch der zugehörige Access-Token funktionieren noch

#### Scenario: Verlorene Antwort
- **GIVEN** Token A wurde gegen Token B getauscht, die Antwort kam nicht an
- **WHEN** die App 30 Minuten später Token A erneut einlöst
- **THEN** erhält sie Token C, und Token C funktioniert

#### Scenario: Zwei verlorene Antworten
- **GIVEN** Token A wurde gegen Token B getauscht, die Antwort kam nicht an, ein Retry mit Token A lieferte Token C, auch diese Antwort kam nicht an
- **WHEN** die App Token A innerhalb der Kulanzfrist ein zweites Mal einlöst
- **THEN** erhält sie Token D, und Token D funktioniert, während jeder verworfene Token (B und C) bei Vorlage die Session widerruft

#### Scenario: Älterer Vorgänger
- **GIVEN** Token A wurde gegen Token B und dieser gegen Token C getauscht
- **WHEN** fünf Minuten später Token A eingelöst wird
- **THEN** antwortet die API mit 401, und Token C funktioniert weiter

#### Scenario: Vorgänger nach Benutzung des Nachfolgers
- **GIVEN** Token A wurde gegen Token B getauscht, ein Retry mit Token A lieferte Token C, und Token C wurde gegen Token D getauscht
- **WHEN** Token A innerhalb der Kulanzfrist erneut eingelöst wird
- **THEN** antwortet die API mit 401

#### Scenario: Gestohlener Token in der Kulanzminute
- **GIVEN** das Gerät hat Token A gegen Token B getauscht, ein Angreifer löst 20 Sekunden später Token A ein und erhält Token C
- **WHEN** das Gerät Token B einlöst
- **THEN** antwortet die API mit 401, und weder Token C noch der zugehörige Access-Token funktionieren noch

#### Scenario: Angreifer nach dem Retry des Geräts
- **GIVEN** Token A wurde gegen Token B getauscht, die Antwort kam nicht an, das Gerät erhielt per Retry mit Token A Token C, danach löste ein Angreifer Token A ein und erhielt Token E
- **WHEN** das Gerät Token C einlöst
- **THEN** antwortet die API mit 401, und weder Token E noch der zugehörige Access-Token funktionieren noch

#### Scenario: Zu viele Retries
- **GIVEN** Token A wurde gegen Token B getauscht, und Token A wurde zehnmal per Retry eingelöst
- **WHEN** Token A innerhalb der Kulanzfrist ein elftes Mal eingelöst wird
- **THEN** antwortet die API mit 401, und der zuletzt ausgestellte Token funktioniert nicht mehr

#### Scenario: Verworfener Token nach weiteren Rotationen
- **GIVEN** das Gerät hat Token A gegen Token B getauscht, ein Angreifer erhielt per Retry mit Token A Token C und tauschte danach zweimal ohne Retry weiter bis Token E
- **WHEN** das Gerät Token B einlöst
- **THEN** antwortet die API mit 401, und Token E funktioniert nicht mehr

#### Scenario: Zwischenrotation und Retry des Angreifers
- **GIVEN** das Gerät hat Token A gegen Token B getauscht, ein Angreifer erhielt per Retry mit Token A Token C, tauschte Token C gegen Token D und erhielt per Retry mit Token C Token E
- **WHEN** das Gerät Token B einlöst
- **THEN** antwortet die API mit 401, und weder Token E noch der zugehörige Access-Token funktionieren noch

#### Scenario: Zu viele gespeicherte verworfene Tokens
- **GIVEN** in fünf Rotationen wurde der Vorgänger je zehnmal per Retry eingelöst, sodass 50 verworfene Tokens gespeichert sind
- **WHEN** nach der nächsten Rotation der Vorgänger innerhalb der Kulanzfrist per Retry eingelöst wird
- **THEN** antwortet die API mit 401, und der zuletzt ausgestellte Token funktioniert nicht mehr

### Requirement: Widerruf wirkt sofort

Jeder Bearer-authentifizierte Request SHALL abgelehnt werden, wenn seine Geräte-Session widerrufen oder abgelaufen ist oder das Konto deaktiviert wurde. Logout SHALL die eigene Session widerrufen; Deaktivieren eines Kontos SHALL alle seine Sessions widerrufen, auch für eine spätere Reaktivierung.

#### Scenario: Logout
- **WHEN** die App sich abmeldet
- **THEN** liefern der bisherige Access-Token und der Refresh-Token 401

#### Scenario: Deaktivierung
- **GIVEN** ein angemeldetes Konto
- **WHEN** der Operator es deaktiviert und später wieder aktiviert
- **THEN** liefert der alte Access-Token sofort 401, und der alte Refresh-Token bleibt auch nach der Reaktivierung ungültig

### Requirement: Keine Browser-Mechanismen

Die API SHALL keine Cookie-Authentifizierung, kein Antiforgery und keine Origin-Prüfung mehr anbieten. `GET /api/v1/auth/antiforgery` MUST 404 liefern. Ein Cookie MUST NOT authentifizieren.

#### Scenario: Fremder Origin
- **GIVEN** ein Konto mit gültigen Zugangsdaten
- **WHEN** ein Login mit `Origin: https://attacker.example` eintrifft
- **THEN** behandelt die API ihn wie jeden anderen Login, ohne 403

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

### Requirement: Passkey anlegen

Ein angemeldetes Konto SHALL über `POST /api/v1/auth/passkeys/creation-options` und `POST /api/v1/auth/passkeys` einen Passkey für die Relying Party `gainer.markfort.xyz` mit Nutzerverifikation anlegen können. Antworten mit anderer Origin, mit fremdem, verändertem, abgelaufenem oder bereits genutztem Zustand MUST mit 400 und Code `passkey_rejected` abgelehnt werden.

#### Scenario: Passkey hinzufügen
- **GIVEN** ein angemeldetes Konto ohne Passkey
- **WHEN** der Nutzer unter „Mehr → Passkeys“ einen Passkey hinzufügt und Face ID bestätigt
- **THEN** antwortet die API mit 201, und die Liste zeigt „Gainer iPhone“ mit Erstelldatum

#### Scenario: Fremde Origin
- **WHEN** eine Registrierung mit Origin `https://attacker.example` eintrifft
- **THEN** antwortet die API mit 400 und es wird kein Passkey gespeichert

#### Scenario: Zustand eines anderen Kontos
- **GIVEN** Konto A hat Registrierungsoptionen erhalten
- **WHEN** Konto B die Antwort mit dem Zustand von A einreicht
- **THEN** antwortet die API mit 400, und A kann den Zustand danach noch selbst einlösen

### Requirement: Mit Passkey anmelden

`POST /api/v1/auth/passkeys/request-options` und `POST /api/v1/auth/passkeys/login` SHALL ohne Anmeldung eine Geräte-Session mit Token-Paar starten, wenn die Assertion gültig ist und das Konto aktiv und bestätigt ist. Eine Sperre nach falschen Passwörtern MUST NOT die Passkey-Anmeldung verhindern. Andernfalls MUST die API mit 401 und Code `invalid_passkey` antworten. Ein Zustand MUST nur einmal angenommen werden.

#### Scenario: Anmeldung per Face ID
- **GIVEN** ein Konto mit Passkey
- **WHEN** der Nutzer im Login „Mit Passkey anmelden“ wählt und Face ID bestätigt
- **THEN** ist die App angemeldet und die Geräte-Session heißt „Gainer iPhone“

#### Scenario: Wiederholte Assertion
- **WHEN** dieselbe Assertion mit demselben Zustand ein zweites Mal eingereicht wird
- **THEN** antwortet die API mit 401

#### Scenario: Gesperrt nach falschen Passwörtern
- **GIVEN** ein Konto mit Passkey, gesperrt nach fünf falschen Passwörtern
- **WHEN** der Nutzer sich mit dem Passkey anmeldet
- **THEN** antwortet die API mit 200 und einem Token-Paar

#### Scenario: Deaktiviertes Konto
- **GIVEN** das Konto des Passkeys ist deaktiviert
- **WHEN** der Nutzer sich mit dem Passkey anmeldet
- **THEN** antwortet die API mit 401

#### Scenario: Abbruch
- **WHEN** der Nutzer das System-Sheet abbricht
- **THEN** sendet die App keinen Login und bleibt im bisherigen Zustand

### Requirement: Passkeys verwalten

Ein angemeldetes Konto SHALL seine Passkeys auflisten und einzeln entfernen können. Ein entfernter Passkey MUST NOT mehr anmelden. Ohne Verbindung MUST die App das Anlegen deaktivieren und erklären, warum.

#### Scenario: Entfernen
- **GIVEN** ein angemeldetes Konto hat einen Passkey „Gainer iPhone“
- **WHEN** der Nutzer einen Passkey nach links wischt und bestätigt
- **THEN** antwortet die API mit 204, und eine Anmeldung mit diesem Passkey liefert 401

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

### Requirement: Veraltete Tokens blockieren keine Anmeldung

Ein Request mit widerrufenem oder abgelaufenem Access-Token SHALL wie ein Request ohne Token behandelt werden. Geschützte Endpunkte MUST mit 401 antworten, Anmelde-Endpunkte MUST normal funktionieren.

#### Scenario: Anmeldung nach Deaktivierung und Reaktivierung
- **GIVEN** ein Client sendet noch den Access-Token einer widerrufenen Session
- **WHEN** er sich mit Passwort neu anmeldet
- **THEN** antwortet die API mit 200 und einem neuen Token-Paar

### Requirement: Neuer Passkey nur mit frischer Bestätigung

`POST /api/v1/auth/passkeys/creation-options` SHALL nur Optionen liefern, wenn die Geräte-Session des Requests höchstens 5 Minuten zuvor angemeldet wurde oder der Body das richtige Passwort enthält. Andernfalls MUST die API mit 403 und Code `reauthentication_required` antworten, und die App MUST das Passwort abfragen und erneut senden.

#### Scenario: Direkt nach der Anmeldung
- **GIVEN** der Nutzer hat sich vor einer Minute angemeldet
- **WHEN** er einen Passkey hinzufügt
- **THEN** startet Face ID ohne Passwortabfrage

#### Scenario: Später
- **GIVEN** die Anmeldung liegt sechs Minuten zurück
- **WHEN** der Nutzer einen Passkey hinzufügt
- **THEN** fragt die App das Passwort ab und legt den Passkey erst danach an

#### Scenario: Falsches Passwort
- **WHEN** der Nutzer ein falsches Passwort eingibt
- **THEN** antwortet die API mit 403, und die App meldet „Das Passwort war falsch.“

### Requirement: Auf allen Geräten abmelden

`POST /api/v1/auth/logout-all` SHALL alle Geräte-Sessions des angemeldeten Kontos widerrufen, auch die eigene. Passkeys MUST erhalten bleiben. Die App MUST sich erst lokal abmelden, wenn der Server zugestimmt hat, und die Funktion ohne Verbindung deaktivieren.

#### Scenario: Zwei Geräte
- **GIVEN** das Konto ist auf iPhone und iPad angemeldet
- **WHEN** der Nutzer auf dem iPhone „Auf allen Geräten abmelden“ bestätigt
- **THEN** liefern beide Access-Tokens 401, und eine Anmeldung per Passkey funktioniert weiter

#### Scenario: Server nicht erreichbar
- **WHEN** der Aufruf scheitert
- **THEN** bleibt das iPhone angemeldet, und ein Dialog erklärt, dass die anderen Geräte nicht abgemeldet wurden

### Requirement: Login verrät keine Konten

Für eine unbekannte E-Mail-Adresse und für gesperrte, inaktive oder unbestätigte Konten SHALL der Login einen Passwort-Hash berechnen, damit die Antwortzeit der einer falschen Passwortangabe entspricht. Die Antwort MUST in allen Fällen 401 mit Code `invalid_credentials` sein.

#### Scenario: Unbekannte E-Mail
- **GIVEN** zu der eingegebenen E-Mail-Adresse existiert kein Konto
- **WHEN** sich jemand mit dieser E-Mail-Adresse anmeldet
- **THEN** antwortet die API nach einer Passwortprüfung mit 401 `invalid_credentials`

### Requirement: Kein Einblick im App-Switcher

Die App SHALL beim Wechsel in den Hintergrund ihren Inhalt mit einer Unschärfe verdecken und sie beim Zurückkehren entfernen. System-Sheets wie Face ID MUST NOT die Unschärfe auslösen.

#### Scenario: App-Switcher
- **GIVEN** die App zeigt geschützte Inhalte
- **WHEN** der Nutzer die App in den Hintergrund schickt
- **THEN** zeigt der App-Switcher eine unscharfe Vorschau

### Requirement: Limits gelten pro Client

Die API SHALL als Client-Adresse den ersten öffentlichen Eintrag von rechts in `X-Forwarded-For` verwenden und dabei nur Loopback und privaten Netzen als Proxy vertrauen. Anmeldung (Passwort und Passkey) MUST auf 30, Token-Refresh auf 60 und `/health/ready` auf 30 Anfragen pro Minute und Client begrenzt sein; darüber antwortet die API mit 429. Das Limit eines Clients MUST NOT andere Clients betreffen.

#### Scenario: Ein Client überschreitet das Limit
- **GIVEN** Client 203.0.113.20 hat 30-mal `/health/ready` abgefragt
- **WHEN** er ein weiteres Mal anfragt und Client 203.0.113.21 ebenfalls
- **THEN** erhält 203.0.113.20 eine 429 und 203.0.113.21 eine 200

#### Scenario: Vorangestellte Adresse
- **WHEN** ein Request mit `X-Forwarded-For: 198.51.100.1, 203.0.113.10` ankommt
- **THEN** gilt 203.0.113.10 als Client-Adresse

### Requirement: Größenlimit pro Endpunkt

Request-Bodies SHALL höchstens 1 MiB groß sein, außer ein Endpunkt erlaubt mit `[RequestSizeLimit]` mehr. Die Mahlzeit-Schätzung MUST Requests bis 8 MiB annehmen und größere mit 413 ablehnen.

#### Scenario: Foto über 1 MiB
- **GIVEN** die App hat ein 3 MB großes Foto für die Mahlzeit-Schätzung ausgewählt
- **WHEN** die App das Foto sendet
- **THEN** erreicht es die Schätzung

#### Scenario: Großer Body an einem anderen Endpunkt
- **GIVEN** ein Endpunkt ohne `[RequestSizeLimit]`-Erlaubnis für mehr als 1 MiB
- **WHEN** ein 2-MiB-Body an diesen Endpunkt geht
- **THEN** antwortet die API mit 413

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

### Requirement: Verbundene Apps als eigene Session-Art

Eine OAuth-Freigabe SHALL eine Session der Art „verbundene App“ anlegen, die Rotation, Ablauf, Wiederverwendungserkennung und Widerruf der Geräte-Sessions teilt. Ihr Access-Token MUST ausschließlich den MCP-Endpunkt öffnen; außerhalb davon MUST die API es wie ein fehlendes Token behandeln, unabhängig von der Richtlinie des Endpunkts. „Auf allen Geräten abmelden“ MUST auch verbundene Apps widerrufen.

#### Scenario: Connector-Token an der Sync-API
- **GIVEN** das Access-Token einer verbundenen App
- **WHEN** es `POST /api/v1/sync/mutations` aufruft
- **THEN** antwortet die API mit 401 und ändert nichts

### Requirement: Refresh verbundener Apps an den Client gebunden

Eine verbundene App MUST ihr Refresh-Token nur über den OAuth-Token-Endpunkt und nur für den Client rotieren, für den sie entstand. Tokens anderer Clients oder von App-Geräte-Sessions MUST die API ablehnen, ohne die betroffene Session zu verändern. Verbindet derselbe Client sich erneut, MUST die vorherige Session widerrufen werden.

#### Scenario: Refresh-Token der App am OAuth-Endpunkt
- **GIVEN** das Refresh-Token einer App-Geräte-Session
- **WHEN** es an `POST /api/v1/oauth/token` geschickt wird
- **THEN** antwortet die API mit `invalid_grant` und das Token bleibt für die App gültig

#### Scenario: Erneut verbunden
- **GIVEN** ChatGPT ist verbunden
- **WHEN** derselbe Client sich erneut freigeben lässt
- **THEN** listet `GET /api/v1/auth/connectors` nur eine Verbindung

### Requirement: Verbundene Apps verwalten

`GET /api/v1/auth/connectors` SHALL die aktiven verbundenen Apps des Kontos mit Name, Erstellung, letzter Nutzung und Schreibrecht (`canWrite`) liefern, `DELETE /api/v1/auth/connectors/{id}` SHALL eine davon sofort widerrufen. Beide MUST nur mit einem App-Token funktionieren und MUST NOT Sessions anderer Konten oder Geräte-Sessions betreffen.

#### Scenario: Widerruf
- **GIVEN** ChatGPT ist als App verbunden
- **WHEN** der Nutzer sie in Gainer widerruft
- **THEN** antwortet der MCP-Endpunkt auf das bisherige Token mit 401

#### Scenario: Schreibrecht sichtbar
- **GIVEN** Claude ist mit Schreibrecht verbunden, ChatGPT nur lesend
- **WHEN** die App `GET /api/v1/auth/connectors` aufruft
- **THEN** trägt Claude `canWrite: true` und ChatGPT `canWrite: false`

### Requirement: Verbundene Apps in der App

Die App SHALL unter „Mehr“ in der Gruppe „KI-Assistent“ direkt unter „Über dich“ den Screen „KI-Assistent“ anbieten: je App Name, Verbindungsdatum, letzte Nutzung und bei Schreibrecht der Hinweis „darf eintragen“, Trennen nach Bestätigung und danach eine neu geladene Liste. Auch mit verbundenen Apps SHALL er die kopierbare MCP-Adresse und eine Anleitung mit Schritten für ChatGPT und Claude anbieten. Während eine Trennung läuft, MUST NOT eine weitere angeboten werden.

#### Scenario: ChatGPT trennen
- **GIVEN** ChatGPT ist als App verbunden
- **WHEN** der Nutzer die Zeile antippt und „Trennen“ wählt
- **THEN** ruft die App `DELETE /api/v1/auth/connectors/{id}` auf und lädt die Liste neu, ChatGPT steht nicht mehr darin

#### Scenario: Keine App verbunden
- **GIVEN** das Konto hat keine verbundene App
- **WHEN** der Nutzer „KI-Assistent“ öffnet
- **THEN** sieht er „Kein Assistent verbunden“, einen Satz zur Einrichtung und die MCP-Adresse, die er per Tippen kopiert

#### Scenario: Weiteren Assistenten hinzufügen
- **GIVEN** ChatGPT ist bereits verbunden
- **WHEN** der Nutzer „KI-Assistent“ öffnet
- **THEN** sieht er unter „Assistent hinzufügen“ weiterhin die MCP-Adresse und „KI-Assistent verbinden“

#### Scenario: Anleitung öffnen
- **GIVEN** der Nutzer ist in „KI-Assistent“
- **WHEN** er „KI-Assistent verbinden“ antippt
- **THEN** sieht er die MCP-Adresse, die er per Tippen kopiert, nummerierte Schritte für ChatGPT und für Claude und die Hinweise, dass der Assistent lesen darf, Eintragen nur nach eigener Freigabe auf der Passkey-Seite möglich ist, ein Passkey nötig ist und sich die Verbindung jederzeit trennen lässt
- **AND** ohne Passkey steht „Passkey anlegen“ ganz oben und verschwindet nach dem Anlegen; bei Ladefehler oder ohne Verbindung fehlt die Zeile
- **AND** er kann einen Text kopieren, mit dem der Assistent Pläne und Trainings aus Screenshots einträgt

#### Scenario: Offline
- **GIVEN** das Gerät hat keine Verbindung zum Server
- **WHEN** der Nutzer „KI-Assistent“ öffnet
- **THEN** sieht er den Hinweis, dass verbundene Apps nur mit Verbindung verwaltet werden, und „Erneut versuchen“, aber weder MCP-Adresse noch Anleitung, weil sich ohne Verbindung kein Assistent freigeben lässt

#### Scenario: Assistent darf eintragen
- **GIVEN** Claude ist mit Schreibrecht verbunden
- **WHEN** der Nutzer „KI-Assistent“ öffnet
- **THEN** zeigt Claudes Zeile „darf eintragen“

### Requirement: Einmaliger Hinweis auf den KI-Assistenten

Ohne verbundenen Assistenten SHALL die App nach dem Start einmal je Konto und Gerät ein Sheet zeigen: für neue Konten die Auswahl „Bisherige Trainings mitbringen“, sonst den Hinweis „Gainer mit deinem KI-Assistenten nutzen“. Schließt der Nutzer es, gilt es als gesehen. Offline, bei Ladefehler, während einer laufenden Einheit, bei offener Einladung oder in einem Start mit „Neu in Gainer“ MUST es ausbleiben und nicht als gesehen gelten.

#### Scenario: Bestehendes Konto
- **GIVEN** ein bestehendes Konto ist online und hat keinen Assistenten verbunden
- **WHEN** die App startet
- **THEN** erscheint der Hinweis mit „Einrichten“ und „Später“
- **AND** nach „Später“, Wischen, X oder Tippen auf den Hintergrund erscheint er auch nach einem Neustart nicht wieder

#### Scenario: Neues Konto
- **GIVEN** ein Konto ohne Plan, beendetes Training, Check-in und Ernährungsziel
- **WHEN** der erste vollständige Sync endet
- **THEN** erscheint statt des Hinweises einmal die Auswahl mit „Aus Screenshots übernehmen“ unter „Empfohlen“ und „KI-Assistent verbinden“ unter „Weitere Möglichkeit“

#### Scenario: Assistent schon verbunden
- **GIVEN** ChatGPT ist verbunden
- **WHEN** die App startet
- **THEN** erscheint keins von beiden, auch nicht nach späterem Trennen

#### Scenario: Unpassender Start
- **GIVEN** das Gerät ist offline, die Verbindungen lassen sich nicht laden, ein Training oder eine Cardio-Einheit läuft oder „Neu in Gainer“ ist in diesem Start erschienen
- **WHEN** die App startet
- **THEN** erscheint nichts
- **AND** das Sheet erscheint beim nächsten passenden Start

#### Scenario: Einladung kommt dazwischen
- **GIVEN** das Sheet ist offen
- **WHEN** ein Einladungslink eintrifft
- **THEN** weicht das Sheet dem Einladungsdialog
- **AND** es erscheint wieder, wenn der Nutzer die Einladung abbricht

#### Scenario: Zweites Konto auf demselben Gerät
- **GIVEN** das erste Konto hat den Hinweis geschlossen
- **WHEN** sich ein zweites Konto ohne Assistenten anmeldet
- **THEN** sieht es sein eigenes Sheet

### Requirement: Trainings mitbringen unter Mehr

„Mehr“ SHALL in der Gruppe „KI-Assistent“ den Verbindungsstand „Verbunden“ oder „Nicht verbunden“ zeigen, ohne bekannten Stand keinen Wert, und die Auswahl „Bisherige Trainings mitbringen“ jederzeit anbieten, auch bestehenden Konten. Die Auswahl MUST „Aus Screenshots übernehmen“ als Empfehlung nennen und den KI-Assistenten als weitere Möglichkeit, der zur Anleitung führt.

#### Scenario: Stand der Verbindung
- **GIVEN** kein Assistent ist verbunden und „Mehr“ zeigt „Nicht verbunden“
- **WHEN** der Nutzer einen Assistenten verbindet und zu „Mehr“ zurückkehrt
- **THEN** steht dort „Verbunden“

#### Scenario: Auswahl erneut öffnen
- **GIVEN** der Nutzer hat das Sheet nach dem Start schon geschlossen
- **WHEN** er „Trainings mitbringen“ antippt
- **THEN** sieht er die Auswahl mit „Aus Screenshots übernehmen“ unter „Empfohlen“, „KI-Assistent verbinden“ unter „Weitere Möglichkeit“ und „Schließen“

#### Scenario: Text für den Assistenten kopieren
- **GIVEN** der Nutzer hat aus der Auswahl die Anleitung geöffnet
- **WHEN** er „Text für den Assistenten kopieren“ antippt
- **THEN** liegt der Text in der Zwischenablage und die Zeile meldet „Kopiert“
- **AND** scheitert das Kopieren, meldet sie „Kopieren fehlgeschlagen“

### Requirement: Abmelden und Deaktivieren nur nach Rückfrage

Abmelden auf diesem Gerät MUST erst nach einer Rückfrage mit roter Aktion erfolgen; die lokalen Einträge bleiben gespeichert. Ein fremdes Konto MUST erst nach roter Rückfrage deaktiviert werden. Abmelde-Zeilen und Trennen SHALL rot erscheinen.

#### Scenario: Abmelden fragt nach
- **GIVEN** ein angemeldeter Nutzer im Tab „Mehr“
- **WHEN** er auf „Abmelden“ tippt
- **THEN** erscheint die Rückfrage „Abmelden?“ mit roter Aktion und erst deren Bestätigung meldet ab

#### Scenario: Konto deaktivieren fragt nach
- **GIVEN** ein Betreiber in der Kontoverwaltung
- **WHEN** er den Schalter eines aktiven fremden Kontos ausschaltet
- **THEN** wird das Konto erst nach Bestätigung der roten Rückfrage deaktiviert, „Abbrechen“ lässt es aktiv

### Requirement: Zugangsaktionen mit Rückmeldung

Hinzufügen und Entfernen eines Passkeys, das Erstellen einer Einladung und das Trennen einer verbundenen App SHALL kurz bestätigt werden (Haptik und VoiceOver-Ansage). Aktionen, die offline nicht gehen, MUST sichtbar deaktiviert sein und den Grund nennen. Während einer Anmeldung SHALL nur der gedrückte Knopf einen Ladezustand zeigen.

#### Scenario: Offline nicht verfügbar
- **GIVEN** das Gerät ist offline
- **WHEN** der Nutzer „Mehr“ öffnet
- **THEN** ist „Auf allen Geräten abmelden“ blass und für VoiceOver deaktiviert und die Fußnote nennt den Grund

#### Scenario: Leeres Passwort beim Passkey
- **GIVEN** der Server verlangt das Passwort für einen neuen Passkey
- **WHEN** der Nutzer „Weiter“ ohne Eingabe tippt
- **THEN** wird kein Passkey angelegt und ein angesagter Hinweis erklärt, dass das Passwort fehlt

### Requirement: Export der eigenen Sync-Daten

Das System SHALL dem angemeldeten Nutzer alle eigenen Daten als JSON-Datei bereitstellen: den aktuellen Stand jeder Sync-Ressource ohne gelöschte, im Abschnitt `userMemories` das Nutzergedächtnis und in `feedback` das eigene Feedback. Der Export MUST NOT Passwörter, Passkeys, Sessions, Tokens, Geräte oder Integrationszugänge enthalten. Die Datei SHALL Format-Kennzeichen, Schemaversion, Exportzeitpunkt und Server-Revision tragen. Der Endpunkt MUST pro Nutzer begrenzt sein.

#### Scenario: Vollständiger Export

- **GIVEN** ein Nutzer hat Trainings, Ernährungstage, Check-ins und Feedback, eine Ressource mehrfach geändert und eine gelöscht
- **WHEN** er den Export anfordert
- **THEN** enthält die Datei jede vorhandene Ressource genau einmal in ihrer neuesten Version, die gelöschte nicht und im Abschnitt `feedback` sein Feedback

#### Scenario: Keine fremden Daten

- **GIVEN** zwei Nutzer haben Daten, Einträge im Nutzergedächtnis und Feedback
- **WHEN** der erste Nutzer exportiert
- **THEN** enthält die Datei keine Ressource, keinen Gedächtnis-Eintrag und kein Feedback des zweiten Nutzers

#### Scenario: Nutzergedächtnis im Export

- **GIVEN** ein Nutzer hat zwei Einträge im Nutzergedächtnis, ein anderer Nutzer einen
- **WHEN** der erste Nutzer den Export anfordert
- **THEN** enthält der Abschnitt `userMemories` seine beiden Einträge mit Kategorie, Text, Zeitstempeln und Version, älteste zuerst, keinen fremden Eintrag, und die Schemaversion ist 2

#### Scenario: Feedback im Export

- **GIVEN** ein Nutzer hat ein Feedback gesendet, das ein Admin bereits angeschaut hat
- **WHEN** er den Export anfordert
- **THEN** enthält der Abschnitt `feedback` Art, Bereich, Quelle, Text, Status und Eingang, aber keine E-Mail und keine Admin-Daten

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

### Requirement: Fehler der Einladungsannahme unterscheidbar

Vor bestätigter Annahme SHALL die App Fehler nach Status und stabilem Code zuordnen: HTTP 429 hat Vorrang, auch ohne Problem-Body; dann `network_error`, 400 `password_invalid` (Feldfehler am Passwort), 400 `invalid_invitation`, sonst ein generischer Text. Die App MUST feste deutsche Texte zeigen, nie Servertexte, und MUST nach Netzwerk- oder Serverfehlern die Anmeldung als Ausweg nennen.

#### Scenario: Zu schwaches Passwort
- **GIVEN** eine gültige Einladung ist eingefüllt
- **WHEN** der Server mit 400 `password_invalid` antwortet
- **THEN** steht unter „Neues Passwort“ „Das Passwort erfüllt die Anforderungen nicht. Mindestens 6 Zeichen, ein Großbuchstabe (A–Z), ein Kleinbuchstabe (a–z), eine Ziffer (0–9) und ein Sonderzeichen.“ und der Formularbereich zeigt keinen zweiten Fehler

#### Scenario: Ungültige Einladung
- **GIVEN** eine benutzte, abgelaufene oder ersetzte Einladung
- **WHEN** der Server mit 400 `invalid_invitation` antwortet
- **THEN** zeigt das Formular „Diese Einladung ist ungültig, abgelaufen oder wurde bereits benutzt. Bitte die einladende Person um eine neue Einladung. Falls dein Konto bereits aktiviert ist, melde dich an.“

#### Scenario: Rate-Limit ohne Problem-Body
- **GIVEN** zu viele Annahmeversuche
- **WHEN** der Server mit 429 ohne auswertbaren Body antwortet
- **THEN** zeigt die App „Zu viele Versuche. Bitte warte etwas und versuche es erneut.“ ohne Countdown und ohne automatischen Retry

#### Scenario: Verbindungsfehler
- **GIVEN** der Server ist nicht erreichbar
- **WHEN** die Annahme mit `network_error` scheitert
- **THEN** zeigt die App „Die Verbindung zum Server ist fehlgeschlagen. Prüfe deine Internetverbindung und versuche es erneut. Falls dein Konto bereits aktiviert wurde, melde dich an.“

#### Scenario: Unbekannter Fehler
- **GIVEN** der Server antwortet mit 500 und beliebigem `detail`
- **WHEN** die Annahme scheitert
- **THEN** zeigt die App „Die Einladung konnte derzeit nicht bestätigt werden. Versuche es später erneut. Falls dein Konto bereits aktiviert wurde, melde dich an.“ und nicht den Servertext

### Requirement: Passwortregeln bei der Einladungsannahme sichtbar

Im Einladungsmodus SHALL unter dem Passwortfeld dauerhaft und semantisch am Feld der Regelhinweis stehen, im Anmeldemodus nicht. Nach jedem Annahmefehler MUST der Einladungsmodus mit den eingegebenen Werten offen bleiben. Erneutes Senden setzt alte Fehler zurück, Bearbeiten des Passworts dessen Feldfehler, Moduswechsel oder neuer Link alle Einladungsfehler.

#### Scenario: Regeln vor dem Absenden
- **GIVEN** die Person öffnet „Einladung annehmen“
- **WHEN** sie noch nichts abgesendet hat
- **THEN** steht unter dem Passwortfeld „Mindestens 6 Zeichen, ein Großbuchstabe (A–Z), ein Kleinbuchstabe (a–z), eine Ziffer (0–9) und ein Sonderzeichen.“

#### Scenario: Korrektur nach Passwortfehler
- **GIVEN** der erste Versuch scheiterte mit `password_invalid`
- **WHEN** die Person das Passwort ändert und erneut bestätigt
- **THEN** verschwindet der Feldfehler beim Bearbeiten, Token und Einladungsmodus bleiben erhalten und der zweite Versuch öffnet das neue Konto

### Requirement: Gemeinsamer Passwortregel-Vertrag

`contracts/fixtures/invitation-password-policy.json` SHALL die Passwortregeln als Testvertrag enthalten (`requiredLength`, `requiredUniqueChars`, `requireDigit`, `requireLowercase`, `requireUppercase`, `requireNonAlphanumeric`, alle Pflicht). Ein Backend-Test MUST sie mit den effektiven Identity-Optionen, ein App-Test mit den Werten des angezeigten Regeltexts vergleichen.

#### Scenario: Einseitige Regeländerung
- **GIVEN** jemand ändert die Passwortregel nur im Backend oder nur in der App
- **WHEN** die Tests laufen
- **THEN** scheitert der Vertragstest der geänderten Seite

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

### Requirement: Einwilligung in die Verarbeitung von Gesundheitsdaten

Das System SHALL je Konto eine Einwilligung mit Fassung und Zeitpunkt speichern. `GET /api/v1/account/health-consent` SHALL `granted`, `version`, `grantedAt`, `revokedAt` und `currentVersion` des Kontos aus der Sitzung liefern. `PUT` MUST nur die aktuelle Fassung annehmen, sonst `422 health_consent_version_mismatch`. Nur eine Einwilligung in die aktuelle Fassung ohne späteren Widerruf zählt.

#### Scenario: Einwilligung erteilen
- **GIVEN** ein angemeldetes Konto ohne Einwilligung
- **WHEN** die App `PUT /api/v1/account/health-consent` mit `version` = `currentVersion` sendet
- **THEN** antwortet die API mit 200, `granted` = true sowie Fassung und Zeitpunkt

#### Scenario: Ältere Fassung zählt nicht
- **GIVEN** das Konto hat Fassung 1 eingewilligt und `CurrentVersion` ist 2
- **WHEN** die App `GET /api/v1/account/health-consent` aufruft
- **THEN** liefert die API `granted` = false, `version` = 1 und `currentVersion` = 2

#### Scenario: Falsche Fassung
- **WHEN** die App `PUT` mit einer anderen als der aktuellen Fassung sendet
- **THEN** antwortet die API mit 422 und Code `health_consent_version_mismatch`, und nichts wird gespeichert

### Requirement: Zentrale Durchsetzung der Gesundheits-Einwilligung

Jede authentifizierte Anfrage an einen nicht ausgenommenen Endpunkt, auch an den MCP-Endpunkt, MUST mit `403 health_consent_required` scheitern, solange keine gültige Einwilligung vorliegt, bevor ein Fachdienst läuft. Ausgenommen sind Anmeldung, Sitzungen, Passkeys, Connector-Verwaltung, Einladungen, Einwilligung, Löschanfrage, Kontoverwaltung und Systemstatus. Ein Sync-Push MUST dabei nichts übernehmen.

#### Scenario: Fachendpunkt ohne Einwilligung
- **GIVEN** ein angemeldetes Konto ohne gültige Einwilligung
- **WHEN** die App einen Fachendpunkt wie `GET /api/v1/sync/changes` aufruft
- **THEN** antwortet die API mit 403 und Code `health_consent_required`

#### Scenario: MCP ohne Einwilligung
- **GIVEN** ein verbundener KI-Assistent eines Kontos ohne gültige Einwilligung
- **WHEN** er den MCP-Endpunkt aufruft
- **THEN** antwortet die API mit 403 und Code `health_consent_required`, und kein Werkzeug läuft

#### Scenario: Ausgenommene Routen
- **GIVEN** ein angemeldetes Konto ohne gültige Einwilligung
- **WHEN** die App den Einwilligungsstand liest, Sitzungen abmeldet oder den Systemstatus abfragt
- **THEN** antworten diese Endpunkte wie bisher

#### Scenario: Nach der Einwilligung
- **GIVEN** das Konto willigt in die aktuelle Fassung ein
- **WHEN** die App erneut einen Fachendpunkt aufruft
- **THEN** antwortet er wie bisher

### Requirement: Routen-Wächter für die Gesundheits-Einwilligung

Ein Test MUST jede Route der API als anonym, ausgenommen oder durchgesetzt einordnen und anonyme sowie ausgenommene Routen ausdrücklich aufzählen. Eine neue anonyme oder ausgenommene Route, die nicht in der Liste steht, MUST den Test rot machen.

#### Scenario: Neue ausgenommene Route
- **GIVEN** ein Entwickler markiert einen neuen Endpunkt mit `[AllowWithoutHealthConsent]`
- **WHEN** der Routen-Wächtertest läuft, ohne dass die Route in seiner Liste steht
- **THEN** schlägt er fehl und nennt die Route

### Requirement: Widerruf sperrt das Konto

`DELETE /api/v1/account/health-consent` SHALL den Widerruf mit Zeitpunkt speichern, das Konto deaktivieren und es mit Grund `consent_withdrawn` als „Löschung angefordert“ markieren; App- und Connector-Sitzungen MUST dabei widerrufen werden, und die App-Sitzungen liefern danach `account_deactivated`. Für den letzten aktiven Admin MUST der Widerruf mit `409 last_account_operator` scheitern, ohne etwas zu ändern. Den Widerruf DARF nur die Person selbst mit einem App-Token auslösen.

#### Scenario: Widerruf
- **GIVEN** ein aktives Konto mit Einwilligung, einer App- und einer Connector-Sitzung
- **WHEN** die App `DELETE /api/v1/account/health-consent` sendet
- **THEN** antwortet die API mit 204, das Konto ist deaktiviert, der Widerruf ist mit Zeitpunkt gespeichert und das Konto mit `consent_withdrawn` markiert
- **AND** der MCP-Endpunkt lehnt den Connector-Token ab und `POST /api/v1/auth/refresh` liefert `401 account_deactivated`

#### Scenario: Letzter Admin
- **GIVEN** das Konto ist der einzige aktive Admin
- **WHEN** die App den Widerruf sendet
- **THEN** antwortet die API mit 409 und Code `last_account_operator`, und Konto und Einwilligung bleiben unverändert

### Requirement: Löschanfrage aus der App

`POST /api/v1/account/deletion-request` SHALL das Konto aus der Sitzung sofort deaktivieren, dabei App- und Connector-Sitzungen widerrufen und es mit Grund `deletion_requested` als „Löschung angefordert“ markieren. Eine Wiederholung MUST Zeitpunkt und Grund der ersten Markierung behalten. Für den letzten aktiven Admin MUST sie mit `409 last_account_operator` scheitern, ohne etwas zu ändern. Sie verlangt ein App-Token.

#### Scenario: Löschung anfordern
- **GIVEN** ein aktives Konto mit einer App- und einer Connector-Sitzung
- **WHEN** die App `POST /api/v1/account/deletion-request` sendet
- **THEN** antwortet die API mit 204, das Konto ist deaktiviert und mit `deletion_requested` markiert, und `POST /api/v1/auth/refresh` liefert `401 account_deactivated`

#### Scenario: Wiederholte Anfrage
- **GIVEN** das Konto ist bereits mit `deletion_requested` markiert
- **WHEN** der Dienst die Anfrage erneut verarbeitet
- **THEN** bleiben Zeitpunkt und Grund der ersten Markierung erhalten

#### Scenario: Letzter Admin fordert Löschung an
- **GIVEN** das Konto ist der einzige aktive Admin
- **WHEN** die App die Löschanfrage sendet
- **THEN** antwortet die API mit 409 und Code `last_account_operator`, und das Konto bleibt aktiv und unmarkiert

### Requirement: Kontoverwaltung kennzeichnet angeforderte Löschungen

Die Kontoliste SHALL je Konto `deletionRequestedAt` und `deletionRequestReason` (`consent_withdrawn`, `deletion_requested`) liefern, sonst null, markierte Konten zuerst und keine Fitnessdaten. Die App MUST sie mit „Löschung angefordert“ und dem Grund kennzeichnen. Eine Reaktivierung MUST die Markierung entfernen.

#### Scenario: Markierte Konten in der Liste
- **GIVEN** ein Konto hat die Einwilligung widerrufen, ein anderes die Löschung angefordert
- **WHEN** ein Admin die Kontoverwaltung öffnet
- **THEN** stehen beide oben mit „Löschung angefordert“ und ihrem Grund, und die API liefert nur Zeitpunkt und Grund

#### Scenario: Reaktivierung
- **GIVEN** ein markiertes, deaktiviertes Konto
- **WHEN** ein Admin es wieder aktiviert
- **THEN** liefert die Liste für dieses Konto keine Markierung mehr

### Requirement: Hinweis für Admins auf angeforderte Löschungen

`GET /api/v1/account-operator/accounts/deletion-requests/count` SHALL die Zahl markierter Konten liefern und Nicht-Admins mit 403 abweisen. Nur für Admins MUST die App den Zähler beim Öffnen des Kontos und beim Wechsel in den Vordergrund abfragen und ab 1 einen Banner „1 Konto wartet auf Löschung“ bzw. „N Konten warten auf Löschung“ zeigen; ein Tipp öffnet die Kontoverwaltung.

#### Scenario: Banner für Admins
- **GIVEN** ein Admin ist angemeldet und ein Konto ist markiert
- **WHEN** die App in den Vordergrund kommt
- **THEN** zeigt sie „1 Konto wartet auf Löschung“, und ein Tipp öffnet Mehr → Kontoverwaltung

#### Scenario: Kein Banner und keine Abfrage für andere
- **GIVEN** ein Konto ohne Admin-Rolle ist angemeldet
- **WHEN** die App startet
- **THEN** fragt sie den Zähler nicht ab und zeigt keinen Banner, und ein direkter Aufruf des Zählers liefert 403

### Requirement: Einwilligungsbildschirm in der App

Fehlt laut Server die gültige Einwilligung oder antwortet eine Anfrage mit `health_consent_required`, MUST die App vor allen anderen Inhalten das Vollbild „Einwilligung Gesundheitsdaten“ zeigen: Datenkategorien, Zweck, Speicherort, Widerruf unter Mehr → Datenschutz, „nur für Volljährige“ und Link zur Datenschutzerklärung. Nichts ist vorausgewählt.

#### Scenario: Nach dem Annehmen der Einladung
- **GIVEN** die Person hat ihr Passwort gesetzt und die Einladung angenommen
- **WHEN** die App das neue Konto öffnet
- **THEN** zeigt sie „Einwilligung Gesundheitsdaten“ mit „Einwilligen“ und „Ablehnen“, bevor der Tab-Bereich erscheint

#### Scenario: Bestehendes Konto nach dem Update
- **GIVEN** ein Konto ohne gültige Einwilligung mit lokalen Einträgen und ausstehenden Änderungen
- **WHEN** die App online startet
- **THEN** zeigt sie den Bildschirm einmalig; nach „Einwilligen“ erscheint die App, die Outbox wird gesendet und der Bildschirm kommt nicht wieder

#### Scenario: Ablehnen
- **WHEN** die Person „Ablehnen“ wählt
- **THEN** meldet die App das Konto ab und zeigt, dass Gainer ohne Einwilligung nicht nutzbar ist; lokale Einträge bleiben gespeichert

#### Scenario: Zustände
- **GIVEN** die Einwilligung wird gesendet, scheitert oder das Gerät ist offline
- **WHEN** die Person „Einwilligen“ wählt
- **THEN** zeigt der Bildschirm Fortschritt, einen Fehler mit „Erneut versuchen“ oder „Online erforderlich“ und bleibt bei Textgröße 2 ohne Überlauf bedienbar

### Requirement: Sync wartet ohne Einwilligung

Antwortet der Server beim Sync mit `403 health_consent_required`, MUST die App alle ausstehenden Änderungen in der Outbox behalten und nach der Einwilligung erneut senden.

#### Scenario: Push ohne Einwilligung
- **GIVEN** die Outbox enthält eine Änderung und der Server antwortet mit `health_consent_required`
- **WHEN** der Sync läuft
- **THEN** bleibt die Änderung ausstehend, und nach der Einwilligung wird sie gesendet

### Requirement: Widerruf in der App

„Mehr → Datenschutz“ SHALL unter der KI-Zustimmung den Abschnitt „Gesundheitsdaten“ mit dem Stand der Einwilligung und „Einwilligung widerrufen …“ sowie den Abschnitt „Konto“ mit „Konto löschen …“ zeigen. Beide MUST erst nach einer roten Rückfrage erfolgen, die Sperre und Löschung durch den Betreiber erklärt. Danach MUST die App das Konto wie ein gesperrtes schließen; offline zeigt sie „Online erforderlich“.

#### Scenario: Widerruf bestätigen
- **GIVEN** das Konto hat eingewilligt und die App ist online
- **WHEN** der Nutzer „Einwilligung widerrufen …“ wählt und die Rückfrage bestätigt
- **THEN** schließt die App das Konto, behält den Checkpoint und zeigt, dass das Konto gesperrt ist; nach der Löschung durch den Betreiber entfernt `account_deleted` die lokale Kopie

#### Scenario: Letzter Admin in der App
- **GIVEN** der Nutzer ist der einzige aktive Admin
- **WHEN** er den Widerruf bestätigt
- **THEN** bleibt er angemeldet und sieht einen Hinweis, zuerst einen weiteren Admin zu ernennen

#### Scenario: Konto löschen anfordern
- **GIVEN** die App ist online
- **WHEN** der Nutzer „Konto löschen …“ wählt und „Löschen anfordern“ bestätigt
- **THEN** sendet die App die Löschanfrage, schließt das Konto wie ein gesperrtes und behält den Checkpoint

### Requirement: Teilen-Links in Löschung, Export, Widerruf und Deaktivierung

Kontolöschung, Widerruf der Gesundheits-Einwilligung, Löschanfrage und Deaktivierung durch einen Admin MUST alle Teilen-Links des Kontos in derselben Transaktion löschen; der Löschwächter MUST `share_links` kennen. Der Export SHALL `shareLinks` mit `kind`, Bezug, `title`, gewählten Inhalten, `displayName`, `createdAt` und `expiresAt` enthalten, ohne Token, Hash und Momentaufnahme. Admins MUST NOT Teilen-Links anderer Konten über API, App oder MCP sehen.

#### Scenario: Widerruf entfernt Links
- **GIVEN** ein Konto mit zwei aktiven Teilen-Links
- **WHEN** die App `DELETE /api/v1/account/health-consent` sendet
- **THEN** sind beide Zeilen gelöscht und beide Seiten liefern 404

#### Scenario: Deaktivierung durch einen Admin
- **GIVEN** ein Konto mit einem aktiven Teilen-Link
- **WHEN** ein Admin das Konto deaktiviert
- **THEN** ist der Link gelöscht und seine Seite liefert 404

#### Scenario: Export ohne Token
- **GIVEN** ein Nutzer hat einen Teilen-Link für einen Tag
- **WHEN** er den Export anfordert
- **THEN** enthält `shareLinks` den Link mit Art, Datum, Titel, Inhalten und Ablauf, aber weder Token noch Hash noch Momentaufnahme

#### Scenario: Admin sieht keine Teilen-Links anderer Konten
- **GIVEN** Nutzer A hat einen Teilen-Link, Nutzer B ist Admin
- **WHEN** Nutzer B `GET /api/v1/share-links` und alle Admin-Routen aufruft
- **THEN** enthält keine Antwort den Link von Nutzer A

### Requirement: Öffentliche Teilen-Seiten als anonyme Routen

`GET /s/{token}` und `GET /s/og.png` SHALL die einzigen anonymen Routen der Teilen-Links sein; beide MUST die Policy `SharePage` (60 Aufrufe pro Minute je IP) tragen und im Routen-Wächter der Gesundheits-Einwilligung sowie in der Liste anonymer Aktionen des Architekturtests stehen.

#### Scenario: Anonyme Routen gelistet
- **WHEN** der Routen-Wächtertest und der Architekturtest laufen
- **THEN** sind `GET /s/{token}` und `GET /s/og.png` als anonym gelistet und tragen `SharePage`

### Requirement: Strecken bei Export und Löschung

Der Datenexport MUST im Abschnitt `cardioTracks` je Strecke die Session-ID, Offsets, Breiten, Längen und Höhen enthalten, nur eigene, ohne Strecken gelöschter Einheiten. Die Kontolöschung MUST alle Strecken des Kontos entfernen; der Wächtertest MUST `CardioTrack` abdecken.

#### Scenario: Export mit Strecke
- **GIVEN** Nutzer A hat einen Lauf mit Strecke, Nutzer B ebenfalls
- **WHEN** Nutzer A exportiert
- **THEN** enthält `cardioTracks` genau seine Strecke

#### Scenario: Konto gelöscht
- **GIVEN** ein Konto mit Läufen mit Strecke
- **WHEN** ein Admin das Konto löscht
- **THEN** bleibt keine Zeile in `cardio_tracks` mit dessen `UserId`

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
