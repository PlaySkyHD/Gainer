# Proposal

## Why

Nutzer können Fehler, Wünsche und Bedienfragen heute nirgends melden; weder App noch MCP-Server bieten eine Feedback-Funktion (Issue #800). Ein verbundener Assistent kennt den Kontext eines gescheiterten Tools und kann einen besseren Bericht formulieren als „geht nicht“. Weil das Repository öffentlich ist, darf Feedback nicht automatisch auf GitHub landen: Es wird privat im Backend gespeichert, von Admins in der App gesichtet und erst danach bei Bedarf ohne persönliche Angaben als GitHub-Issue übernommen.

## What Changes

- Backend: Tabelle `tracking.feedback` (Kategorie, optionaler Bereich, Text, Quelle, Client, Status, Zeitstempel), gemeinsamer `FeedbackService` mit Validierung und Rate-Limit (10 pro Konto in gleitenden 24 Stunden), App-Endpunkt `POST /api/v1/feedback`, Admin-Endpunkte unter `/api/v1/account-operator/feedback` (Liste, Detail, Status), täglicher Bereinigungsdienst, Löschung mit dem Konto, Abschnitt `feedback` im Datenexport (Schemaversion 2).
- MCP: Tool `submit_feedback` mit Bestätigung vor dem Senden und Dedup; sichtbar und aufrufbar auch für nur lesende Verbindungen. Server-Anweisungen und Skill `fitness-data-principles` nennen das Tool.
- App: Formular „Feedback senden“ unter „Mehr → Info“ mit Diktat (gemeinsamer Diktat-Controller mit „Mahlzeit schätzen“) und App-Version über Pigeon; in der Kontoverwaltung Zeile „Feedback“ mit Liste, Detail, kg/kcal-Markierung, GitHub-Link ohne persönliche Angaben und „Verwerfen“.
- Datenschutzerklärung, Privacy Manifest des Runners (`CustomerSupport`), Info.plist-Texte für Mikrofon und Spracherkennung, Sicherheitsregeln.

Non-Goals: keine Screenshots oder Anhänge, kein Feedback ohne Login, kein Anlegen von GitHub-Issues durch das Backend, keine Antworten an den Nutzer, keine Admin-Benachrichtigung.

Security und Datenschutz: neue Datenkategorie (Feedback-Text mit Metadaten) mit neuem Empfängerkreis (Admins der Kontoverwaltung, mit E-Mail des Absenders). Ausdrückliche Ausnahme in den Sicherheitsregeln: Feedback ist eine Mitteilung an den Betrieb, keine Fitnessdaten. Der Nutzer kommt immer aus der Sitzung; das MCP-Tool hängt keine Nutzerdaten an. Breaking Changes: Exportschema 1 → 2 (nur additiv).

## Capabilities

### New Capabilities

- `user-feedback`: Senden aus App und MCP, Validierung, Rate-Limit, Admin-Sichtung, kg/kcal-Markierung, GitHub-Link, Löschfristen, Formular mit Diktat.

### Modified Capabilities

- `account-access`: „Begrenzte Betreiberfunktionen“ (Feedback-Sichtung als Admin-Funktion, neues Szenario), „Export der eigenen Sync-Daten“ (Abschnitt `feedback`, Schemaversion 2).
- `ai-connector`: „Schreibrecht verbundener Apps“ (Ausnahme `submit_feedback`), „Keine Doppeleinträge durch Wiederholung“ (`submit_feedback` in der Liste), „Server-Anweisungen für Assistenten“ und „Skill mit Grundsätzen“ (Feedback-Regel), neue Anforderung „Feedback über MCP“.

Geprüft und unverändert: `ai-meal-estimation` („Mahlzeit diktieren“, „Rechte und Verfügbarkeit“; der gemeinsame Controller ändert das Verhalten nicht), `account-access` „Löschung deckt jede nutzerbezogene Tabelle ab“ und „Zentrale Durchsetzung der Gesundheits-Einwilligung“, `operations`, `app-design`, `ios-app`.

## Impact

- Backend: `src/Gainer.Core/Feedback/`, `src/Gainer.Infrastructure/Feedback/`, `AppDbContext`, neue Migration, `AccountDeletionService`, `AccountDataExportQuery`, `AccountExportContracts`, neue Controller, `GainerConnectorExtensions`, neue MCP-Tool-Klasse, `GainerMcpGuidance`, Skill `fitness-data-principles`, OpenAPI.
- App: `apps/mobile/lib/ui/features/feedback/`, `mobile_shell.dart`, Kontoverwaltung, gemeinsamer Diktat-Controller, Pigeon-API (App-Version), iOS-Plattformcode.
- Dokumente: `deploy/Caddyfile`, `apps/mobile/ios/Runner/PrivacyInfo.xcprivacy`, `apps/mobile/ios/Runner/Info.plist`, `.agents/instructions/security.instructions.md`.
- Nach dem Release manuell: App-Store-Datenschutzangaben um „Kundensupport“ ergänzen.
