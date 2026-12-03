# Proposal

## Why

Die Kontoverwaltung kennt genau einen Admin: Die Rolle `AccountOperator` vergibt nur der einmalige Server-Befehl `--provision-account-operator`, und zwar nur bei leerer Identity-Datenbank. Fällt diese Person aus, kann niemand mehr einladen oder Konten sperren. Gleichzeitig bindet dieselbe Rolle den Server-Befehl `--apply-exercise-muscles` an das Betreiberkonto; eine zweite Admin-Person dürfte diesen Befehl nicht bekommen.

Der Einladungslink führt heute ins Leere: `/accept-invitation?token=…` bedient niemand, im Browser antwortet der Edge mit 404, und der Token landet als Query-String im Request an den Server. Die eingeladene Person muss den Link in die App kopieren, ein Passwort setzen und sich danach mit E-Mail und Passwort erneut anmelden, obwohl die App die E-Mail nicht kennt.

## What Changes

- **Betreiber und Admin getrennt:** Neue Rolle `AccountOwner` für den Betreiber (Server, Infrastruktur, Befehl `--apply-exercise-muscles`). Nur die Einrichtung per Server-Befehl vergibt sie, nie App oder API. `AccountOperator` bleibt die Admin-Rolle für die Kontoverwaltung und lässt sich in der App vergeben. Die Einrichtung vergibt künftig beide Rollen. Eine Migration gibt jedem bestehenden `AccountOperator` die Rolle `AccountOwner`; in Produktion ist das genau das Betreiberkonto.
- **Admin vergeben und entziehen:** Neuer Endpunkt `PUT /api/v1/account-operator/accounts/{accountId}/role` nur für aktive Konten. Fehler als ProblemDetails mit stabilem `code` (`account_not_active`, `last_account_operator`).
- **Mindestens ein aktiver Admin:** Entziehen und Deaktivieren scheitern, wenn danach kein aktiver Admin bleibt. Die Prüfung läuft in einer Transaktion mit Zeilensperre auf der Admin-Rolle. Eigene Rechte abgeben ist erlaubt, solange ein anderer aktiver Admin bleibt; sich selbst deaktivieren bleibt verboten.
- **Sofortige Wirkung:** Die Admin-Policy prüft die Rolle pro Request in der Datenbank statt im Token-Claim. Die App lädt die Session beim Zurückkehren in den Vordergrund, nach einer eigenen Rollenänderung und nach einem 403 neu und zeigt oder verbirgt die Kontoverwaltung entsprechend.
- **Kontoliste mit Rolle und Status:** `AccountSummaryResponse` bekommt die optionalen Felder `isAccountOperator` und `status` (`active`, `pending`, `deactivated`). Die App zeigt beides und bietet Befördern und Entziehen über ein Kontext-Sheet an.
- **Einladungslink als Universal Link:** Der Link lautet `https://gainer.markfort.xyz/accept-invitation#token=…`. Das Token steht im Fragment und erreicht so nie einen Server. Die `apple-app-site-association` des Edge bekommt `applinks` für `/accept-invitation`, die App das Entitlement `applinks:gainer.markfort.xyz`. Ohne App liefert der Edge eine kurze statische Hinweisseite ohne Token.
- **App öffnet die Einladung:** Kalt- und Warmstart öffnen „Einladung annehmen“ mit vorausgefülltem Token. Ist schon jemand angemeldet, fragt die App, ob sie abmelden soll; sie wechselt nie still das Konto. Die alte Query-Form `?token=` und eingefügte Codes funktionieren weiter.
- **Direkt angemeldet:** `POST /api/v1/auth/invitations/accept` startet auf Wunsch (`startSession: true`) direkt eine Geräte-Session und antwortet mit 200 und `TokenResponse`. Ohne das Feld bleibt es bei 204; ältere App-Versionen merken keinen Unterschied.

## Non-Goals

- TestFlight- oder App-Store-Connect-API, TestFlight-Public-Link, eigener E-Mail-Versand und ein Share-Sheet für den Link. Die App läuft weiter nur bei internen TestFlight-Testern.
- Kein MCP-Tool für die Kontoverwaltung. Connector-Tokens bleiben von den Admin-Endpunkten ausgeschlossen (Ausnahme zur Regel „was die App zeigt, kann der Connector lesen“, weil Kontoverwaltung keine Fitnessdaten sind und Assistenten keine Identitätsrechte bekommen).
- Keine weitere Rolle neben Betreiber und Admin, kein Zugriff von Admins auf Fitnessdaten anderer Konten.
- Kein automatisches Passkey-Angebot nach der Annahme; Passkeys bleiben unter „Mehr → Passkeys“.

## Security-Auswirkungen

