# Design

## Context

Die KI-Zustimmung aus #634 (`AiConsent`, `AiConsentStore`, `RequireAiConsentAttribute`) ist das Vorbild für Fassung und Zeitpunkt. #637 lieferte `IAccountStatusService.SetActiveAsync` (widerruft alle Sitzungen einschließlich der Connector-Sitzungen und behält App-Sitzungen als Marker), die Refresh-Signale `account_deactivated`/`account_deleted`, den Löschdienst mit Schrittliste und Abdeckungstest sowie die Kontoverwaltung mit „Endgültig löschen …“. Die Pipeline lautet: Authentifizierung → `DeviceSessionValidationMiddleware` → Rate Limiter → Autorisierung (Fallback-Policy verlangt ein App-Token) → Controller und MCP.

## Goals / Non-Goals

**Goals:** ausdrückliche Einwilligung mit Fassung, Zeitpunkt und Widerruf; zentrale Durchsetzung inklusive MCP, sicher per Voreinstellung; Widerruf und Löschanfrage in der App sperren sofort; Betreiber sieht angeforderte Löschungen mit Grund und einen Hinweis in der App.

**Non-Goals:** automatische Löschung, Push-Benachrichtigung, Elternzustimmung, MCP-Tool für die Einwilligung, Änderung der KI-Zustimmung oder der Strava-/MCP-Hinweise, Sperre von Hintergrundläufen wie Strava-Webhooks für Konten vor ihrer ersten Einwilligung.

## Decisions

### D1 Datenmodell

`HealthConsent : UserOwnedEntity` mit `Version?`, `GrantedAtUtc?`, `RevokedAtUtc?` in `identity.health_consents` (Primärschlüssel `UserId`, Fremdschlüssel auf den Nutzer mit Cascade, Check `Version IS NULL OR Version > 0`). Fassung und Zeitpunkt sind nur leer, wenn ein Konto ohne vorherige Einwilligung widerruft. Anders als bei der KI-Zustimmung löscht der Widerruf die Zeile nicht, sondern setzt `RevokedAtUtc`, weil die Kontoverwaltung den Zeitpunkt zeigen muss. `HealthConsentPolicy.IsCurrent(version, revokedAt)` zählt nur die aktuelle Fassung ohne Widerruf. Eine erneute Einwilligung (etwa nach Reaktivierung) setzt Fassung und Zeitpunkt und leert `RevokedAtUtc`. `PUT` schreibt per `INSERT … ON CONFLICT` wie die KI-Zustimmung. Der Löschdienst erhält `Owned<HealthConsent>()`; der bestehende Abdeckungstest erzwingt das.

### D2 Durchsetzung als Endpunkt-Middleware

`HealthConsentEnforcementMiddleware` läuft direkt nach `UseAuthorization`. Sie greift nur, wenn ein Endpunkt gewählt ist, der Nutzer authentifiziert ist, der Endpunkt kein `IAllowAnonymous` trägt und kein `AllowWithoutHealthConsentAttribute`-Metadatum hat. Dann liest sie den Stand (eine Abfrage per Primärschlüssel) und antwortet sonst mit `403` Problem Details (`code` = `health_consent_required`, mit Korrelations-ID). Weil die Voreinstellung „durchgesetzt“ ist, ist jeder neue Endpunkt automatisch geschützt; Alternativen (Filter je Controller oder Policy-Requirement) verfehlen MCP oder vermischen 401/403. Die Middleware läuft vor dem Model Binding, ein Sync-Push übernimmt also nichts. Sie markiert ihre Ablehnung in `HttpContext.Items`, damit die MCP-Challenge dafür keinen `WWW-Authenticate: Bearer error="insufficient_scope"` setzt: Ein Client würde sonst eine neue Autorisierung starten, die ohne Einwilligung in der App nichts ändert.

