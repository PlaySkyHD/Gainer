# Proposal

## Why

Nutzer können Gainer mit ChatGPT oder Claude verbinden (MCP), finden das aber kaum: Der Eintrag heißt „Verbundene Apps“, liegt unter Mehr → Verbindungen hinter Strava, und kein Hinweis führt hin. Neue Nutzer erfahren nicht, dass ein Assistent ihre bisherigen Pläne und Trainings eintragen kann (#1337).

## What Changes

- Konten ohne verbundenen Assistenten sehen nach dem Start einmal je Konto und Gerät ein Sheet: bestehende Konten den Hinweis „Gainer mit deinem KI-Assistenten nutzen“, neue Konten die Auswahl „Bisherige Trainings mitbringen“.
- „Mehr“ bekommt direkt unter „Über dich“ die Gruppe „KI-Assistent“ mit dem Verbindungsstand und dem Eintrag „Trainings mitbringen“. „Verbindungen“ enthält nur noch Strava.
- Der Screen „Verbundene Apps“ heißt „KI-Assistent“.
- Die Anleitung führt Konten ohne Passkey zuerst zu „Passkey anlegen“, nennt die Einrichtung im Browser und bietet einen kopierbaren Text für den Assistenten.
- Die Freigabeseite nennt zum Trennen „Mehr“ statt eines Wegs, den es nicht gibt.

Non-Goals: Screenshot-Import mit der Gainer-KI und Umstellung der Empfehlung (#1338), neue Schrittlisten, Merker auf dem Server, Mitteilungen, Änderungen an „Erste Schritte“.

Security: Verbinden braucht weiter einen Passkey, Eintragen die eigene Freigabe. Der Merker liegt nur in der lokalen Datenbank des Kontos. Kein Token und kein Verbindungsname in Logs. Datenschutzseite und Privacy Manifeste bleiben gleich: keine neuen Daten, Empfänger oder Zwecke. Keine Breaking Changes. Kernjourney: Einstieg neuer Nutzer.

## Capabilities

### New Capabilities

### Modified Capabilities
- `account-access`: „Verbundene Apps in der App“ beschreibt Screen und Ort unter dem neuen Namen; neue Anforderungen „Einmaliger Hinweis auf den KI-Assistenten“ und „Trainings mitbringen unter Mehr“.

## Impact

App: neues `AssistantConnections`, neue Widgets `AssistantPrompt`, `AssistantMoreSection` und zwei Sheets; geändert `app.dart`, `mobile_shell.dart`, `ReleaseNotesPrompt`, `ConnectedAppsScreen`, `ConnectorGuideScreen`, `MobileAuthController`. Backend: nur der Text in `ConnectorConsentPage.cs`. API, Datenmodell, Sync und MCP-Tools bleiben unverändert.