- Die Admin-Policy liest Rolle und Aktivstatus pro Request aus der Datenbank. Ein entzogener Admin verliert die Rechte mit dem nächsten Request statt erst nach Ablauf des Access-Tokens (15 Minuten).
- `AccountOwner` ist nicht über App oder API erreichbar. Der Befehl `--apply-exercise-muscles` prüft künftig `AccountOwner`; ein beförderter Admin kann ihn nicht auf sein Konto anwenden. `security.instructions.md` beschreibt die neue Rolle.
- Das Einladungstoken steht im URL-Fragment. Browser senden Fragmente nicht mit, daher erscheint es weder in Logs des Host-Caddy noch im Edge oder in der API. Die Hinweisseite gibt nichts aus der URL wieder.
- Der anonyme Accept-Endpunkt kann eine Geräte-Session ausstellen. Das entspricht einer Anmeldung mit einem einmaligen Geheimnis; er bleibt rate-limitiert, das Token ist danach verbraucht.
- Die Letzter-Admin-Prüfung sperrt die Zeile der Admin-Rolle (`SELECT … FOR UPDATE`), damit gleichzeitige gegenseitige Herabstufungen serialisiert werden.

## Breaking Changes

Keine für Clients. Neue Antwortfelder sind optional, `204` bleibt für Accept ohne `startSession` erhalten, neue Request-Felder sind optional. Der Einladungslink ändert seine Form (`#token=` statt `?token=`); die App liest beide Formen. Bereits verschickte Links mit Query-Form bleiben über Einfügen in die App nutzbar.

Betrieb: Die Migration muss vor dem nächsten Aufruf von `--apply-exercise-muscles` laufen (der Migrator läuft bei jedem Deployment). Der Edge muss vor dem App-Build mit `applinks` ausgerollt sein, Apple cacht die `apple-app-site-association`.

## Phase

Private Kernjourney: Zugang und Kontoverwaltung für die geschlossene Beta.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `account-access`: Geschlossene Kontobereitstellung, Begrenzte Betreiberfunktionen und Domain-Bindung ändern sich; neue Anforderungen für Betreiberrolle, mehrere Admins, Letzter-Admin-Regel, sofortige Rollenwirkung, Kontoliste, Einladungslink und direkte Anmeldung nach Annahme.
- `ios-app`: Der Edge beantwortet zusätzlich `/accept-invitation` mit einer statischen Hinweisseite.
- `exercise-catalog`: Die Ausnahme für das Betreiberkonto hängt an der Rolle `AccountOwner`.

## Impact

- **API:** `AccountOperatorAccountsController` (neuer Endpunkt `PUT …/{accountId}/role`, Letzter-Admin-Regel beim Status), `AccountOperatorInvitationsController` (Fragment-Link), `InvitationAcceptanceController` (optionale Session), neue Autorisierungsanforderung `AccountOperatorRequirement` mit DB-Handler, `InitialAccountOperatorProvisioner` (beide Rollen), `ExerciseMuscleCorrectionRunner` (Rolle `AccountOwner`).
- **Contracts/OpenAPI:** `SetAccountRoleRequest` neu; `AccountSummaryResponse.isAccountOperator`, `AccountSummaryResponse.status`, `AcceptInvitationRequest.startSession`, `AcceptInvitationRequest.deviceName` neu und optional; Accept antwortet zusätzlich mit 200 `TokenResponse`. `contracts/openapi/Gainer.Api.json` wird neu erzeugt.
- **Core:** `AccountRoles` (Rollennamen), erweitertes `IAccountStatusService` und `IAccountDirectoryService`, `AccountInvitationAcceptance` als Ergebnis mit Konto-ID.
- **Infrastructure:** `AccountStatusService` (Transaktion mit Sperre), `AccountDirectoryService` (Rolle, Status, Admin-Prüfung), `AccountInvitationService` (Fragment, Konto-ID), Migration `AddAccountOwnerRole` (Daten, kein Schema).
- **Edge:** `deploy/Caddyfile` (`applinks`, Hinweisseite), CI-Smoke-Test in `.github/workflows/ci.yml`.
- **App:** `Runner.entitlements` (`applinks`), `Info.plist` (`FlutterDeepLinkingEnabled`), neuer `InvitationLinkReceiver`, `MobileAuthController`, `ApiClient`/`ApiSessionService`, `AuthScreen`, `MobileShell`, `AccountOperatorScreen`, Modelle.
- **Doku:** `security.instructions.md`, `SECURITY.md`, `README.md`, `deploy/RUNBOOK.md`, `apps/mobile/docs/apple-developer-setup.md`.
- **Keine neue Abhängigkeit:** Die App nutzt Flutters eingebautes Deeplinking.