Ausgenommen per Attribut: `AuthenticationController` (Sitzung, Abmelden), `PasskeysController`, `ConnectorsController`, `HealthConsentController`, `AccountDeletionRequestController`, `AccountOperatorAccountsController`, `AccountOperatorInvitationsController`. Anmeldung, Refresh, Einladungen, OAuth, Systemstatus und Health-Endpunkte sind bereits anonym und bleiben es.

### D3 Routen-Wächtertest

Ein Integrationstest liest alle `RouteEndpoint`s aus `EndpointDataSource` und ordnet sie über dieselbe Klassifizierungsfunktion wie die Middleware (`HealthConsentEndpointRules.Classify`) als anonym, ausgenommen oder durchgesetzt ein. Die Listen anonymer und ausgenommener Routen (Methode + Muster) stehen ausdrücklich im Test und müssen exakt übereinstimmen. Ein weiterer Test ruft ohne Einwilligung eine Auswahl durchgesetzter Routen und MCP auf und erwartet `403 health_consent_required`.

### D4 Widerruf und Löschanfrage teilen die Sperre

`IAccountDeletionRequests.RequestAsync(reason)` (Infrastructure: `AccountDeletionRequestStore`) ruft `IAccountStatusService.LockForDeletionAsync(userId, reason)`. Der Statusdienst erledigt in **einer** Transaktion unter der Rollensperre: Regel zum letzten Admin (sonst `409 last_account_operator` ohne Änderung), Deaktivieren mit Widerruf aller App- und Connector-Sitzungen, die Markierung `AccountDeletionRequest : UserOwnedEntity` (`identity.account_deletion_requests`, Primärschlüssel `UserId`, `Reason` als Text, `RequestedAtUtc`) per `INSERT … ON CONFLICT DO NOTHING` und beim Grund `ConsentWithdrawn` den Upsert von `RevokedAtUtc` in `health_consents`. Scheitert ein Schritt, bleibt alles unverändert und die Person kann es erneut versuchen; ein gesperrtes Konto ohne Markierung oder ohne Widerrufszeitpunkt kann so nicht entstehen. Eine Wiederholung behält Grund und Zeitpunkt der ersten Markierung. Eine HTTP-Wiederholung nach Erfolg erhält `401`, weil die Sitzungen widerrufen sind, und die App folgt dem Signal `account_deactivated`.

`HealthConsentStore.RevokeAsync` ruft `RequestAsync(ConsentWithdrawn)`; ohne vorherige Einwilligung entsteht eine Zeile ohne Fassung. `POST /api/v1/account/deletion-request` ruft `RequestAsync(DeletionRequested)`.

Reaktiviert ein Admin das Konto (`SetActiveAsync(…, true)`), entfernt der Statusdienst die Markierung in derselben Transaktion, damit Liste und Banner sie nicht mehr zählen. Der Widerrufszeitpunkt der Einwilligung bleibt: Nach `consent_withdrawn` muss die Person nach der Reaktivierung erneut einwilligen, nach `deletion_requested` gilt ihre Einwilligung weiter. Der Löschdienst erhält `Owned<AccountDeletionRequest>()`.

### D5 Kontoverwaltung und Zähler

`AccountIdentitySummary` erhält `DeletionRequestedAt` und `DeletionRequestReason`; `AccountDirectoryService` liest sie per Unterabfrage auf `account_deletion_requests` mit `IgnoreQueryFilters` (nur Metadaten) und sortiert markierte Konten nach `RequestedAtUtc` nach oben, den Rest wie bisher nach E-Mail. `AccountSummaryResponse` erhält `deletionRequestedAt` und `deletionRequestReason` (`consent_withdrawn`, `deletion_requested`). `IAccountDirectoryService.CountDeletionRequestsAsync` zählt markierte Konten; `GET /api/v1/account-operator/accounts/deletion-requests/count` liefert `{ "count": n }` im bestehenden Admin-Controller (Rolle je Request aus der Datenbank, App-Token Pflicht, kein MCP-Tool).

