# Proposal

## Why

Der Kcal-Bedarfsrechner (#410) braucht Geburtsdatum, Größe und Geschlecht, die Cardio-Zonen brauchen maximale Herzfrequenz und Ruhepuls. Diese Angaben liegen heute verstreut und nur auf dem Gerät (`cardio_preferences`, `training_preferences`), gehen beim Gerätewechsel verloren und fehlen dem Assistenten. Ein synchronisiertes Profil macht sie einmal eingegeben auf allen Geräten und über MCP verfügbar (#413).

## What Changes

- Neue Sync-Ressource `UserProfile` (ein Profil je Nutzer, feste ID je Konto) mit Geburtsdatum, Größe, Geschlecht, maximaler Herzfrequenz, Ruhepuls und Gewichtseinheit. Alle Felder sind optional.
- Änderungen nennen die ausdrücklich geänderten Felder; der Server merkt sich je Feld, ob es je gesetzt oder geleert wurde. Der Modus `fillMissingOnly` übernimmt Gerätewerte nur in leere, nie gesetzte Felder (für #424).
- Sync-Protokoll 8; ältere Apps bekommen `upgrade_required`, sobald das Konto ein Profil hat.
- App: Domänenmodell, Sync (Codec, Merge, Konfliktwiederherstellung) und `ProfileRepository`. Keine UI; die Seite „Persönliche Daten“ und die Übernahme der lokalen Werte folgen in #424.
- MCP: `get_profile` (nur lesend) und `set_profile` (Bestätigung nur beim Überschreiben oder Leeren eines gespeicherten Werts).
- Account-Export und Kontolöschung schließen das Profil ein.

## Capabilities

### Modified Capabilities

- `body-tracking`: neue Anforderungen „Persönliche Daten“, „Persönliche Daten gezielt ändern und übernehmen“ und „Persönliche Daten gehören dem Konto“.
- `offline-sync`: geändert „Neue Ressourcen nur für Apps, die sie kennen“ (Protokoll 8), „Ein wartender Stand je Ressource“ (Profiländerungen bleiben einzeln) und „Lokalen Stand erzwingen“ (nicht für das Profil); neu „Profiländerungen im Sync“ (Merge mit Feldern, Übernahmen nie zusammengeführt).
- `ai-connector`: geändert „Lesende Tools“ (`get_profile`), „Schreib-Tools für Ernährung, Wasser, Körper und Strava“ (Werkzeugliste) und „Schreiben nur mit aktueller App“ (Profil ab Protokoll 8); neu „Persönliche Daten über MCP“.

## Impact

- Backend: `Gainer.Core/Profile`, Handler, Abfrage, Migration `AddUserProfile`, Sync-Executor und -Processor, `ConnectorWriter`, MCP-Tools, Skill und Server-Anweisungen.
- App: `domain/models/body/user_profile.dart`, `data/repositories/profile`, Sync-Dateien, Protokoll 8.
- Gemeinsame Fixture `contracts/fixtures/user-profile-id.json` für die feste Profil-ID.
- Keine neuen HTTP-Endpunkte; die OpenAPI-Datei bleibt unverändert.
