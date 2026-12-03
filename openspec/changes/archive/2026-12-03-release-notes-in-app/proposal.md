## Why

Seit #590 entstehen bei jedem Release deutsche Release Notes, aber nur als GitHub-Release. Nutzer sehen nach einem Update nicht, was neu ist, und Tester finden am TestFlight-Build keinen Hinweis „What to Test“ (Issue #596).

## What Changes

- Neues Modul `scripts/release_app_notes.py`: extrahiert aus dem Draft-Body nur „Neu und verbessert“ und „Fehlerbehebungen“ als JSON für die App und erzeugt daraus Klartext für TestFlight (höchstens 4000 Zeichen, Kürzung an ganzen Punkten).
- `release_guard.py` liefert zusätzlich die Outputs `app_notes` und `has_app_notes`; `release.yml` übergibt die Notes an `mobile.yml` und erhält einen neuen Job `testflight-notes`, von dem `publish` nicht abhängt.
- `mobile.yml`: neuer `workflow_call`-Input `release_notes`, der vor dem Build als Asset `apps/mobile/assets/release_notes/release_notes.json` geschrieben und gegen die Marketing-Version geprüft wird; neuer Output `build_number`.
- Neues Skript `scripts/testflight_whats_new.py`: setzt „What to Test“ über die App Store Connect API (eigenes ES256-JWT per `openssl`, keine pip-Abhängigkeit), wartet auf `VALID`, schreibt per PATCH oder POST und liest zurück.
- App: Sheet „Neu in Gainer X.Y.Z“ nach einem Update genau einmal, gespeichert pro Installation; kein Sheet nach Neuinstallation, ohne Notes oder während einer offenen Einladung.
- `deploy/RUNBOOK.md` und Skill `release` beschreiben Anzeige, TestFlight-Text und Handweg.

Non-Goals: Eintrag „Was ist neu“ unter „Mehr“, Notes übersprungener Versionen, Backend-Endpunkt, Android, Lokalisierung, „What to Test“ für manuelle Uploads, Änderung der GitHub-Notes.

Breaking Changes: keine. Manuelle `mobile.yml`-Läufe und PR-Builds verhalten sich wie bisher und bündeln die leere Datei `{}`.

## Capabilities

### New Capabilities

### Modified Capabilities
- `ios-app`: neues Sheet „Was ist neu“ nach App-Update mit installationsweiter Speicherung der zuletzt gesehenen Version.
- `operations`: Release-Workflow bündelt die Notes in den Build und setzt „What to Test“ am TestFlight-Build.

## Impact

- APIs: keine Gainer-API; neu genutzt wird die App Store Connect API (`/v1/apps`, `/v1/builds`, `/v1/betaBuildLocalizations`) im Release-Workflow.
- Datenmodelle: neuer Schlüssel `releaseNotes.lastSeenVersion` in der vorhandenen Drift-Tabelle `InstallationMetadata`; kein Schema-Update, kein Sync.
- Backend-Komponenten: keine.
- Security: App-Store-Connect-Schlüssel bleibt Secret des Environments `ios-beta` und geht nur über `env:` an das Skript; Schlüssel und JWT erscheinen in keiner Ausgabe, die Schlüsseldatei liegt mit Modus 600 im Temp-Verzeichnis und wird im `finally` gelöscht. Notes-Text kommt aus dem vom Nutzer bestätigten Draft und gelangt nur über `env:` in Skripte, nie per `${{ }}` in `run:`.
- Phase: Betriebs- und Komfortfunktion der privaten Kernjourney (Beta-Tester).