### D6 App

- `HealthConsentRepository` je Konto im `AccountScope` (wie `AiConsentRepository`): `granted` ist `null` (unbekannt), `true` oder `false`. Ein `health_consent_required` aus irgendeiner Anfrage setzt `false`.
- Gate vor der Shell: Bei `false` zeigt die App das Vollbild `HealthConsentScreen`. Unbekannt (offline, Fehler) blockiert nicht, damit die Offline-Nutzung bleibt; der Server setzt durch.
- Nach dem Annehmen einer Einladung ist das Konto neu und `GET` liefert `false`; damit folgt der Bildschirm ohne eigenen Sonderweg.
- „Ablehnen“ meldet über den bestehenden Abmeldeweg ab (lokale Einträge bleiben) und zeigt „Gainer ist ohne Einwilligung nicht nutzbar.“
- Löschanfrage: „Konto löschen …“ im Abschnitt „Konto“ unter Mehr → Datenschutz, rote Rückfrage „Konto löschen anfordern?“, `POST`, dann derselbe Pfad wie beim Widerruf.
- Admin-Banner: Nur für Konten mit Admin-Rolle (dieselbe Quelle wie die Zeile „Kontoverwaltung“) fragt die App den Zähler beim Öffnen des Kontos und beim Wechsel in den Vordergrund ab und zeigt bei mindestens 1 einen Banner im Stil von `sync_status_banner.dart`; ein Tipp öffnet Mehr → Kontoverwaltung. Andere Konten fragen nicht ab.
- Widerruf: rote Rückfrage, `DELETE`, dann denselben Pfad wie bei `account_deactivated` (Checkpoint bleibt, Refresh bei jedem Start), sodass `account_deleted` die lokale Kopie später entfernt. Bei `409 last_account_operator` bleibt die App angemeldet und zeigt einen Hinweis.
- Sync: Ein Push mit `health_consent_required` legt den Eintrag ohne Konflikt und ohne Backoff zurück in die Outbox und beendet den Lauf; der bestehende Zustand `authBlocked` wird nicht genutzt, weil er den Scheduler auch nach der Einwilligung angehalten ließe. Nach der Einwilligung stößt die App einen Sync an.
- Nach Widerruf oder Löschanfrage schließt die App das Konto direkt wie bei `account_deactivated` (Checkpoint bleibt), ohne einen Probe-Refresh; der nächste Start erhält `account_deactivated`, nach der Löschung `account_deleted`.

### D7 Datenschutzseite und Runbook

Caddyfile-Abschnitte „Rechtsgrundlagen“, „Einwilligung und Widerruf“ und die Liste gespeicherter Daten werden ergänzt; der Satz „als geplant“ entfällt. Der Edge-Smoke prüft die neuen Sätze. Das Runbook ergänzt „Löschanfragen“ und „Externes TestFlight / Beta App Review“; die Review Notes (DE/EN) nennen „Mehr → Datenschutz → Konto löschen“ und bleiben unter 4000 Byte.

## Risks / Trade-offs

- Ältere App-Versionen erhalten nach dem Deploy `403` und zeigen einen Sync-Fehler, bis sie aktualisiert sind → Runbook-Hinweis; Release von App und Backend aus demselben Commit.
- Eine zusätzliche Datenbankabfrage je authentifizierter Anfrage → Abfrage per Primärschlüssel, vernachlässigbar neben der Sitzungsprüfung.
- Strava-Webhooks importieren weiter für Konten, die noch nicht eingewilligt haben → bewusst außerhalb des Scopes; nach einem Widerruf ist das Konto deaktiviert.

## Migration Plan

Migration `AddHealthConsents` legt beide Tabellen an; bestehende Konten haben keine Zeile und sehen den Bildschirm einmalig. Rollback: Migration zurücknehmen; ohne Middleware greift nichts mehr.
