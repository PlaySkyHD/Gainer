# Proposal

## Why

Der KI-Coach wird in Gainer abgeschafft. Fragen zu den eigenen Daten beantwortet künftig der MCP-Server in einer verbundenen KI-App. Der Coach kostet trotzdem Pflege: eigener Dienst mit Werkzeugkatalog und Antwortprüfung, Tageskontingent, Rate-Limit, Health-Check, das Coach-Gedächtnis als eigene Tabelle samt Export und Verwaltung, App-Screens und ein MCP-Tool. Das Coach-Gedächtnis darf verworfen werden.

## What Changes

- **BREAKING API:** `POST /api/v1/coach/responses` und `/api/v1/coach/memories` (Liste, Anlegen, Ändern, Löschen, alles Löschen) entfallen. Der Kontoexport enthält keinen Abschnitt `coachMemories` mehr; die Schemaversion bleibt 1, weil der Abschnitt schon bisher optional war.
- **Datenbank:** Eine Migration löscht die Tabelle `ai.coach_memories` samt Daten. Das Schema `ai` bleibt bestehen.
- **Backend:** Coach-Dienst, Coach-Gedächtnis, Coach-Kontingent, Coach-Optionen, Rate-Limit-Policy `coach`, Health-Check `coach-configuration` und der Konfigurationsabschnitt `Coach` entfallen.
- **Verschoben statt gelöscht:** Der OpenAI-Anbieter (`IOpenAiResponsesProvider`, `OpenAiProviderException`, `OpenAiResponsesProvider`, `OpenAiProviderOptions`) und das Tageskontingent `DailyRequestQuota` nutzen auch KI-Mahlzeitenschätzung, Etikett-Scan und Muskelvorschlag. Sie ziehen von `Gainer.Core.Coach`/`Gainer.Infrastructure.Coach` nach `Gainer.Core.Ai`/`Gainer.Infrastructure.Ai`. Verhalten und Konfiguration (`OpenAI:*`) bleiben gleich.
- **MCP:** Das Tool `list_coach_notes` und die Coach-Hinweise in Server-Anweisungen und Skill `fitness-data-principles` entfallen.
- **App:** Coach-Screen, Gedächtnis-Screen, Repository, API-Modelle und -Aufrufe sowie der Eintrag „Coach“ unter „Weitere Bereiche“ entfallen.
- **Specs:** Die Capability `ai-coach` entfällt vollständig. Verweise in `account-access`, `ai-connector`, `app-design`, `ios-app`, `meal-tracking`, `nutrition-targets`, `offline-sync` und `training-statistics` werden angepasst.

### Non-Goals

- Kein Ersatz für den Coach. Ein eigenständiges Nutzergedächtnis für den MCP-Server entsteht in einem anderen Change.
- KI-Mahlzeitenschätzung, Etikett-Scan und Muskelvorschlag bleiben unverändert.
- Abgeschlossene Changes im Archiv werden nicht umgeschrieben.

## Capabilities

- **Entfernt:** `ai-coach`.
- **Geändert:** `account-access`, `ai-connector`, `app-design`, `ios-app`, `meal-tracking`, `nutrition-targets`, `offline-sync`, `training-statistics`.

## Impact

- Gelöscht: `src/Gainer.Core/Coach`, `src/Gainer.Infrastructure/Coach` (bis auf die verschobenen Teile), `src/Gainer.Contracts/Coach`, `CoachController`, `CoachMemoriesController`, Coach-Tests, `apps/mobile/lib/ui/features/coach`, `apps/mobile/lib/data/repositories/coach`, Coach-API-Modelle und App-Tests.
- Neu: Migration `RemoveCoachMemory`.
- OpenAPI: entfernte Pfade, Schemas und `AccountExportResponse.coachMemories` stehen in `contracts/openapi/accepted-breaking-changes.json`; die Liste wird nach dem Merge wieder geleert.
- Ältere App-Versionen erhalten für Coach-Aufrufe 404 und zeigen ihren Fehlerzustand; alle anderen Funktionen und der Sync bleiben unverändert (kein neues Sync-Protokoll, weil das Gedächtnis nie Teil des Syncs war).
