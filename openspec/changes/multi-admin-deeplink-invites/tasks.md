# Tasks

## 1. Rollen und Migration

- [ ] 1.1 `AccountRoles` (Core) mit `AccountOwner` und `AccountOperator`, `AccountOperatorAuthorization.RoleName` verweist darauf; Build grün.
- [ ] 1.2 Migration `AddAccountOwnerRole` (Rolle idempotent anlegen, jedem `AccountOperator` die Rolle `AccountOwner` geben, `Down` entfernt beides); Migrationstest von der vorherigen Migration aus mit vorhandenem `AccountOperator` grün.
- [ ] 1.3 `InitialAccountOperatorProvisioner` legt beide Rollen an, vergibt beide und erkennt einen bestehenden Betreiber an `AccountOwner`; `AccountOperatorProvisioningTests` prüfen beide Rollen.
- [ ] 1.4 `--apply-exercise-muscles` prüft `AccountOwner`; `ExerciseMuscleCorrectionTests` lehnt einen Admin ohne Betreiberrolle ab. `security.instructions.md` und `deploy/RUNBOOK.md` beschreiben die Betreiberrolle.

## 2. Admin-Verwaltung im Backend

- [ ] 2.1 Admin-Policy mit `AccountOperatorRequirement` und DB-Handler (`IsActiveAccountOperatorAsync`); Integrationstest: entzogene Rolle mit gültigem Token ergibt 403, Connector-Token 401.
- [ ] 2.2 `AccountStatusService`: Rollenwechsel und Deaktivierung in einer Transaktion mit `FOR UPDATE` auf der Admin-Rolle, Letzter-Admin-Regel, Sessions widerrufen in derselben Transaktion; Integrationstests für letzten Admin, eigene Rechte abgeben, deaktivierten Admin.
- [ ] 2.3 Endpunkt `PUT …/accounts/{accountId}/role` mit `SetAccountRoleRequest`, Codes `account_not_active` und `last_account_operator`, Status-Endpunkt mit `last_account_operator`; Integrationstests mit zwei Admins und ausstehendem Konto.
- [ ] 2.4 Race-Test: gleichzeitige gegenseitige Herabstufung mit Test-Interceptor; grün mit Sperre und rot, wenn die Sperre fehlt.
- [ ] 2.5 Kontoliste mit optionalen Feldern `isAccountOperator` und `status`; Integrationstest mit aktivem, ausstehendem und deaktiviertem Konto.

## 3. Einladungslink und Annahme mit Session

- [ ] 3.1 Einladung erzeugt `/accept-invitation#token=…`; `InvitationApiTests` lesen das Token aus dem Fragment.
- [ ] 3.2 `AcceptInvitationRequest.startSession`/`deviceName`, Antwort 200 `TokenResponse` mit Session, sonst 204; Integrationstests für beide Fälle und für benutzte Einladungen ohne Session.
- [ ] 3.3 `contracts/openapi/Gainer.Api.json` neu erzeugt, neue Felder nicht in `required`, `scripts/Test-OpenApiCompatibility.ps1` gegen `origin/main` ohne Befund.

## 4. Edge und iOS-Konfiguration

- [ ] 4.1 Caddyfile: `applinks` für `/accept-invitation` und statische Hinweisseite; `caddy validate` und Smoke-Test mit dem Edge-Image lokal grün, CI-Smoke-Test um `applinks` und Hinweisseite erweitert.
- [ ] 4.2 `Runner.entitlements` mit `applinks:gainer.markfort.xyz`, `Info.plist` mit `FlutterDeepLinkingEnabled`; `apps/mobile/docs/apple-developer-setup.md` beschreibt Universal Links und die Reihenfolge Edge vor App.

## 5. App

- [ ] 5.1 Parser für Einladungslinks und eingefügte Codes (Fragment, Query, Code; nur `https` mit API-Host oder Pfadform); Unit-Tests mit fremdem Host, `gainer://` und alter Query-Form.
- [ ] 5.2 `GainerMobileApp` fängt Einladungslinks in `didPushRouteInformation` und aus der Startroute ab, `onGenerateInitialRoutes` baut immer die Startseite; Widget-Tests mit `pushRouteInformation` (volle URL und Pfadform) und Startroute ohne FlutterError.
- [ ] 5.3 `AuthScreen` öffnet die Einladung mit eingefülltem Token; Shell fragt bei angemeldetem Konto nach dem Abmelden; Widget-Tests für Abmelden und Abbrechen.
- [ ] 5.4 Annahme mit `startSession: true` öffnet direkt das Konto, 204 eines älteren Servers führt zur Anmeldung; Tests für `ApiClient` und `MobileAuthController`.
- [ ] 5.5 `accountOperator` als `ValueNotifier` im `AccountScope`, `refreshAccountRole` bei Vordergrund, eigener Rollenänderung und 403; Tests für Einblenden und Ausblenden der Kontoverwaltung.
- [ ] 5.6 Kontoverwaltung zeigt Rolle und Status, Kontext-Sheet zum Befördern und Entziehen mit Rückfrage, „Adminrechte abgeben“ nur mit weiterem aktivem Admin; Widget-Tests und aktualisierte Goldens.

## 6. Doku und Abschluss

- [ ] 6.1 `SECURITY.md` und `README.md` nennen mehrere Admins, Betreiberrolle, Universal Link und Annahme mit Session.
- [ ] 6.2 Betroffene Backend-Testklassen, `flutter analyze`, `dart format`, betroffene Flutter-Testordner und `openspec validate --strict` grün.

## Workflow follow-up

- Nach dem Merge zuerst Backend und Edge ausrollen (Migration läuft im Migrator), dann prüfen, dass `https://gainer.markfort.xyz/.well-known/apple-app-site-association` `applinks` enthält. Erst danach den TestFlight-Build verteilen.
- Auf einem physischen iPhone mit TestFlight-Build prüfen: Einladungslink aus Nachrichten öffnet die App bei beendeter und bei laufender App, Passwort setzen meldet direkt an. Apple kann die neue AASA erst nach einiger Zeit ausliefern.
- Change archivieren, sobald die Prüfungen vor dem Merge erfüllt sind.
