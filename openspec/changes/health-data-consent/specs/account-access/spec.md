## ADDED Requirements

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
