# Proposal

## Why

Gainer speichert Gesundheitsdaten (Gewicht, Körperfett, Schlaf, Ruhepuls, HRV, Herzfrequenz, Ernährung). Gilt die DSGVO, braucht ihre Verarbeitung neben Art. 6 eine Ausnahme nach Art. 9, praktisch die ausdrückliche Einwilligung nach Art. 9 Abs. 2 lit. a. Heute bedeutet das Annehmen einer Einladung nur, ein Passwort zu setzen, und die Datenschutzseite nennt die Einwilligung nur als geplant (#645). Mit der Kontolöschung aus #637 gibt es nun den Weg, den ein Widerruf braucht (#644). Zusätzlich verlangt Apple Guideline 5.1.1(v), dass sich die Löschung eines in der App angelegten Kontos in der App anstoßen lässt (Nachtrag im Issue). Das ist keine Rechtsberatung.

## What Changes

- Neue Einwilligung in die Verarbeitung von Gesundheitsdaten je Konto, mit Fassung, Zeitpunkt und Widerruf, nach dem Muster der KI-Zustimmung (#634): `HealthConsentPolicy.CurrentVersion`, Tabelle `identity.health_consents`, Endpunkte `GET`/`PUT`/`DELETE /api/v1/account/health-consent`.
- Zentrale Durchsetzung: eine Middleware nach der Autorisierung beantwortet jede authentifizierte Anfrage an einen nicht ausgenommenen Endpunkt, auch an MCP, mit `403 health_consent_required`, solange keine Einwilligung in die aktuelle Fassung vorliegt. Ausnahmen tragen das Endpunkt-Merkmal `[AllowWithoutHealthConsent]`; ein Routen-Wächtertest zählt anonyme und ausgenommene Routen auf.
- Widerruf (`DELETE`) deaktiviert das Konto über `IAccountStatusService.SetActiveAsync(…, false)` (widerruft App- und Connector-Sitzungen) und speichert den Zeitpunkt; für den letzten aktiven Admin `409 last_account_operator`.
- Neue Löschanfrage `POST /api/v1/account/deletion-request`: sperrt das eigene Konto sofort wie der Widerruf. Widerruf und Löschanfrage setzen dieselbe Markierung „Löschung angefordert“ mit Grund (`consent_withdrawn` oder `deletion_requested`) in `identity.account_deletion_requests`; eine Reaktivierung entfernt sie.
- Kontoverwaltung: `AccountIdentitySummary` und die Kontoliste erhalten `deletionRequestedAt` und `deletionRequestReason`, markierte Konten stehen oben; neuer Zähler `GET /api/v1/account-operator/accounts/deletion-requests/count`. Die App zeigt Admins einen Hinweis-Banner „1 Konto wartet auf Löschung“, der die Kontoverwaltung öffnet.
- App: Vollbild „Einwilligung Gesundheitsdaten“ nach dem Annehmen der Einladung und einmalig für bestehende Konten; „Ablehnen“ meldet ab; Abschnitt „Gesundheitsdaten“ unter Mehr → Datenschutz mit Widerruf und „Konto löschen …“; Sync behält die Outbox bei `403 health_consent_required`.
- `/datenschutz` nennt die Einwilligung nach Art. 9 Abs. 2 lit. a als Rechtsgrundlage, „nur für Volljährige“ und den gespeicherten Einwilligungsdatensatz; Edge-Smoke angepasst.
- `deploy/RUNBOOK.md`: Konten mit „Löschung angefordert“ löschen, Prüfkonto mit Gesundheits-Einwilligung, Hinweis auf `403` für ältere App-Versionen, Review Notes (DE/EN) nennen die Löschung in der App.
- **BREAKING:** Ältere App-Versionen ohne Einwilligungsbildschirm erhalten nach dem Deploy auf allen Fachendpunkten `403` und können erst nach einem Update weiter synchronisieren.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `account-access`: Einwilligung, Widerruf, Löschanfrage in der App, zentrale Durchsetzung inklusive MCP, Markierung und Zähler in der Kontoverwaltung, Admin-Hinweis, App-Bildschirme.
- `ios-app`: Datenschutzseite nennt die Einwilligung nach Art. 9 als Rechtsgrundlage statt als geplant.
- `operations`: Runbook für angeforderte Löschungen, Prüfkonto und ältere App-Versionen.

## Impact

- Backend: `Gainer.Core.Access` (Policy, Store-Schnittstelle, `AccountIdentitySummary`), `Gainer.Infrastructure` (Entitäten, Stores, Migration `AddHealthConsents`, Kontoverzeichnis, Reaktivierung, Löschschritte), `Gainer.Api` (Controller für Einwilligung und Löschanfrage, Zähler-Endpunkt, Middleware, Ausnahme-Attribut an Auth-, Sitzungs-, Einladungs-, Admin- und Systemendpunkten), `Gainer.Contracts`, `contracts/openapi/Gainer.Api.json`.
- App: API-Client und Modelle, Einwilligungs-Repository je Konto, Gate vor der Shell, Datenschutzseite mit Widerruf und Löschanfrage, Kontoverwaltung, Admin-Banner, Sync-Verhalten bei `403`.
- Edge: `deploy/Caddyfile`, `.github/workflows/ci.yml` (Edge-Smoke), `deploy/RUNBOOK.md`.
- Security: Nutzer stammt ausschließlich aus der Sitzung; kein MCP-Tool für Einwilligung, Löschanfrage oder Zähler; der Zähler prüft die Admin-Rolle je Request in der Datenbank und verlangt ein App-Token; die Kontoverwaltung sieht nur Zeitpunkt und Grund der Markierung, keine Fitnessdaten.
- Non-Goals: automatische Löschung (bleibt beim Betreiber über #637), Push-Benachrichtigung für Admins, Elternzustimmung, Änderung der KI-Zustimmung oder der Hinweise für Strava und MCP, Sperre von Hintergrundverarbeitung bestehender Konten vor ihrer ersten Einwilligung (Strava-Webhooks bleiben unverändert).
- Phase: private Kernjourney (Voraussetzung für die externe Beta).
